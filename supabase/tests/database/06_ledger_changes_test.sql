-- 가계부 변경 RPC 의 권한·값 검사·충돌 규칙. 설계: docs/stages/stage-4.md 결정 5·6
begin;
select plan(82);
truncate public.ledger_entries, private.ledger_revisions, public.former_members,
  public.shopping_items, public.profiles, public.groups, public.group_members,
  public.group_invites, private.invite_attempts;
create function pg_temp.uid(who text) returns uuid language sql as
  $$ select ('00000000-0000-4000-8000-' || lpad(who, 12, '0'))::uuid $$;
create function pg_temp.login(who text) returns void language plpgsql as $$
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claims',
    json_build_object('sub', pg_temp.uid(who), 'role', 'authenticated')::text, true);
end $$;
-- 고정 id. 'f' 로 시작하면 그룹, 'e' 는 멤버, 'c' 는 지출, 'b' 는 revision 이다.
create function pg_temp.fid(kind text, n int) returns uuid language sql as
  $$ select (kind || '0000000-0000-7000-8000-' || lpad(n::text, 12, '0'))::uuid $$;
create function pg_temp.gid(n int) returns uuid language sql as $$ select pg_temp.fid('f', n) $$;
create function pg_temp.mid(n int) returns uuid language sql as $$ select pg_temp.fid('e', n) $$;
create function pg_temp.eid(n int) returns uuid language sql as $$ select pg_temp.fid('c', n) $$;
create function pg_temp.rev(n int) returns uuid language sql as $$ select pg_temp.fid('b', n) $$;
-- 'a:3334 b:3333' 을 몫으로 바꾼다.
create function pg_temp.split(spec text) returns jsonb language sql as $$
  select coalesce(jsonb_object_agg(pg_temp.uid(split_part(p, ':', 1)), split_part(p, ':', 2)::numeric), '{}')
  from regexp_split_to_table(nullif(spec, ''), ' ') p
$$;
create function pg_temp.change(op text, n int, data jsonb, previous jsonb default null)
returns jsonb language sql as $$
  select jsonb_build_object('op', op, 'id', pg_temp.eid(n), 'data', data, 'previous', previous)
$$;
-- 변경 하나를 보내고 결과를 'applied' 나 'rejected:이유' 로 돌려준다.
create function pg_temp.send(who text, op text, n int, data jsonb, previous jsonb default null)
returns text language plpgsql as $$
declare
  result jsonb;
begin
  perform pg_temp.login(who);
  result := public.apply_ledger_changes(
    pg_temp.uid(who), jsonb_build_array(pg_temp.change(op, n, data, previous))) -> 0;
  perform set_config('role', 'postgres', true);
  return concat_ws(':', result ->> 'status', result ->> 'reason');
end $$;
-- 앱처럼 shares 를 글자로 보낸다.
create function pg_temp.expense(g int, r int, extra jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('group_id', pg_temp.gid(g), 'kind', 'expense', 'amount', 10000,
    'title', ' 장보기 ', 'category', 'groceries', 'spent_on', '2026-12-24', 'paid_by', pg_temp.uid('a'),
    'shares', pg_temp.split('a:5000 b:5000')::text, 'revision', pg_temp.rev(r),
    'created_by', pg_temp.uid('d'), 'updated_at', '2020-01-01T00:00:00Z') || extra
$$;
create function pg_temp.transfer(g int, r int, extra jsonb default '{}') returns jsonb language sql as $$
  select jsonb_build_object('group_id', pg_temp.gid(g), 'kind', 'transfer', 'amount', 500,
    'title', null, 'category', null, 'spent_on', '2026-12-24', 'paid_by', pg_temp.uid('b'),
    'shares', pg_temp.split('a:500')::text, 'revision', pg_temp.rev(r)) || extra
$$;
-- 두 사람이 반씩 내는 금액으로 고친다. r 은 새 revision, base 는 고치기 전의 것이다.
create function pg_temp.money(who text, n int, won int, r int, base int, extra jsonb default '{}')
returns text language sql as $$
  select pg_temp.send(who, 'patch', n, jsonb_build_object('amount', won,
    'shares', jsonb_build_object(pg_temp.uid('a'), won / 2, pg_temp.uid('b'), won - won / 2)::text,
    'revision', pg_temp.rev(r)) || extra, jsonb_build_object('revision', pg_temp.rev(base)))
$$;
create function pg_temp.amount(n int) returns bigint language sql as
  $$ select amount from public.ledger_entries where id = pg_temp.eid(n) $$;
grant execute on all functions in schema pg_temp to public;
insert into auth.users (id, email)
select pg_temp.uid(w), w || '@example.test' from unnest(array['a', 'b', 'c', 'd']) w;
insert into profiles (id, display_name)
select pg_temp.uid(w), '이름-' || w from unnest(array['a', 'b', 'c', 'd']) w;
insert into groups (id, name) values (pg_temp.gid(1), '우리집'), (pg_temp.gid(2), 'B 의 집');
insert into group_members (id, group_id, user_id, role) values
  (pg_temp.mid(1), pg_temp.gid(1), pg_temp.uid('a'), 'owner'),
  (pg_temp.mid(2), pg_temp.gid(1), pg_temp.uid('b'), 'member'),
  (pg_temp.mid(3), pg_temp.gid(2), pg_temp.uid('b'), 'owner');

-- 추가
select is(pg_temp.send('a', 'put', 1, pg_temp.expense(1, 1)), 'applied', '추가');
select results_eq($$ select title, shares, spent_on::text, created_by, updated_at > now() - interval '5 seconds'
  from ledger_entries where id = pg_temp.eid(1) $$,
  $$ values ('장보기', pg_temp.split('a:5000 b:5000'), '2026-12-24', pg_temp.uid('a'), true) $$,
  '적은 사람과 시각은 서버가 정한다');
select is(pg_temp.send('a', 'put', 1, pg_temp.expense(1, 1, '{"title": "바뀜"}')), 'ignored', '다시 보낸 추가');
select is((select title from ledger_entries where id = pg_temp.eid(1)), '장보기', '값도 그대로');
select is(pg_temp.send('b', 'put', 1, pg_temp.expense(2, 2)), 'rejected:not_allowed', '다른 그룹의 id 로 추가');
select is(pg_temp.send('c', 'put', 2, pg_temp.expense(1, 2)), 'rejected:not_allowed', '외부인의 추가');
select is(pg_temp.send('a', 'put', 2, pg_temp.expense(99, 2)), 'rejected:not_allowed', '없는 그룹');
select is(pg_temp.send('a', 'put', 2, null), 'rejected:not_allowed', '내용 없음');
select is(pg_temp.send('a', 'delete', 1, '{}'), 'rejected:invalid', '모르는 종류');
select is(pg_temp.send('b', 'put', 3, pg_temp.transfer(1, 3)), 'applied', '송금');

-- 틀린 값. 하나도 저장되지 않는다
create temp table bad (label text, data jsonb);
insert into bad values
  ('0원', pg_temp.expense(1, 2, jsonb_build_object('amount', 0, 'shares', pg_temp.split('a:0')))),
  ('음수', pg_temp.expense(1, 2, jsonb_build_object('amount', -1, 'shares', pg_temp.split('a:-1')))),
  ('10억', pg_temp.expense(1, 2, jsonb_build_object('amount', 1000000000, 'shares', pg_temp.split('a:1000000000')))),
  ('소수', pg_temp.expense(1, 2, jsonb_build_object('amount', 1.5, 'shares', pg_temp.split('a:1.5')))),
  ('글자 금액', pg_temp.expense(1, 2, jsonb_build_object('amount', '10', 'shares', pg_temp.split('a:10')))),
  ('아주 큰 수', pg_temp.expense(1, 2, '{"amount": 1e40}')),
  ('금액 없음', pg_temp.expense(1, 2) - 'amount'),
  ('1원 모자람', pg_temp.expense(1, 2, jsonb_build_object('shares', pg_temp.split('a:5000 b:4999')))),
  ('1원 넘침', pg_temp.expense(1, 2, jsonb_build_object('shares', pg_temp.split('a:5000 b:5001')))),
  ('음수 몫', pg_temp.expense(1, 2, jsonb_build_object('shares', pg_temp.split('a:10001 b:-1')))),
  ('소수 몫', pg_temp.expense(1, 2, jsonb_build_object('shares', pg_temp.split('a:5000.5 b:4999.5')))),
  ('글자 몫', pg_temp.expense(1, 2, jsonb_build_object('shares', jsonb_build_object(pg_temp.uid('a'), '10000')))),
  ('빈 몫', pg_temp.expense(1, 2, '{"shares": "{}"}')),
  ('깨진 몫', pg_temp.expense(1, 2, '{"shares": "{"}')),
  ('배열 몫', pg_temp.expense(1, 2, '{"shares": "[10000]"}')),
  ('몫 없음', pg_temp.expense(1, 2) - 'shares'),
  ('41명', pg_temp.expense(1, 2, jsonb_build_object('amount', 41, 'shares',
    (select jsonb_object_agg(gen_random_uuid(), 1) from generate_series(1, 41))))),
  ('대문자 키', pg_temp.expense(1, 2, jsonb_build_object('shares',
    jsonb_build_object(upper(pg_temp.uid('a')::text), 10000)))),
  ('구성원이었던 적 없는 몫', pg_temp.expense(1, 2, jsonb_build_object('shares', pg_temp.split('c:10000')))),
  ('구성원이었던 적 없는 낸 사람', pg_temp.expense(1, 2, jsonb_build_object('paid_by', pg_temp.uid('c')))),
  ('낸 사람 없음', pg_temp.expense(1, 2) - 'paid_by'),
  ('revision 없음', pg_temp.expense(1, 2) - 'revision'),
  ('이미 쓴 revision', pg_temp.expense(1, 1)),
  ('종류 없음', pg_temp.expense(1, 2) - 'kind'),
  ('모르는 종류', pg_temp.expense(1, 2, '{"kind": "income"}')),
  ('카테고리 없음', pg_temp.expense(1, 2) - 'category'),
  ('카테고리 형식', pg_temp.expense(1, 2, '{"category": "식비"}')),
  ('날짜 없음', pg_temp.expense(1, 2) - 'spent_on'),
  ('없는 날짜', pg_temp.expense(1, 2, '{"spent_on": "2026-02-30"}')),
  ('날짜 낱말', pg_temp.expense(1, 2, '{"spent_on": "today"}')),
  ('시각이 붙은 날짜', pg_temp.expense(1, 2, '{"spent_on": "2026-12-24T00:00:00Z"}')),
  ('너무 먼 날짜', pg_temp.expense(1, 2, '{"spent_on": "2101-01-01"}')),
  ('긴 내용', pg_temp.expense(1, 2, jsonb_build_object('title', repeat('가', 1001)))),
  ('자기에게 송금', pg_temp.transfer(1, 2, jsonb_build_object('shares', pg_temp.split('b:500')))),
  ('두 명에게 송금', pg_temp.transfer(1, 2, jsonb_build_object('amount', 500, 'shares', pg_temp.split('a:250 b:250')))),
  ('내용 있는 송금', pg_temp.transfer(1, 2, '{"title": "용돈"}')),
  ('카테고리 있는 송금', pg_temp.transfer(1, 2, '{"category": "other"}'));
select results_eq($$ select label, pg_temp.send('a', 'put', 2, data) from bad order by label $$,
  $$ select label, 'rejected:invalid' from bad order by label $$, '틀린 값은 모두 거부');
select results_eq($$ select private.is_valid_shares(jsonb_object_agg(gen_random_uuid(), 1), n)
  from unnest(array[40, 41]) n, generate_series(1, n) group by n order by n $$,
  $$ values (true), (false) $$, '나눌 사람은 40명까지');
select is((select count(*) from ledger_entries where group_id = pg_temp.gid(1))::int, 2, '행이 늘지 않았다');
select is((select count(*) from private.ledger_revisions)::int, 2, 'revision 도 늘지 않았다');

-- 정규화: 기기가 7000.0 으로 보내도 정수로 저장한다. 객체로 보내도 받는다
select is(pg_temp.send('a', 'put', 4, pg_temp.expense(1, 4,
  '{"amount": 7000.0, "shares": "{\"00000000-0000-4000-8000-00000000000a\": 7000.0}"}')), 'applied', '7000.0');
select is((select amount || shares::text from ledger_entries where id = pg_temp.eid(4)),
  '7000{"00000000-0000-4000-8000-00000000000a": 7000}', '7000 으로 저장');
select is(pg_temp.send('a', 'put', 5, pg_temp.expense(1, 5, jsonb_build_object('title', U&'\200B \200B',
  'shares', pg_temp.split('a:0 b:10000')))), 'applied', '0원 몫과 보이지 않는 내용');
select is((select title from ledger_entries where id = pg_temp.eid(5)), null, '보이지 않는 내용은 NULL');

-- 내용·카테고리·날짜는 나중에 닿은 값
update ledger_entries set updated_at = '2020-01-01' where id = pg_temp.eid(1);
select is(pg_temp.send('b', 'patch', 1, '{"title": "장보기", "updated_at": "2030-01-01T00:00:00Z"}'),
  'applied', '같은 값');
select is((select updated_at from ledger_entries where id = pg_temp.eid(1)), '2020-01-01'::timestamptz,
  '바뀐 값이 없으면 쓰지 않는다');
select is(pg_temp.send('b', 'patch', 1, '{"title": "마트", "spent_on": "2026-12-23"}'), 'applied', '내용 수정');
select is(pg_temp.send('a', 'patch', 1, '{"category": "dining"}'), 'applied', '카테고리 수정');
select results_eq($$ select title, category, spent_on::text, amount, revision, created_by
  from ledger_entries where id = pg_temp.eid(1) $$,
  $$ values ('마트', 'dining', '2026-12-23', 10000::bigint, pg_temp.rev(1), pg_temp.uid('a')) $$,
  '보낸 필드만 바뀐다');
select is(pg_temp.send('a', 'patch', 1, '{"category": null}'), 'rejected:invalid', '카테고리를 비울 수 없다');
select is(pg_temp.send('a', 'patch', 1, '{"spent_on": "x"}'), 'rejected:invalid', '깨진 날짜');
select is(pg_temp.send('b', 'patch', 1, jsonb_build_object('created_by', pg_temp.uid('b'))), 'applied', '적은 사람 바꾸기');
select is((select created_by from ledger_entries where id = pg_temp.eid(1)), pg_temp.uid('a'), '무시된다');
select is(pg_temp.send('b', 'patch', 1, '{"kind": "transfer"}'), 'rejected:invalid', '종류는 바꿀 수 없다');
select is(pg_temp.send('b', 'patch', 1, jsonb_build_object('group_id', pg_temp.gid(2))),
  'rejected:not_allowed', '그룹은 바꿀 수 없다');

-- 돈 묶음은 먼저 닿은 값
select is(pg_temp.money('b', 1, 15000, 11, 1), 'applied', 'B 가 먼저');
select is(pg_temp.money('a', 1, 12000, 12, 1, '{"title": "치킨"}'), 'rejected:conflict', 'A 는 늦었다');
select results_eq($$ select amount, title from ledger_entries where id = pg_temp.eid(1) $$,
  $$ values (15000::bigint, '마트') $$, '저장 전체를 거부한다');
select is(pg_temp.money('b', 1, 15000, 11, 1), 'ignored', '응답을 잃고 다시 보낸 금액');
select is(pg_temp.money('a', 1, 20000, 11, 11), 'rejected:invalid', '다른 사람이 쓴 revision');
select is(pg_temp.money('b', 4, 20000, 11, 4), 'rejected:invalid', '다른 지출이 쓴 revision');
select is(pg_temp.send('a', 'patch', 1, '{"amount": 5}', jsonb_build_object('revision', pg_temp.rev(11))),
  'rejected:invalid', 'revision 없는 금액');
select is(pg_temp.send('a', 'patch', 1, jsonb_build_object('amount', 5, 'revision', pg_temp.rev(13)),
  jsonb_build_object('revision', pg_temp.rev(11))), 'rejected:invalid', '몫을 뺀 금액은 합이 틀린다');
select is(pg_temp.send('a', 'patch', 1, jsonb_build_object('amount', 5, 'revision', pg_temp.rev(13))),
  'rejected:conflict', '이전 값을 알리지 않은 금액');
select is(pg_temp.send('a', 'patch', 1, jsonb_build_object('paid_by', pg_temp.uid('b'), 'revision', pg_temp.rev(14)),
  jsonb_build_object('revision', pg_temp.rev(11))), 'applied', '낸 사람만');
select is(pg_temp.amount(1), 15000::bigint, '금액은 그대로');
-- 두 번 고친 뒤 응답을 잃었고, 그사이 다른 사람이 또 고쳤다
select is(pg_temp.money('a', 1, 100, 15, 14), 'applied', '첫 번째');
select is(pg_temp.money('a', 1, 200, 16, 15), 'applied', '두 번째');
select is(pg_temp.money('b', 1, 300, 17, 16), 'applied', '다른 사람');
select is(pg_temp.money('a', 1, 100, 15, 14), 'ignored', '첫 번째를 다시');
select is(pg_temp.money('a', 1, 200, 16, 15), 'ignored', '두 번째를 다시');
select is(pg_temp.amount(1), 300::bigint, '다른 사람의 값 유지');

-- 삭제가 이긴다
select is(pg_temp.send('a', 'patch', 1, '{"deleted_at": "x"}', jsonb_build_object('revision', pg_temp.rev(1))),
  'applied', '금액이 바뀐 줄 몰라도 삭제된다');
select is(pg_temp.send('b', 'patch', 1, '{"title": "x"}'), 'ignored', '지운 지출의 내용');
select is(pg_temp.money('b', 1, 400, 18, 17), 'rejected:deleted', '지운 지출의 금액은 알려 준다');
select is(pg_temp.send('b', 'patch', 1, '{"deleted_at": "x"}'), 'ignored', '두 번 삭제');
select is(pg_temp.send('a', 'put', 1, pg_temp.expense(1, 1)), 'ignored', '늦게 온 추가');
select ok((select deleted_at is not null from ledger_entries where id = pg_temp.eid(1)), '되살아나지 않는다');
select is(pg_temp.send('b', 'patch', 1, '{"deleted_at": null}'), 'applied', '실행 취소');
select results_eq($$ select amount, deleted_at is null from ledger_entries where id = pg_temp.eid(1) $$,
  $$ values (300::bigint, true) $$, '되살아난다');

-- 송금은 지우고 되살리기만
select is(pg_temp.send('a', 'patch', 3, '{"spent_on": "2026-12-01"}'), 'rejected:invalid', '송금 날짜');
select is(pg_temp.money('a', 3, 400, 19, 3), 'rejected:invalid', '송금 금액');
select is(pg_temp.send('a', 'patch', 3, '{"deleted_at": "x"}'), 'applied', '송금 삭제');
select is(pg_temp.send('a', 'patch', 3, '{"deleted_at": null}'), 'applied', '송금 되살리기');

-- 외부인과 내보낸 사람
create temp table before_attack as select * from ledger_entries;
select pg_temp.login('a');
select remove_member(pg_temp.gid(1), pg_temp.uid('b'));
reset role;
select is(pg_temp.send(who, 'put', 6, pg_temp.expense(1, 20)), 'rejected:not_allowed', who || ' 추가')
from unnest(array['b', 'c']) who;
select is(pg_temp.money(who, 1, 1000, 21, 17), 'rejected:not_allowed', who || ' 금액')
from unnest(array['b', 'c']) who;
select is(pg_temp.send(who, 'patch', 1, data), 'rejected:not_allowed', who || ' ' || data)
from unnest(array['b', 'c']) who,
  unnest(array['{"title": "침입"}', '{"deleted_at": "x"}', '{"deleted_at": null}']::jsonb[]) data;
select is(pg_temp.send('a', 'patch', 77, '{"title": "없음"}'), 'rejected:not_allowed', '없는 지출');
select results_eq('select * from ledger_entries order by id', 'select * from before_attack order by id', '변화 0');
select is(pg_temp.send('a', 'put', 7, pg_temp.expense(1, 22)), 'applied', '나간 사람이 든 지출은 받는다');

-- 여러 건과 요청 전체의 거부
select pg_temp.login('a');
select is((select string_agg(r ->> 'status', ',') from jsonb_array_elements(
  apply_ledger_changes(pg_temp.uid('a'), jsonb_build_array(
    pg_temp.change('put', 8, pg_temp.expense(1, 23)),
    pg_temp.change('put', 9, pg_temp.expense(1, 24, '{"amount": 1}')),
    pg_temp.change('patch', 8, '{"title": "바꿈"}')))) r), 'applied,rejected,applied', '가운데만 거부');
select throws_ok($$ select apply_ledger_changes(pg_temp.uid('b'), '[]') $$, 'P0001', 'wrong_user');
select throws_ok($$ select apply_ledger_changes(null, '[]') $$, 'P0001', 'wrong_user');
select throws_ok($$ select apply_ledger_changes(pg_temp.uid('a'),
  (select jsonb_agg(n) from generate_series(1, 101) n)) $$, 'P0001', 'invalid_request');
select throws_ok('select * from ledger_entries', '42501');
select throws_ok('select * from former_members', '42501');
select throws_ok('select * from private.ledger_revisions', '42501');
reset role;

-- 잠금: 하이픈 없는 id 로도 피할 수 없다
insert into groups (id, name) values (pg_temp.gid(4), '잠금');
select pg_temp.send('a', 'put', 40, pg_temp.expense(4, 40,
  jsonb_build_object('group_id', replace(pg_temp.gid(4)::text, '-', ''))));
select isnt((select xmax::text from groups where id = pg_temp.gid(4)), '0', '형식이 달라도 그룹을 잠근다');

-- 한도 10,000개
insert into ledger_entries (id, group_id, kind, amount, category, spent_on, paid_by, shares, revision, created_by, deleted_at)
select pg_temp.eid(100000 + n), pg_temp.gid(2), 'expense', 10, 'other', '2026-12-24', pg_temp.uid('b'),
  pg_temp.split('b:10'), pg_temp.rev(100000 + n), pg_temp.uid('b'), case when n = 10000 then now() end
from generate_series(1, 10000) n;
create function pg_temp.mine(r int) returns jsonb language sql as $$
  select pg_temp.expense(2, r, jsonb_build_object('paid_by', pg_temp.uid('b'), 'shares', pg_temp.split('b:10000')))
$$;
select is(pg_temp.send('b', 'put', 50, pg_temp.mine(50)), 'applied', '10,000번째');
select is(pg_temp.send('b', 'put', 51, pg_temp.mine(51)), 'rejected:limit_reached', '10,001번째');
select is(pg_temp.send('b', 'patch', 110000, '{"deleted_at": null}'), 'rejected:limit_reached', '되살리기');

select * from finish();
rollback;
