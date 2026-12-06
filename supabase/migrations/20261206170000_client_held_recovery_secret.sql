-- Migration: the server never sees a recovery code's secret (audit F-05 follow-up)
--
-- A recovery code is LOOKUP-SECRET. The server used to generate the secret
-- itself and receive it again at every recovery, so it saw the very value
-- the couple photo key's backup is sealed under (20261206160000). Now the app
-- generates the 16-character secret and sends only a verifier:
--
--   verifier = hex(SHA-256('days-together/recovery-verifier/v1|' || secret))
--
-- The server bcrypts the verifier, as it used to bcrypt the secret. A
-- verifier can't be turned back into its secret (about 83 bits), so neither
-- it nor its hash opens the backup, which is sealed under the secret with
-- Argon2id.
--
-- couples.recovery_code_scheme says what the hash covers: 1 = the secret
-- (server-generated codes, including the ones already issued), 2 = the
-- verifier. Both keep working:
--
-- * create_relationship_workspace and regenerate_recovery_code take an
--   optional p_recovery_verifier. With it, the server makes only the lookup
--   half and returns it as recovery_lookup_key; the app assembles the code.
--   Without it (an app version from before this change), the server
--   generates the whole code as before.
-- * recover_relationship_with_code takes an optional p_recovery_verifier,
--   sent with just the lookup half. For a scheme-1 code that can't be
--   checked, so the server answers FULL_CODE_REQUIRED (not counted as a
--   failed attempt) and the app retries with the full code. Such a code was
--   server-generated, so this exposes nothing new. An old app sending a full
--   scheme-2 code is checked by computing its verifier here.
--
-- All three get a new signature (an extra defaulted parameter), so each is
-- dropped and recreated, and its grants restated. Bodies are otherwise the
-- previous live ones (20261003000200, 20261003010200, 20261003010400).
--
-- Tested by supabase/tests/023_client_held_recovery_secret.sql; invariant S23.

ALTER TABLE public.couples
  ADD COLUMN recovery_code_scheme smallint NOT NULL DEFAULT 1
  CONSTRAINT couples_recovery_code_scheme_check CHECK (recovery_code_scheme IN (1, 2));

-- The verifier of a secret, for checking a full scheme-2 code sent by an
-- older app. Not callable by clients.
CREATE OR REPLACE FUNCTION public.recovery_verifier(p_secret text)
RETURNS text
LANGUAGE sql
IMMUTABLE
SET search_path = ''
AS $$
  SELECT encode(
    extensions.digest('days-together/recovery-verifier/v1|' || p_secret, 'sha256'),
    'hex'
  );
$$;
REVOKE ALL ON FUNCTION public.recovery_verifier(text) FROM PUBLIC, anon, authenticated;

-- =====================================================================
-- create_relationship_workspace
-- =====================================================================
DROP FUNCTION public.create_relationship_workspace(text);

CREATE FUNCTION public.create_relationship_workspace(
  p_public_key text DEFAULT NULL,
  p_recovery_verifier text DEFAULT NULL
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
DECLARE
  v_couple_id uuid;
  v_pairing_code text;
  v_lookup_key text;
  v_secret_formatted text;
  v_secret_clean text;
  v_user_couple_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;
  IF p_recovery_verifier IS NOT NULL AND p_recovery_verifier !~ '^[0-9a-f]{64}$' THEN
    RAISE EXCEPTION 'Invalid recovery verifier';
  END IF;

  -- Lock caller row to prevent concurrent updates
  SELECT couple_id INTO v_user_couple_id FROM public.users WHERE id = auth.uid() FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'User profile unavailable';
  END IF;
  IF v_user_couple_id IS NOT NULL THEN
    RAISE EXCEPTION 'User is already in a relationship';
  END IF;

  v_couple_id := gen_random_uuid();

  -- Retry loop to generate unique codes
  LOOP
    v_pairing_code := public.generate_secure_code(8);
    v_lookup_key := public.generate_secure_code(6);
    EXIT WHEN NOT EXISTS (SELECT 1 FROM public.couples WHERE pairing_code = v_pairing_code)
          AND NOT EXISTS (SELECT 1 FROM public.couples WHERE recovery_lookup_key = v_lookup_key);
  END LOOP;

  IF p_recovery_verifier IS NOT NULL THEN
    INSERT INTO public.couples (
      id, status, partner_a_id, pairing_code, pairing_code_updated_at,
      recovery_lookup_key, recovery_code_hash, recovery_code_scheme
    )
    VALUES (
      v_couple_id, 'waiting', auth.uid(), v_pairing_code, now(),
      v_lookup_key, crypt(p_recovery_verifier, gen_salt('bf', 10)), 2
    );

    UPDATE public.users SET couple_id = v_couple_id, public_key = COALESCE(p_public_key, public_key) WHERE id = auth.uid();

    RETURN json_build_object(
      'success', true,
      'couple_id', v_couple_id,
      'pairing_code', v_pairing_code,
      'recovery_lookup_key', v_lookup_key,
      'expires_in_seconds', 1200
    );
  END IF;

  -- An app from before 20261206170000: the server makes the whole code.
  v_secret_clean := public.generate_secure_code(16);
  v_secret_formatted := substr(v_secret_clean, 1, 4) || '-' ||
                        substr(v_secret_clean, 5, 4) || '-' ||
                        substr(v_secret_clean, 9, 4) || '-' ||
                        substr(v_secret_clean, 13, 4);

  INSERT INTO public.couples (
    id, status, partner_a_id, pairing_code, pairing_code_updated_at, recovery_lookup_key, recovery_code_hash
  )
  VALUES (
    v_couple_id,
    'waiting',
    auth.uid(),
    v_pairing_code,
    now(),
    v_lookup_key,
    crypt(v_secret_clean, gen_salt('bf', 10))
  );

  -- Update user couple_id and public key together
  UPDATE public.users SET couple_id = v_couple_id, public_key = COALESCE(p_public_key, public_key) WHERE id = auth.uid();

  RETURN json_build_object(
    'success', true,
    'couple_id', v_couple_id,
    'pairing_code', v_pairing_code,
    'recovery_code', v_lookup_key || '-' || v_secret_formatted,
    'expires_in_seconds', 1200
  );
END;
$$;

-- =====================================================================
-- regenerate_recovery_code
-- =====================================================================
DROP FUNCTION public.regenerate_recovery_code();

CREATE FUNCTION public.regenerate_recovery_code(p_recovery_verifier text DEFAULT NULL)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions
AS $$
DECLARE
  v_couple_id uuid;
  v_lookup_key text;
  v_secret_clean text;
  v_secret_formatted text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;
  IF p_recovery_verifier IS NOT NULL AND p_recovery_verifier !~ '^[0-9a-f]{64}$' THEN
    RAISE EXCEPTION 'Invalid recovery verifier';
  END IF;

  SELECT couple_id INTO v_couple_id FROM public.users WHERE id = auth.uid() FOR UPDATE;
  IF v_couple_id IS NULL THEN
    RAISE EXCEPTION 'Not in a relationship';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.couples WHERE id = v_couple_id AND (partner_a_id = auth.uid() OR partner_b_id = auth.uid()) FOR UPDATE
  ) THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  LOOP
    v_lookup_key := public.generate_secure_code(6);
    EXIT WHEN NOT EXISTS (SELECT 1 FROM public.couples WHERE recovery_lookup_key = v_lookup_key);
  END LOOP;

  IF p_recovery_verifier IS NOT NULL THEN
    UPDATE public.couples
    SET
      recovery_lookup_key = v_lookup_key,
      recovery_code_hash = crypt(p_recovery_verifier, gen_salt('bf', 10)),
      recovery_code_scheme = 2,
      recovery_code_generated_at = now(),
      failed_recovery_attempts = 0,
      recovery_locked_until = NULL
    WHERE id = v_couple_id;

    RETURN json_build_object('success', true, 'recovery_lookup_key', v_lookup_key);
  END IF;

  -- An app from before 20261206170000: the server makes the whole code.
  v_secret_clean := public.generate_secure_code(16);
  v_secret_formatted := substr(v_secret_clean, 1, 4) || '-' ||
                        substr(v_secret_clean, 5, 4) || '-' ||
                        substr(v_secret_clean, 9, 4) || '-' ||
                        substr(v_secret_clean, 13, 4);

  UPDATE public.couples
  SET
    recovery_lookup_key = v_lookup_key,
    recovery_code_hash = crypt(v_secret_clean, gen_salt('bf', 10)),
    recovery_code_scheme = 1,
    recovery_code_generated_at = now(),
    failed_recovery_attempts = 0,
    recovery_locked_until = NULL
  WHERE id = v_couple_id;

  RETURN json_build_object(
    'success', true,
    'recovery_code', v_lookup_key || '-' || v_secret_formatted
  );
END;
$$;

-- =====================================================================
-- recover_relationship_with_code
-- =====================================================================
DROP FUNCTION public.recover_relationship_with_code(text, text);

CREATE FUNCTION public.recover_relationship_with_code(
  p_recovery_code text,
  p_public_key text DEFAULT NULL,
  p_recovery_verifier text DEFAULT NULL
)
RETURNS json
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth, extensions, pg_temp
AS $$
DECLARE
  v_code_clean text;
  v_first_hyphen_pos integer;
  v_lookup_key text;
  v_secret_clean text;
  v_verifier text;
  v_candidate text;
  v_couple_row record;
  v_user_couple_id uuid;
  v_user_attempts record;
  v_couple_attempts integer;
  v_success boolean := false;
  v_assigned_slot text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  -- Serialize attempts by one account, including the first attempt before
  -- its user_recovery_attempts row exists.
  SELECT couple_id INTO v_user_couple_id
  FROM public.users WHERE id = auth.uid() FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'User profile unavailable';
  END IF;
  IF v_user_couple_id IS NOT NULL THEN
    RAISE EXCEPTION 'User is already in a relationship';
  END IF;

  SELECT * INTO v_user_attempts
  FROM public.user_recovery_attempts WHERE user_id = auth.uid();
  IF v_user_attempts.locked_until > now() THEN
    RETURN json_build_object(
      'success', false, 'error_code', 'USER_LOCKED',
      'retry_after', v_user_attempts.locked_until
    );
  END IF;

  v_code_clean := upper(trim(coalesce(p_recovery_code, '')));
  v_first_hyphen_pos := position('-' in v_code_clean);
  v_verifier := lower(trim(p_recovery_verifier));

  IF v_verifier IS NOT NULL THEN
    -- Lookup half plus verifier: the secret never reaches the server. A
    -- malformed verifier simply never matches.
    v_lookup_key := CASE WHEN v_first_hyphen_pos > 1
                         THEN substr(v_code_clean, 1, v_first_hyphen_pos - 1)
                         ELSE v_code_clean END;
  ELSIF v_first_hyphen_pos > 1 THEN
    v_lookup_key := substr(v_code_clean, 1, v_first_hyphen_pos - 1);
    v_secret_clean := replace(substr(v_code_clean, v_first_hyphen_pos + 1), '-', '');
  END IF;

  IF v_lookup_key IS NOT NULL AND v_lookup_key <> '' THEN
    SELECT * INTO v_couple_row
    FROM public.couples
    WHERE recovery_lookup_key = v_lookup_key
    FOR UPDATE;

    IF v_couple_row.id IS NOT NULL THEN
      IF v_couple_row.recovery_locked_until > now() THEN
        RETURN json_build_object(
          'success', false, 'error_code', 'COUPLE_LOCKED',
          'retry_after', v_couple_row.recovery_locked_until
        );
      END IF;

      IF v_couple_row.recovery_code_generated_at IS NOT NULL
         AND v_couple_row.recovery_code_generated_at < now() - interval '90 days' THEN
        RAISE EXCEPTION 'Recovery code has expired (valid for 90 days). Request a new recovery code.';
      END IF;

      -- A server-generated code is hashed from its secret, which a verifier
      -- can't be checked against: ask for the full code. Not a failed guess,
      -- so it isn't counted.
      IF v_verifier IS NOT NULL AND v_couple_row.recovery_code_scheme = 1 THEN
        RETURN json_build_object('success', false, 'error_code', 'FULL_CODE_REQUIRED');
      END IF;

      v_candidate := CASE
        WHEN v_verifier IS NOT NULL THEN v_verifier
        WHEN v_couple_row.recovery_code_scheme = 2 THEN public.recovery_verifier(v_secret_clean)
        ELSE v_secret_clean
      END;

      IF v_couple_row.recovery_code_hash = crypt(v_candidate, v_couple_row.recovery_code_hash) THEN
        v_success := true;
        UPDATE public.couples
        SET failed_recovery_attempts = 0, recovery_locked_until = NULL
        WHERE id = v_couple_row.id;
      ELSE
        v_couple_attempts := CASE
          WHEN v_couple_row.recovery_locked_until IS NOT NULL
               AND v_couple_row.recovery_locked_until <= now() THEN 0
          ELSE coalesce(v_couple_row.failed_recovery_attempts, 0)
        END;
        UPDATE public.couples
        SET failed_recovery_attempts = v_couple_attempts + 1,
            recovery_locked_until = CASE
              WHEN v_couple_attempts + 1 >= 5 THEN now() + interval '15 minutes'
              ELSE NULL
            END
        WHERE id = v_couple_row.id;
      END IF;
    END IF;
  END IF;

  IF NOT v_success THEN
    INSERT INTO public.user_recovery_attempts (user_id, failed_attempts, locked_until)
    VALUES (auth.uid(), 1, NULL)
    ON CONFLICT (user_id) DO UPDATE SET
      failed_attempts = CASE
        WHEN public.user_recovery_attempts.locked_until IS NOT NULL
             AND public.user_recovery_attempts.locked_until <= now() THEN 1
        ELSE public.user_recovery_attempts.failed_attempts + 1
      END,
      locked_until = CASE
        WHEN (CASE
          WHEN public.user_recovery_attempts.locked_until IS NOT NULL
               AND public.user_recovery_attempts.locked_until <= now() THEN 1
          ELSE public.user_recovery_attempts.failed_attempts + 1
        END) >= 5 THEN now() + interval '15 minutes'
        ELSE NULL
      END;

    RETURN json_build_object('success', false, 'error_code', 'INVALID_CODE');
  END IF;

  UPDATE public.user_recovery_attempts
  SET failed_attempts = 0, locked_until = NULL
  WHERE user_id = auth.uid();

  -- A valid code claims an EMPTY slot only. Never an occupied one.
  IF v_couple_row.partner_a_id IS NULL THEN
    UPDATE public.couples
    SET partner_a_id = auth.uid(), status = 'active'
    WHERE id = v_couple_row.id;
    v_assigned_slot := 'partner_a';
  ELSIF v_couple_row.partner_b_id IS NULL THEN
    UPDATE public.couples
    SET partner_b_id = auth.uid(), status = 'active'
    WHERE id = v_couple_row.id;
    v_assigned_slot := 'partner_b';
  ELSE
    RAISE EXCEPTION 'No vacant slot available in this relationship workspace';
  END IF;

  UPDATE public.users
  SET couple_id = v_couple_row.id, public_key = p_public_key
  WHERE id = auth.uid();

  RETURN json_build_object(
    'success', true, 'couple_id', v_couple_row.id, 'slot', v_assigned_slot
  );
END;
$$;

REVOKE ALL ON FUNCTION public.create_relationship_workspace(text, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.regenerate_recovery_code(text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.recover_relationship_with_code(text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_relationship_workspace(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.regenerate_recovery_code(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.recover_relationship_with_code(text, text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.create_relationship_workspace(text, text) TO service_role;
GRANT EXECUTE ON FUNCTION public.regenerate_recovery_code(text) TO service_role;
GRANT EXECUTE ON FUNCTION public.recover_relationship_with_code(text, text, text) TO service_role;
