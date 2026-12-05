-- Narrow the default grants (audit F-15).
--
-- Supabase grants anon and authenticated every table privilege on public
-- tables. The API never needs TRUNCATE, TRIGGER, REFERENCES or MAINTAIN
-- (PostgREST can't even issue them today), and RLS -- the actual boundary --
-- does not apply to TRUNCATE. Remove them, from today's tables and from the
-- tables migrations create later. SELECT/INSERT/UPDATE/DELETE stay as they
-- were: those are what RLS policies govern.
--
-- Also pin search_path on the two updated_at trigger functions the security
-- advisor flags (function_search_path_mutable).

revoke truncate, references, trigger, maintain
  on all tables in schema public from anon, authenticated;

alter default privileges for role postgres in schema public
  revoke truncate, references, trigger, maintain on tables from anon, authenticated;

alter function public.handle_updated_at() set search_path = '';
alter function public.update_updated_at_column() set search_path = '';
