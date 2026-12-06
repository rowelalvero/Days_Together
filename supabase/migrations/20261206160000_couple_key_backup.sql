-- Migration: back up the couple photo key under the recovery code (audit F-05)
--
-- The couple photo key used to exist only on the partners' devices, so
-- losing both phones lost every photo. The app now stores a copy wrapped
-- under the secret half of the couple's recovery code
-- (lib/core/security/couple_key_backup.dart: Argon2id + AES-256-GCM). The
-- server stores only that wrapped copy, never the code that opens it.
--
-- * couple_key_backups is service-role only, like the other bookkeeping
--   tables. Clients reach it through two RPCs.
-- * store_couple_key_backup accepts a backup only from a member of the
--   couple, and only for the couple's CURRENT recovery code: the caller
--   names the code's lookup half (not secret, it is stored in the clear),
--   so a backup made just before a partner regenerated the code is refused.
-- * get_couple_key_backup returns the backup to a member, as long as it was
--   made for the current code. Recovery itself is unchanged: once
--   recover_relationship_with_code makes the caller a member, this RPC
--   serves them.
-- * A trigger deletes the backup whenever the recovery code changes or is
--   cleared (regeneration, unlink, the last member deleting their account),
--   so no backup outlives the code that opens it.
--
-- Tested by supabase/tests/022_couple_key_backup.sql; invariant S22.

CREATE TABLE public.couple_key_backups (
  couple_id uuid PRIMARY KEY REFERENCES public.couples(id) ON DELETE CASCADE,
  recovery_lookup_key text NOT NULL,
  backup text NOT NULL CHECK (length(backup) BETWEEN 1 AND 2048),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.couple_key_backups ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.couple_key_backups FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.store_couple_key_backup(
  p_lookup_key text,
  p_backup text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_couple_id uuid;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;
  IF p_backup IS NULL OR length(p_backup) NOT BETWEEN 1 AND 2048 THEN
    RAISE EXCEPTION 'Invalid backup';
  END IF;

  SELECT c.id INTO v_couple_id
  FROM public.users u
  JOIN public.couples c ON c.id = u.couple_id
  WHERE u.id = auth.uid()
    AND (c.partner_a_id = auth.uid() OR c.partner_b_id = auth.uid())
    AND c.recovery_lookup_key IS NOT NULL
    AND c.recovery_lookup_key = upper(trim(coalesce(p_lookup_key, '')))
  FOR UPDATE OF c;

  IF v_couple_id IS NULL THEN
    -- Not a member, or not the couple's current recovery code.
    RETURN false;
  END IF;

  INSERT INTO public.couple_key_backups (couple_id, recovery_lookup_key, backup)
  VALUES (v_couple_id, upper(trim(p_lookup_key)), p_backup)
  ON CONFLICT (couple_id) DO UPDATE SET
    recovery_lookup_key = excluded.recovery_lookup_key,
    backup = excluded.backup,
    updated_at = now();
  RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_couple_key_backup()
RETURNS text
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_backup text;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Unauthorized';
  END IF;

  SELECT b.backup INTO v_backup
  FROM public.users u
  JOIN public.couples c ON c.id = u.couple_id
  JOIN public.couple_key_backups b ON b.couple_id = c.id
  WHERE u.id = auth.uid()
    AND (c.partner_a_id = auth.uid() OR c.partner_b_id = auth.uid())
    AND b.recovery_lookup_key = c.recovery_lookup_key;

  RETURN v_backup;
END;
$$;

CREATE OR REPLACE FUNCTION public.drop_stale_couple_key_backup()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  DELETE FROM public.couple_key_backups WHERE couple_id = NEW.id;
  RETURN NEW;
END;
$$;

CREATE TRIGGER couple_key_backup_follows_recovery_code
AFTER UPDATE OF recovery_lookup_key, recovery_code_hash ON public.couples
FOR EACH ROW
WHEN (
  OLD.recovery_lookup_key IS DISTINCT FROM NEW.recovery_lookup_key
  OR OLD.recovery_code_hash IS DISTINCT FROM NEW.recovery_code_hash
)
EXECUTE FUNCTION public.drop_stale_couple_key_backup();

REVOKE ALL ON FUNCTION public.store_couple_key_backup(text, text) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.get_couple_key_backup() FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.drop_stale_couple_key_backup() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.store_couple_key_backup(text, text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_couple_key_backup() TO authenticated;
