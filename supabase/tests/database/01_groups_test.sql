-- 읽기 정책, 그룹·구성원 RPC, 소유자 불변식
begin;
select plan(32);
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
select lives_ok($$ select create_group(pg_temp.gid(1), pg_temp.mid(1), ' 우리집 ') $$, '그룹 생성');
select lives_ok($$ select create_group(pg_temp.gid(1), pg_temp.mid(1), '우리집') $$, '같은 요청 재시도');
select results_eq('select name from groups', $$ values ('우리집') $$, '그룹은 1개, 이름의 공백은 제거');
select results_eq('select role from group_members', $$ values ('owner') $$, '소유자는 1명');
select throws_ok($$ select create_group(pg_temp.gid(2), pg_temp.mid(2), '  ') $$, 'P0001', 'invalid_name');

reset role;
insert into group_members (id, group_id, user_id, role)
values (pg_temp.mid(2), pg_temp.gid(1), pg_temp.uid('b'), 'member');

select pg_temp.login('b');
select is((select count(*) from groups)::int, 1, '구성원은 그룹을 본다');
select is((select count(*) from profiles)::int, 2, '구성원은 같은 그룹의 프로필을 본다');

select pg_temp.login('c');
select is((select count(*) from groups)::int, 0, '외부인은 그룹을 못 본다');
select is((select count(*) from group_members)::int, 0, '외부인은 구성원을 못 본다');
select results_eq('select display_name from profiles', $$ values ('C') $$, '외부인은 자기 프로필만 본다');
select throws_ok($$ select create_group(pg_temp.gid(1), pg_temp.mid(9), '훔치기') $$, 'P0001', 'not_allowed');
select throws_ok($$ select create_group(pg_temp.gid(1), pg_temp.mid(1), '훔치기') $$, 'P0001', 'not_allowed');

-- 소유자 전용 RPC 6개 × (구성원, 외부인, 없는 그룹)
create function pg_temp.owner_only(target uuid) returns setof text language plpgsql as $$
declare q text;
begin
  foreach q in array array[
    'select rename_group(%L, ''x'')', 'select delete_group(%L)',
    'select get_or_create_invite(%L)', 'select revoke_invite(%L)',
    'select remove_member(%L, pg_temp.uid(''a''))', 'select transfer_ownership(%L, pg_temp.uid(''b''))'
  ] loop
    begin
      execute format(q, target);
      return next 'allowed: ' || q;
    exception when others then
      if sqlerrm <> 'not_allowed' then return next sqlerrm || ': ' || q; end if;
    end;
  end loop;
end $$;
select is_empty($$ select pg_temp.owner_only(pg_temp.gid(1)) $$, '외부인은 모두 not_allowed');
select is_empty($$ select pg_temp.owner_only(pg_temp.gid(99)) $$, '없는 그룹도 같은 응답');
select throws_ok($$ select leave_group(pg_temp.gid(1)) $$, 'P0001', 'not_allowed');
select pg_temp.login('b');
select is_empty($$ select pg_temp.owner_only(pg_temp.gid(1)) $$, '구성원은 모두 not_allowed');

select pg_temp.login('a');
select throws_ok($$ select leave_group(pg_temp.gid(1)) $$, 'P0001', 'owner_must_transfer');
select throws_ok($$ select remove_member(pg_temp.gid(1), pg_temp.uid('a')) $$, 'P0001', 'not_allowed');
select throws_ok($$ select transfer_ownership(pg_temp.gid(1), pg_temp.uid('c')) $$, 'P0001', 'not_allowed');
select lives_ok($$ select rename_group(pg_temp.gid(1), '새 이름') $$, '소유자는 이름을 바꾼다');
select lives_ok($$ select transfer_ownership(pg_temp.gid(1), pg_temp.uid('b')) $$, '소유권 넘기기');
select results_eq(
  'select user_id, role from group_members order by role desc',
  $$ values (pg_temp.uid('b'), 'owner'), (pg_temp.uid('a'), 'member') $$, '역할이 서로 바뀐다');
select lives_ok($$ select leave_group(pg_temp.gid(1)) $$, '넘긴 뒤에는 나갈 수 있다');
select is((select count(*) from groups)::int, 0, '나가면 그룹이 보이지 않는다');

select pg_temp.login('b');
select is((select deleted_at is not null from group_members where user_id = pg_temp.uid('a')), true,
  '나간 사람의 행은 남는다');
select is((select count(*) from profiles)::int, 1, '나간 사람의 프로필은 보이지 않는다');
select lives_ok($$ select leave_group(pg_temp.gid(1)) $$, '혼자인 소유자는 나갈 수 있다');
reset role;
select is((select deleted_at is not null from groups where id = pg_temp.gid(1)), true, '그룹도 삭제된다');
select is((select count(*) from group_members where deleted_at is null)::int, 0, '남은 구성원이 없다');

select pg_temp.login('c');
select lives_ok($$ select create_group(pg_temp.gid(n), pg_temp.mid(n), 'g') from generate_series(10, 19) n $$,
  '그룹 10개까지');
select throws_ok($$ select create_group(pg_temp.gid(20), pg_temp.mid(20), 'g') $$, 'P0001', 'limit_reached');

select set_config('request.jwt.claims', '{"role":"authenticated"}', true);
select throws_ok($$ select save_profile('x') $$, 'P0001', 'not_authenticated');

select * from finish();
rollback;
