-- Migration: record onboarding completion explicitly (E2E report 2026-11-22, B10)
--
-- The client used to *infer* "onboarding complete" from a couple being
-- active plus the user having any display name. handle_new_user() fills
-- display_name with the placeholder 'New User', so the moment a partner
-- joined, BOTH partners were routed to home: the creator skipped the
-- one-time recovery-code confirmation, the start date and their name; the
-- joiner skipped name/photo.
--
-- onboarded_couple_id is the couple this user finished onboarding *for*.
-- Onboarding is complete iff onboarded_couple_id = couple_id, so:
--   * unlinking, or creating/joining a different couple, requires onboarding
--     again with no reset step (the ids simply stop matching);
--   * recovering back into the same couple keeps it complete.
--
-- Written by the client (CoupleSession.completeOnboarding) through the
-- existing own-row UPDATE policy. It only steers the writer's own routing,
-- so it needs no column guard. Deliberately no foreign key: an FK check
-- bypasses RLS and would let a client probe whether a couple id exists.

ALTER TABLE public.users
  ADD COLUMN IF NOT EXISTS onboarded_couple_id uuid;

COMMENT ON COLUMN public.users.onboarded_couple_id IS
  'Couple this user completed onboarding for; complete iff = couple_id.';

-- Backfill users who evidently finished under the old logic: in a couple and
-- carrying a real name. Users still on the trigger placeholder never set a
-- name (most were skipped past that step by this bug) and are asked once.
-- couple_id is unchanged, so trg_protect_users_couple_id short-circuits.
UPDATE public.users
SET onboarded_couple_id = couple_id
WHERE couple_id IS NOT NULL
  AND onboarded_couple_id IS NULL
  AND display_name IS NOT NULL
  AND btrim(display_name) <> ''
  AND display_name <> 'New User';
