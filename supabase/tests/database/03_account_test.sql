-- 프로필과 계정 삭제
begin;
select plan(16);
-- 개발 중 쌓인 데이터의 영향을 받지 않게 비운다. 끝나면 rollback 으로 되돌아온다.
truncate public.ledger_entries, private.ledger_revisions, public.former_members, public.shopping_items, public.profiles, public.groups, public.group_members, public.group_invites,
  private.invite_attempts;
create function pg_temp.login(who text) returns void language plpgsql as $$
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.uid(who), 'role', 'authenticated')::text, true);
end $$;
create function pg_temp.uid(who text) returns uuid language sql as
  $$ select ('00000000-0000-4000-8000-' || lpad(who, 12, '0'))::uuid $$;
-- 고정 id. 'f' 로 시작하면 그룹, 'e' 로 시작하면 멤버 행이다.
create function pg_temp.gid(n int) returns uuid language sql as
  $$ select ('f0000000-0000-7000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.mid(n int) returns uuid language sql as
  $$ select ('e0000000-0000-7000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
grant execute on all functions in schema pg_temp to public;
insert into auth.users (id, email)
select pg_temp.uid(w), w || '@example.test' from unnest(array['a', 'b', 'c']) w;
insert into public.profiles (id, display_name)
select pg_temp.uid(w), upper(w) from unnest(array['a', 'b', 'c']) w;

select pg_temp.login('a');
select create_group(pg_temp.gid(1), pg_temp.mid(1), '우리집');
select create_group(pg_temp.gid(2), pg_temp.mid(2), '혼자');
reset role;
insert into group_members (id, group_id, user_id, role, joined_at) values
  (pg_temp.mid(3), pg_temp.gid(1), pg_temp.uid('b'), 'member', now() - interval '1 day'),
  (pg_temp.mid(4), pg_temp.gid(1), pg_temp.uid('c'), 'member', now() - interval '2 days');
update profiles set updated_at = '2020-01-01';

select pg_temp.login('a');
select save_profile('A');
select is((select updated_at from profiles where id = pg_temp.uid('a')), '2020-01-01'::timestamptz,
  '같은 이름이면 쓰지 않는다');
select lives_ok($$ select save_profile(' 엄마 ') $$, '이름 변경');
select is((select display_name from profiles where id = pg_temp.uid('a')), '엄마', '공백 제거');
select throws_ok($$ select save_profile(repeat('가', 201)) $$, 'P0001', 'invalid_name');
select throws_ok($$ select save_profile(null) $$, 'P0001', 'invalid_name');

select lives_ok('select delete_account()', '계정 삭제');
select is((select count(*) from groups)::int, 0, '기존 토큰으로 그룹을 못 본다');
select is((select count(*) from group_members)::int, 0, '기존 토큰으로 구성원을 못 본다');
select throws_ok($$ select save_profile('부활') $$, 'P0001', 'not_authenticated');
select throws_ok('select delete_account()', 'P0001', 'not_authenticated');

reset role;
select is((select count(*) from auth.users where id = pg_temp.uid('a'))::int, 0, 'auth.users 에서 삭제');
select is((select user_id from group_members where group_id = pg_temp.gid(1) and role = 'owner'
  and deleted_at is null), pg_temp.uid('c'), '가장 먼저 참여한 구성원이 소유자');
select is((select count(*) from group_members where group_id = pg_temp.gid(1) and deleted_at is null)::int, 2,
  '남은 구성원 2명');
select results_eq($$ select name, deleted_at is not null from groups where id = pg_temp.gid(2) $$,
  $$ values ('삭제된 그룹', true) $$, '혼자인 그룹은 이름을 바꾸고 삭제');
select is((select count(*) from profiles where display_name = '엄마')::int, 0, '이름이 남지 않는다');
select is((select display_name from profiles where id = pg_temp.uid('a')), '탈퇴한 구성원', '프로필 행은 남는다');

select * from finish();
rollback;
