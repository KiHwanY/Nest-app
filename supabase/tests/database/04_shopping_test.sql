-- 장보기 변경 RPC 의 권한과 충돌 규칙. 설계: docs/stages/stage-3.md 결정 4·5
begin;
select plan(60);
truncate public.ledger_entries, private.ledger_revisions, public.former_members, public.shopping_items, public.profiles, public.groups, public.group_members,
  public.group_invites, private.invite_attempts;
create function pg_temp.uid(who text) returns uuid language sql as
  $$ select ('00000000-0000-4000-8000-' || lpad(who, 12, '0'))::uuid $$;
create function pg_temp.login(who text) returns void language plpgsql as $$
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.uid(who), 'role', 'authenticated')::text, true);
end $$;
-- 고정 id. 'f' 로 시작하면 그룹, 'e' 는 멤버, 'd' 는 항목이다.
create function pg_temp.gid(n int) returns uuid language sql as
  $$ select ('f0000000-0000-7000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.mid(n int) returns uuid language sql as
  $$ select ('e0000000-0000-7000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.item(n int) returns uuid language sql as
  $$ select ('d0000000-0000-7000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.change(op text, n int, data jsonb, previous jsonb default null)
returns jsonb language sql as $$
  select jsonb_build_object('op', op, 'id', pg_temp.item(n), 'data', data, 'previous', previous)
$$;
-- 변경 하나를 보내고 결과를 'applied' 나 'rejected:이유' 로 돌려준다.
create function pg_temp.send(who text, op text, n int, data jsonb, previous jsonb default null)
returns text language plpgsql as $$
declare
  result jsonb;
begin
  perform pg_temp.login(who);
  result := public.apply_shopping_changes(
    pg_temp.uid(who), jsonb_build_array(pg_temp.change(op, n, data, previous))) -> 0;
  perform set_config('role', 'postgres', true);
  return concat_ws(':', result ->> 'status', result ->> 'reason');
end $$;
create function pg_temp.put(who text, n int, g int, name text default '우유') returns text
language sql as $$
  select pg_temp.send(who, 'put', n, jsonb_build_object(
    'group_id', pg_temp.gid(g), 'name', name, 'updated_at', '2020-01-01T00:00:00Z'))
$$;
create function pg_temp.old(n int) returns void language sql as $$
  update public.shopping_items set updated_at = '2020-01-01' where id = pg_temp.item(n)
$$;
grant execute on all functions in schema pg_temp to public;

insert into auth.users (id, email)
select pg_temp.uid(w), w || '@example.test' from unnest(array['a', 'b', 'c']) w;
insert into profiles (id, display_name)
select pg_temp.uid(w), upper(w) from unnest(array['a', 'b', 'c']) w;
insert into groups (id, name) values
  (pg_temp.gid(1), '우리집'), (pg_temp.gid(2), 'B 의 집'), (pg_temp.gid(3), '혼자');
insert into group_members (id, group_id, user_id, role) values
  (pg_temp.mid(1), pg_temp.gid(1), pg_temp.uid('a'), 'owner'),
  (pg_temp.mid(2), pg_temp.gid(1), pg_temp.uid('b'), 'member'),
  (pg_temp.mid(3), pg_temp.gid(2), pg_temp.uid('b'), 'owner'),
  (pg_temp.mid(4), pg_temp.gid(3), pg_temp.uid('c'), 'owner');

-- 추가
select is(pg_temp.put('a', 1, 1, ' 우유 '), 'applied', '추가');
select results_eq($$ select name, quantity, updated_at > now() - interval '5 seconds'
  from shopping_items where id = pg_temp.item(1) $$, $$ values ('우유', null::text, true) $$,
  '공백을 지우고 기기 시각은 쓰지 않는다');
select is(pg_temp.put('a', 1, 1, '두유'), 'ignored', '다시 보낸 추가는 무시');
select is((select name from shopping_items where id = pg_temp.item(1)), '우유', '값도 그대로');
select is(pg_temp.put('b', 1, 2), 'rejected:not_allowed', '다른 그룹에 있는 id 로 추가할 수 없다');
select is(pg_temp.put('c', 2, 1), 'rejected:not_allowed', '외부인의 추가');
select is(pg_temp.put('a', 2, 99), 'rejected:not_allowed', '없는 그룹');
select is(pg_temp.put('a', 2, 1, '  '), 'rejected:invalid', '빈 이름');
select is(pg_temp.put('a', 2, 1, repeat('가', 1001)), 'rejected:invalid', '너무 긴 이름');
select is(pg_temp.send('a', 'put', 2, jsonb_build_object('group_id', pg_temp.gid(1))),
  'rejected:invalid', '이름 없음');
select is(pg_temp.send('a', 'put', 2, '{"group_id": "x", "name": "우유"}'), 'rejected:invalid', '깨진 그룹 id');
select is(pg_temp.send('a', 'put', 2, null), 'rejected:not_allowed', '내용 없음');
select is(pg_temp.send('a', 'delete', 1, '{}'), 'rejected:invalid', '모르는 종류');

-- 수정
select pg_temp.old(1);
select is(pg_temp.send('b', 'patch', 1, '{"quantity": " 2개 "}'), 'applied', '구성원의 수정');
select results_eq($$ select name, quantity, updated_at > now() - interval '5 seconds'
  from shopping_items where id = pg_temp.item(1) $$, $$ values ('우유', '2개', true) $$,
  '보낸 필드만 바뀐다');
select pg_temp.old(1);
select is(pg_temp.send('b', 'patch', 1, '{"quantity": "2개", "updated_at": "2030-01-01T00:00:00Z"}'),
  'applied', '같은 값 재전송');
select is((select updated_at from shopping_items where id = pg_temp.item(1)), '2020-01-01'::timestamptz,
  '바뀐 값이 없으면 쓰지 않는다');
select is(pg_temp.send('a', 'patch', 1, '{"quantity": ""}'), 'applied', '수량 비우기');
select is((select quantity from shopping_items where id = pg_temp.item(1)), null, '빈 수량은 NULL');
select is(pg_temp.send('a', 'patch', 1, '{"name": null}'), 'rejected:invalid', '이름을 비울 수 없다');
select is(pg_temp.send('c', 'patch', 1, '{"name": "침입"}'), 'rejected:not_allowed', '외부인의 수정');
select is(pg_temp.send('c', 'patch', 1, '{"deleted_at": "x"}'), 'rejected:not_allowed', '외부인의 삭제');
select is(pg_temp.send('a', 'patch', 77, '{"name": "없음"}'), 'rejected:not_allowed', '없는 항목');
select is(pg_temp.send('b', 'patch', 1, jsonb_build_object('group_id', pg_temp.gid(2))),
  'rejected:not_allowed', '그룹은 바꿀 수 없다');

-- 체크: 켤 때 이미 켜져 있으면 처음 시각을 유지한다
select is(pg_temp.send('a', 'patch', 1, '{"checked_at": "2050-01-01T00:00:00Z"}'), 'applied', '체크');
select ok((select checked_at < now() + interval '5 seconds' from shopping_items where id = pg_temp.item(1)),
  '체크 시각은 서버가 정한다');
update shopping_items set checked_at = '2021-01-01' where id = pg_temp.item(1);
select is(pg_temp.send('b', 'patch', 1, '{"checked_at": "2050-01-01T00:00:00Z"}'), 'applied', '둘 다 체크');
select is((select checked_at from shopping_items where id = pg_temp.item(1)), '2021-01-01'::timestamptz,
  '처음 체크한 시각 유지');

-- 삭제 대 체크 해제
select is(pg_temp.send('b', 'patch', 1, '{"checked_at": null}'), 'applied', '체크 해제');
select is(pg_temp.send('a', 'patch', 1, '{"deleted_at": "x"}', '{"checked_at": "2021-01-01T00:00:00Z"}'),
  'ignored', '완료로 알고 지웠지만 해제된 항목은 남긴다');
select is((select deleted_at from shopping_items where id = pg_temp.item(1)), null, '항목 유지');

-- 삭제 대 수정
select is(pg_temp.send('a', 'patch', 1, '{"deleted_at": "x"}', '{"checked_at": null}'), 'applied', '삭제');
select is(pg_temp.send('b', 'patch', 1, '{"name": "두유"}'), 'ignored', '삭제된 항목의 수정은 무시');
select is(pg_temp.send('b', 'patch', 1, '{"checked_at": "x"}'), 'ignored', '삭제된 항목의 체크는 무시');
select is(pg_temp.send('b', 'patch', 1, '{"deleted_at": "x"}'), 'ignored', '두 번 삭제');
select is(pg_temp.put('a', 1, 1), 'ignored', '늦게 온 추가는 되살리지 않는다');
select results_eq($$ select name, deleted_at is not null from shopping_items where id = pg_temp.item(1) $$,
  $$ values ('우유', true) $$, '삭제 유지');
select is(pg_temp.send('c', 'patch', 1, '{"deleted_at": null}'), 'rejected:not_allowed', '외부인의 되살리기');
select is(pg_temp.send('b', 'patch', 1, '{"deleted_at": null}'), 'applied', '실행 취소');
select is((select deleted_at from shopping_items where id = pg_temp.item(1)), null, '되살아난다');

-- 담당자
select is(pg_temp.send('a', 'patch', 1, jsonb_build_object('assignee_id', pg_temp.uid('b'))), 'applied', '담당자');
select is((select assignee_id from shopping_items where id = pg_temp.item(1)), pg_temp.uid('b'), '담당자 저장');
select is(pg_temp.send('a', 'patch', 1, jsonb_build_object('assignee_id', pg_temp.uid('c'))), 'applied', '외부인 지정');
select is((select assignee_id from shopping_items where id = pg_temp.item(1)), null, '구성원이 아니면 비운다');
select pg_temp.send('a', 'patch', 1, jsonb_build_object('assignee_id', pg_temp.uid('b')));
select pg_temp.login('a');
select remove_member(pg_temp.gid(1), pg_temp.uid('b'));
reset role;
select is((select assignee_id from shopping_items where id = pg_temp.item(1)), null, '내보내면 담당자를 비운다');
select is(pg_temp.send('b', 'patch', 1, '{"name": "침입"}'), 'rejected:not_allowed', '내보낸 사람의 수정');
select is(pg_temp.put('b', 3, 1), 'rejected:not_allowed', '내보낸 사람의 추가');

-- 계정을 지운 사람도 담당자로 남지 않는다
insert into auth.users (id, email) values (pg_temp.uid('d'), 'd@example.test');
insert into profiles (id, display_name) values (pg_temp.uid('d'), 'D');
insert into group_members (id, group_id, user_id, role)
values (pg_temp.mid(5), pg_temp.gid(1), pg_temp.uid('d'), 'member');
select pg_temp.send('a', 'patch', 1, jsonb_build_object('assignee_id', pg_temp.uid('d')));
select is((select assignee_id from shopping_items where id = pg_temp.item(1)), pg_temp.uid('d'), '담당자 지정');
select pg_temp.login('d');
select delete_account();
reset role;
select is((select assignee_id from shopping_items where id = pg_temp.item(1)), null, '계정을 지우면 담당자를 비운다');

-- 잠금: 하이픈 없는 id 로도 피할 수 없다. 행을 잠그면 xmax 가 채워진다.
insert into groups (id, name) values (pg_temp.gid(4), '잠금');
select is((select xmax::text from groups where id = pg_temp.gid(4)), '0', '아직 잠기지 않았다');
select pg_temp.send('a', 'put', 40, jsonb_build_object(
  'group_id', replace(pg_temp.gid(4)::text, '-', ''), 'name', '우유'));
select isnt((select xmax::text from groups where id = pg_temp.gid(4)), '0', '형식이 달라도 그룹을 잠근다');

-- 여러 건: 하나가 거부돼도 나머지는 반영되고 순서가 유지된다
select pg_temp.login('a');
select is(apply_shopping_changes(pg_temp.uid('a'), jsonb_build_array(
    pg_temp.change('put', 10, jsonb_build_object('group_id', pg_temp.gid(1), 'name', '달걀')),
    pg_temp.change('patch', 77, '{"name": "없음"}'),
    pg_temp.change('patch', 10, '{"quantity": "한 판"}'))) #>> '{1,status}', 'rejected', '가운데만 거부');
reset role;
select is((select quantity from shopping_items where id = pg_temp.item(10)), '한 판', '나머지는 반영');

-- 요청 전체를 거부하는 경우
select pg_temp.login('b');
select throws_ok($$ select apply_shopping_changes(pg_temp.uid('a'), '[]') $$, 'P0001', 'wrong_user');
select throws_ok($$ select apply_shopping_changes(null, '[]') $$, 'P0001', 'wrong_user');
select throws_ok($$ select apply_shopping_changes(pg_temp.uid('b'),
  (select jsonb_agg(n) from generate_series(1, 101) n)) $$, 'P0001', 'invalid_request');
select throws_ok($$ select * from shopping_items $$, '42501');

-- 한도 1,000개
reset role;
insert into shopping_items (id, group_id, name)
select pg_temp.item(1000 + n), pg_temp.gid(2), '채우기' from generate_series(1, 1000) n;
select is(pg_temp.put('b', 20, 2), 'rejected:limit_reached', '1,001번째 항목');

-- 계정 삭제: 혼자인 그룹의 항목 내용도 남지 않는다
select pg_temp.send('c', 'put', 30, jsonb_build_object('group_id', pg_temp.gid(3), 'name', '비밀', 'quantity', '1'));
select pg_temp.login('c');
select delete_account();
reset role;
select results_eq($$ select name, quantity, deleted_at is not null from shopping_items
  where id = pg_temp.item(30) $$, $$ values ('삭제된 항목', null::text, true) $$, '항목 내용 제거');
select throws_ok($$ select pg_temp.put('c', 31, 3) $$, 'P0001', 'not_authenticated');

select * from finish();
rollback;
