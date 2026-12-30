-- 가계부 테이블의 제약, 나간 구성원, 닫힌 그룹. 설계: docs/stages/stage-4.md 결정 1·4
begin;
select plan(28);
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
create function pg_temp.insert_entry(
  n int, g int, kind text, amount bigint, payer text, shares jsonb,
  title text default null, category text default 'other', spent_on date default '2026-12-24'
) returns void language sql as $$
  insert into public.ledger_entries
    (id, group_id, kind, amount, title, category, spent_on, paid_by, shares, revision, created_by)
  values (pg_temp.eid(n), pg_temp.gid(g), kind, amount, title, category, spent_on,
    pg_temp.uid(payer), shares, pg_temp.rev(n), pg_temp.uid(payer))
$$;
grant execute on all functions in schema pg_temp to public;
insert into auth.users (id, email)
select pg_temp.uid(w), w || '@example.test' from unnest(array['a', 'b', 'c', 'd']) w;
insert into profiles (id, display_name)
select pg_temp.uid(w), '이름-' || w from unnest(array['a', 'b', 'c', 'd']) w;
insert into groups (id, name) values
  (pg_temp.gid(1), '우리집'), (pg_temp.gid(2), '옛집'), (pg_temp.gid(3), '혼자'), (pg_temp.gid(4), '열린 집');
insert into group_members (id, group_id, user_id, role) values
  (pg_temp.mid(1), pg_temp.gid(1), pg_temp.uid('a'), 'owner'),
  (pg_temp.mid(2), pg_temp.gid(1), pg_temp.uid('b'), 'member'),
  (pg_temp.mid(3), pg_temp.gid(1), pg_temp.uid('c'), 'member'),
  (pg_temp.mid(4), pg_temp.gid(2), pg_temp.uid('a'), 'owner'),
  (pg_temp.mid(5), pg_temp.gid(2), pg_temp.uid('b'), 'member'),
  (pg_temp.mid(6), pg_temp.gid(3), pg_temp.uid('b'), 'owner'),
  (pg_temp.mid(7), pg_temp.gid(4), pg_temp.uid('c'), 'owner');

-- 제약: 어떤 경로로도 틀린 행이 들어가지 않는다
select lives_ok($$ select pg_temp.insert_entry(1, 1, 'expense', 10000, 'a',
  pg_temp.split('a:3334 b:3333 c:3333'), '장보기') $$, '맞는 지출');
select lives_ok($$ select pg_temp.insert_entry(2, 1, 'transfer', 8166, 'c',
  pg_temp.split('b:8166'), null, null) $$, '맞는 송금');
select throws_ok($$ select pg_temp.insert_entry(9, 1, 'expense', 10000, 'a',
  pg_temp.split('a:5000 b:4999')) $$, '23514', null, '합이 1원 모자람');
select throws_ok($$ select pg_temp.insert_entry(9, 1, 'expense', 10000, 'a', '{}') $$, '23514', null, '빈 몫');
select throws_ok($$ select pg_temp.insert_entry(9, 1, 'expense', 10, 'a', '[10]') $$, '23514', null, '배열');
select throws_ok($$ select pg_temp.insert_entry(9, 1, 'income', 10, 'a', pg_temp.split('a:10')) $$,
  '23514', null, '모르는 종류');
select throws_ok($$ select pg_temp.insert_entry(9, 1, 'expense', 10, 'a', pg_temp.split('a:10'),
  null, null) $$, '23514', null, '카테고리 없는 지출');
select throws_ok($$ select pg_temp.insert_entry(9, 1, 'transfer', 10, 'a', pg_temp.split('a:10'),
  null, null) $$, '23514', null, '자기에게 송금');
select throws_ok($$ select pg_temp.insert_entry(9, 1, 'transfer', 10, 'a', pg_temp.split('b:5 c:5'),
  null, null) $$, '23514', null, '두 명에게 송금');
select throws_ok($$ select pg_temp.insert_entry(9, 1, 'transfer', 10, 'a', pg_temp.split('b:10'),
  '용돈', null) $$, '23514', null, '내용이 있는 송금');
select throws_ok($$ select pg_temp.insert_entry(9, 1, 'expense', 10, 'a', pg_temp.split('a:10'),
  null, 'other', '1999-12-31') $$, '23514', null, '너무 옛날');

-- 나간 구성원
create temp table before_leave as select * from ledger_entries;
select pg_temp.login('b');
select leave_group(pg_temp.gid(1));
reset role;
select results_eq($$ select id, user_id, name, deleted_at is null from former_members $$,
  $$ values (pg_temp.mid(2), pg_temp.uid('b'), '이름-b', true) $$, '나가면 그때의 이름을 남긴다');
select results_eq('select * from ledger_entries order by id', 'select * from before_leave order by id',
  '지출과 송금은 바뀌지 않는다');
select pg_temp.login('b');
select save_profile('새 이름');
reset role;
select is((select name from former_members), '이름-b', '나간 뒤 바꾼 이름은 전하지 않는다');
update group_members set deleted_at = null where id = pg_temp.mid(2);
select is((select count(*) from former_members where deleted_at is null)::int, 0, '다시 참여하면 뺀다');
select pg_temp.login('a');
select remove_member(pg_temp.gid(1), pg_temp.uid('b'));
reset role;
select results_eq($$ select id, name from former_members where deleted_at is null $$,
  $$ values (pg_temp.mid(2), '새 이름') $$, '내보내면 지금 이름으로 다시 남긴다');

-- 그룹 삭제: 사람이 쓴 글은 서버에서도 사라진다
select pg_temp.login('b');
select leave_group(pg_temp.gid(2));
reset role;
insert into shopping_items (id, group_id, name, quantity) values
  (pg_temp.fid('d', 1), pg_temp.gid(2), '비밀 물건', '비밀 수량'),
  (pg_temp.fid('d', 2), pg_temp.gid(4), '남는 물건', '남는 수량');
select pg_temp.insert_entry(20, 2, 'expense', 10, 'a', pg_temp.split('a:10'), '비밀 지출');
select pg_temp.insert_entry(21, 2, 'expense', 10, 'a', pg_temp.split('a:10'), '지운 비밀');
select pg_temp.insert_entry(22, 2, 'transfer', 10, 'a', pg_temp.split('b:10'), null, null);
select pg_temp.insert_entry(23, 4, 'expense', 10, 'c', pg_temp.split('c:10'), '남는 지출');
update ledger_entries set deleted_at = '2026-01-01' where id = pg_temp.eid(21);
create temp table open_before as select row(g.*)::text || row(i.*)::text || row(e.*)::text as value
  from groups g join shopping_items i on i.group_id = g.id join ledger_entries e on e.group_id = g.id
  where g.id = pg_temp.gid(4);
select pg_temp.login('a');
select delete_group(pg_temp.gid(2));
reset role;
select results_eq($$ select name, deleted_at is not null from groups where id = pg_temp.gid(2) $$,
  $$ values ('삭제된 그룹', true) $$, '그룹 이름');
select results_eq($$ select name, quantity, deleted_at is not null from shopping_items
  where group_id = pg_temp.gid(2) $$, $$ values ('삭제된 항목', null::text, true) $$, '장보기');
select results_eq($$ select title, deleted_at is not null from ledger_entries
  where group_id = pg_temp.gid(2) order by id $$,
  $$ values ('삭제된 항목', true), ('삭제된 항목', true), (null, true) $$, '지출과 송금');
select is((select deleted_at from ledger_entries where id = pg_temp.eid(21)), '2026-01-01'::timestamptz,
  '먼저 지운 시각은 유지');
select results_eq($$ select name, deleted_at is not null from former_members
  where group_id = pg_temp.gid(2) $$, $$ values ('탈퇴한 구성원', true) $$, '나간 사람의 이름');
select is((select row(g.*)::text || row(i.*)::text || row(e.*)::text
  from groups g join shopping_items i on i.group_id = g.id join ledger_entries e on e.group_id = g.id
  where g.id = pg_temp.gid(4)), (select value from open_before), '다른 그룹은 그대로');

-- 혼자 나가기도 그룹 삭제와 같다
select pg_temp.login('c');
select leave_group(pg_temp.gid(4));
reset role;
select is((select title from ledger_entries where id = pg_temp.eid(23)), '삭제된 항목', '혼자 나가기');
select is((select count(*) from former_members where group_id = pg_temp.gid(4))::int, 0,
  '닫힌 그룹에는 이름을 남기지 않는다');

-- 계정 삭제: 전에 나간 그룹까지 이름이 사라지고 금액은 남는다
select pg_temp.insert_entry(30, 3, 'expense', 10, 'b', pg_temp.split('b:10'), '혼자 쓴 비밀');
select pg_temp.login('c');
select leave_group(pg_temp.gid(1));
reset role;
update group_members set deleted_at = null where id = pg_temp.mid(3);
select pg_temp.login('b');
select delete_account();
select pg_temp.login('c');
select delete_account();
reset role;
select is((select title from ledger_entries where id = pg_temp.eid(30)), '삭제된 항목', '혼자인 그룹의 지출');
select results_eq($$ select user_id, name, deleted_at is null from former_members
  where group_id = pg_temp.gid(1) order by id $$,
  $$ values (pg_temp.uid('b'), '탈퇴한 구성원', true), (pg_temp.uid('c'), '탈퇴한 구성원', true) $$,
  '전에 나간 사람과 지금 구성원의 계정 삭제');
select is_empty($$
  select 1 from profiles where display_name ~ '이름-[bc]|새 이름'
  union all select 1 from former_members where name ~ '이름-[bc]|새 이름' $$, '이름 0건');
select results_eq('select * from ledger_entries where group_id = pg_temp.gid(1) order by id',
  'select * from before_leave order by id', '남은 사람의 지출은 그대로');

select * from finish();
rollback;
