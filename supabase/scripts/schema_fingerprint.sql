-- Schema fingerprint: one line per database object the app's security and
-- behaviour depend on, as `<kind> <name> <md5 of its definition>`.
--
-- Run it against a database built from supabase/migrations and against
-- production; any line in one output and not the other is drift. Read-only.
--
--   psql "$DB_URL" -At -f supabase/scripts/schema_fingerprint.sql
--
-- Whitespace is ignored (production stores some bodies with CRLF), comments
-- are not. Covers the public schema plus the storage and realtime policies
-- and the triggers on auth.users -- not Supabase-managed internals.
select kind || ' ' || name::text || ' ' || md5(regexp_replace(def, '\s+', '', 'g'))
from (
  select 'table' as kind, c.relname::text as name,
         'rls=' || c.relrowsecurity || ' force=' || c.relforcerowsecurity
           || ' acl=' || coalesce(array_to_string(array(select unnest(c.relacl)::text order by 1), ','), '') as def
    from pg_class c
   where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p')
  union all
  select 'column', table_name || '.' || column_name,
         data_type || ' null=' || is_nullable || ' default=' || coalesce(column_default, '')
    from information_schema.columns
   where table_schema = 'public'
  union all
  select 'column_acl', c.relname::text || '.' || a.attname::text,
         coalesce(array_to_string(array(select unnest(a.attacl)::text order by 1), ','), '')
    from pg_attribute a join pg_class c on c.oid = a.attrelid
   where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p')
     and a.attnum > 0 and not a.attisdropped and a.attacl is not null
  union all
  select 'function', p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ')',
         pg_get_functiondef(p.oid)
           || ' acl=' || coalesce(array_to_string(array(select unnest(p.proacl)::text order by 1), ','), '')
    from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.prokind = 'f'
  union all
  select 'policy', schemaname || '.' || tablename || '.' || policyname,
         permissive || cmd || roles::text || coalesce(qual, '') || '|' || coalesce(with_check, '')
    from pg_policies
   where schemaname in ('public', 'storage', 'realtime')
  union all
  select 'index', indexname, indexdef
    from pg_indexes
   where schemaname = 'public'
  union all
  select 'constraint', conrelid::regclass::text || '.' || conname, pg_get_constraintdef(oid)
    from pg_constraint
   where connamespace = 'public'::regnamespace
  union all
  select 'trigger', tgrelid::regclass::text || '.' || tgname, pg_get_triggerdef(oid)
    from pg_trigger
   where not tgisinternal
     and tgrelid in (
       select oid from pg_class
        where relnamespace = 'public'::regnamespace or oid = 'auth.users'::regclass
     )
  union all
  select 'bucket', id,
         public::text || ' ' || coalesce(file_size_limit::text, '')
           || ' ' || coalesce(array_to_string(allowed_mime_types, ','), '')
    from storage.buckets
  union all
  select 'publication', tablename, pubname
    from pg_publication_tables
   where pubname = 'supabase_realtime'
) objects
order by 1;
