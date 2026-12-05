-- F-15: the API roles hold only the table privileges RLS governs.
begin;
\ir _helpers.psql

select plan(7);

select is(
  (select count(*)::int
     from pg_class c, unnest(array['anon', 'authenticated']) r(role),
          unnest(array['TRUNCATE', 'REFERENCES', 'TRIGGER', 'MAINTAIN']) p(priv)
    where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p')
      and has_table_privilege(r.role, c.oid, p.priv)),
  0,
  'no public table grants anon or authenticated TRUNCATE, REFERENCES, TRIGGER or MAINTAIN'
);

-- Not vacuous: the privileges RLS governs are still there.
select ok(has_table_privilege('authenticated', 'public.timeline_items', 'SELECT, INSERT, UPDATE, DELETE'),
  'authenticated still reads and writes through RLS');

-- A table a later migration creates doesn't get them back.
create table public._f15_probe (id int);
select ok(not has_table_privilege('authenticated', 'public._f15_probe', 'TRUNCATE'),
  'a new table does not grant TRUNCATE to authenticated');
select ok(not has_table_privilege('anon', 'public._f15_probe', 'TRIGGER'),
  'or TRIGGER to anon');
select ok(has_table_privilege('authenticated', 'public._f15_probe', 'SELECT'),
  'but still SELECT, as before');

select is(
  (select proconfig from pg_proc where oid = 'public.handle_updated_at()'::regprocedure),
  array['search_path=""'],
  'handle_updated_at has a fixed search_path'
);
select is(
  (select proconfig from pg_proc where oid = 'public.update_updated_at_column()'::regprocedure),
  array['search_path=""'],
  'update_updated_at_column has a fixed search_path'
);

select * from finish();
rollback;
