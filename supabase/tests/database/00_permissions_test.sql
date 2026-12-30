-- 권한의 허용 목록을 고정한다. 함수나 테이블을 추가하면 여기서 실패해야 한다.
begin;
select plan(12);

select set_eq(
  $$ select p.oid::regprocedure::text from pg_proc p
     where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace)
       and has_function_privilege('authenticated', p.oid, 'execute') $$,
  $$ values ('accept_invite(uuid,text)'), ('apply_ledger_changes(uuid,jsonb)'), ('apply_shopping_changes(uuid,jsonb)'), ('create_group(uuid,uuid,text)'),
     ('delete_account()'), ('delete_group(uuid)'), ('get_or_create_invite(uuid,boolean)'),
     ('leave_group(uuid)'), ('private.my_group_ids()'), ('private.my_peer_ids()'),
     ('register_invite_attempt(text)'), ('remove_member(uuid,uuid)'), ('rename_group(uuid,text)'), ('revoke_invite(uuid)'),
     ('save_profile(text)'), ('transfer_ownership(uuid,uuid)') $$,
  '로그인한 사용자가 실행할 수 있는 함수는 허용 목록과 같다');

select is_empty(
  $$ select p.oid::regprocedure::text from pg_proc p
     where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace)
       and has_function_privilege('anon', p.oid, 'execute') $$,
  '비로그인 사용자가 실행할 수 있는 함수는 없다');

select is_empty(
  $$ select p.oid::regprocedure::text from pg_proc p
     where p.pronamespace in ('public'::regnamespace, 'private'::regnamespace)
       and not coalesce('search_path=""' = any (p.proconfig), false) $$,
  '모든 함수가 search_path 를 비운다');

select is_empty(
  $$ select p.oid::regprocedure::text from pg_proc p
     where p.pronamespace = 'public'::regnamespace
       and p.prosrc !~ 'private\.require_(user|profile)\(\)' $$,
  '공개 RPC 는 모두 사용자를 확인한다');

select is_empty(
  $$ select c.oid::regclass::text from pg_class c
     where c.relnamespace in ('public'::regnamespace, 'private'::regnamespace)
       and c.relkind in ('r', 'p') and not c.relrowsecurity $$,
  'RLS 가 꺼진 테이블은 없다');

select set_eq(
  $$ select c.relname::text, a.privilege_type::text
     from pg_class c, aclexplode(c.relacl) a
     where c.relnamespace in ('public'::regnamespace, 'private'::regnamespace)
       and a.grantee = 'authenticated'::regrole $$,
  $$ values ('group_members', 'SELECT'), ('groups', 'SELECT'), ('profiles', 'SELECT') $$,
  '로그인한 사용자의 테이블 권한은 읽기 3개뿐이다');

select is_empty(
  $$ select c.relname::text from pg_class c, aclexplode(c.relacl) a
     where c.relnamespace in ('public'::regnamespace, 'private'::regnamespace)
       and a.grantee in ('anon'::regrole, 0) $$,
  '비로그인 사용자의 테이블 권한은 없다');

select is(has_schema_privilege('anon', 'private', 'usage'), false, 'anon 은 private 을 쓸 수 없다');

-- PowerSync 는 RLS 를 거치지 않으므로 읽을 수 있는 테이블을 고정한다.
select set_eq(
  $$ select schemaname || '.' || tablename from pg_publication_tables where pubname = 'powersync' $$,
  $$ values ('public.former_members'), ('public.group_members'), ('public.groups'),
     ('public.ledger_entries'), ('public.profiles'), ('public.shopping_items') $$,
  'PowerSync 로 내보내는 테이블은 6개뿐이다');

select set_eq(
  $$ select c.relname::text, a.privilege_type::text
     from pg_class c, aclexplode(c.relacl) a
     where c.relnamespace in ('public'::regnamespace, 'private'::regnamespace, 'auth'::regnamespace)
       and a.grantee = 'powersync_role'::regrole $$,
  $$ values ('former_members', 'SELECT'), ('group_members', 'SELECT'), ('groups', 'SELECT'),
     ('ledger_entries', 'SELECT'), ('profiles', 'SELECT'), ('shopping_items', 'SELECT') $$,
  'PowerSync 역할의 권한은 읽기 6개뿐이다');

select results_eq(
  $$ select rolsuper, rolcreaterole, rolcreatedb from pg_roles where rolname = 'powersync_role' $$,
  $$ values (false, false, false) $$, 'PowerSync 역할은 관리 권한이 없다');

create function public.probe() returns int language sql as 'select 1';
select is(has_function_privilege('authenticated', 'public.probe()', 'execute'), false,
  '새 함수는 기본으로 막혀 있다');

select * from finish();
rollback;
