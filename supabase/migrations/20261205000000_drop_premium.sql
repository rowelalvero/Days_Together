-- Premium is gone: the AI Love Letter Generator and Relationship Insights are
-- open to every couple, and the app no longer reads or writes a premium flag.
--
-- couples.is_premium was never set by the server either -- it existed only
-- to be guarded. protect_premium_status (20260711000000) reverted client
-- writes, and since 20261003010300 clients hold no UPDATE privilege on the
-- column at all. Drop the trigger, its function and the column together.
--
-- Older app builds read `coupleData['is_premium'] as bool? ?? false`, so a
-- missing column reads as false; none of them write it.

drop trigger if exists trg_protect_premium_status on public.couples;
drop function if exists public.protect_premium_status();
alter table public.couples drop column if exists is_premium;
