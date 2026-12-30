-- 초대 수명, 추측 제한, 내보내기 뒤 재참여
begin;
select plan(39);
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

create temp table codes (label text primary key, code text);
grant all on codes to public;
select pg_temp.login('a');
select create_group(pg_temp.gid(1), pg_temp.mid(1), '우리집');
insert into codes select 'first', code from get_or_create_invite(pg_temp.gid(1));
select matches((select code from codes), '^[0-9A-HJKMNP-TV-Z]{8}$', '코드 형식');
select results_eq($$ select code, remaining_uses from get_or_create_invite(pg_temp.gid(1)) $$,
  $$ select code, 10 from codes $$, '유효한 코드는 다시 쓴다');
select is((select expires_at from get_or_create_invite(pg_temp.gid(1))), now() + interval '7 days', '7일');
select throws_ok('select * from group_invites', '42501', null, '소유자도 테이블은 못 읽는다');

create function pg_temp.join_as(who text, n int, code text) returns text language plpgsql as $$
begin
  perform pg_temp.login(who);
  if not register_invite_attempt(code) then return 'rate_limited'; end if;
  return accept_invite(pg_temp.mid(n), code) ->> 'status';
end $$;
create function pg_temp.code(l text) returns text language sql as $$ select code from codes where label = l $$;
reset role; -- 보조 함수가 RLS 를 받지 않도록 관리자 소유로 만든다
create function pg_temp.live() returns int language sql security definer as
  $$ select count(*)::int from public.group_members where deleted_at is null $$;
grant execute on function pg_temp.live() to public;

-- 기록하지 않은 코드는 맞든 틀리든 같은 이유로 거부한다. 남의 기록도 쓸 수 없다.
select pg_temp.login('c');
select register_invite_attempt(pg_temp.code('first'));
select pg_temp.login('b');
select register_invite_attempt('YYYYYYYY');
select throws_ok($$ select accept_invite(pg_temp.mid(2), pg_temp.code('first')) $$,
  'P0001', 'attempt_required', '기록하지 않은 올바른 코드');
select throws_ok($$ select accept_invite(pg_temp.mid(2), 'ZZZZZZZZ') $$,
  'P0001', 'attempt_required', '기록하지 않은 틀린 코드');
reset role;
delete from private.invite_attempts;

select is(pg_temp.join_as('b', 2, 'ZZZZZZZZ'), 'invalid', '없는 코드');
select is(pg_temp.join_as('b', 2, pg_temp.code('first') || 'ZZZZZZZZZZZZ'), 'invalid', '긴 코드');
select is(pg_temp.join_as('b', 2, null), 'invalid', 'null 코드');
select throws_ok($$ select pg_temp.join_as('b', null, pg_temp.code('first')) $$,
  'P0001', 'not_allowed', '멤버 id 가 없으면 DB 오류를 드러내지 않고 거부한다');
select throws_ok($$ select pg_temp.join_as('b', 1, pg_temp.code('first')) $$,
  'P0001', 'not_allowed', '이미 쓰는 멤버 id');
select is(pg_temp.join_as('b', 2, pg_temp.code('first')), 'joined', '참여');
select is(pg_temp.join_as('b', 3, pg_temp.code('first')), 'already_member', '재시도는 횟수를 쓰지 않는다');
reset role;
select is((select used_count from group_invites), 1, '사용 횟수 1');
select is((select count(*) from private.invite_attempts where code = pg_temp.code('first'))::int, 0,
  '맞는 코드는 틀린 횟수에 남지 않는다');

-- 내보내기: 보던 데이터가 사라지고 기존 코드로 돌아올 수 없다.
select pg_temp.login('a');
select remove_member(pg_temp.gid(1), pg_temp.uid('b'));
select lives_ok($$ select remove_member(pg_temp.gid(1), pg_temp.uid('b')) $$, '내보내기 재시도');
select pg_temp.login('b');
select is((select count(*) from groups)::int, 0, '내보내진 사람은 그룹을 못 본다');
select is((select count(*) from group_members)::int, 0, '내보내진 사람은 구성원을 못 본다');
select is(pg_temp.join_as('b', 2, pg_temp.code('first')), 'invalid', '기존 코드는 취소됐다');
select pg_temp.login('a');
insert into codes select 'second', code from get_or_create_invite(pg_temp.gid(1));
select is(pg_temp.join_as('b', 4, pg_temp.code('second')), 'joined', '새 코드로는 돌아올 수 있다');
reset role;
select is((select count(*) from group_members where user_id = pg_temp.uid('b'))::int, 1, '기존 행을 되살린다');

-- 재발급·취소·만료·횟수 초과. 틀린 기록이 쌓이지 않게 매번 비운다.
delete from private.invite_attempts;
select pg_temp.login('a');
insert into codes select 'third', code from get_or_create_invite(pg_temp.gid(1), true);
select is(pg_temp.join_as('c', 5, pg_temp.code('second')), 'invalid', '재발급 전 코드');
select pg_temp.login('a');
select revoke_invite(pg_temp.gid(1));
select is(pg_temp.join_as('c', 5, pg_temp.code('third')), 'invalid', '취소한 코드');
select pg_temp.login('a');
insert into codes select 'fourth', code from get_or_create_invite(pg_temp.gid(1));
reset role;
update group_invites set expires_at = now() where code = pg_temp.code('fourth');
select is(pg_temp.join_as('c', 5, pg_temp.code('fourth')), 'invalid', '만료된 코드');
reset role;
update group_invites set expires_at = now() + interval '1 day', used_count = max_uses
  where code = pg_temp.code('fourth');
select is(pg_temp.join_as('c', 5, pg_temp.code('fourth')), 'invalid', '횟수를 다 쓴 코드');
select is(pg_temp.live(), 2, '구성원 증가 0');

-- 추측 제한
reset role;
delete from private.invite_attempts;
update group_invites set used_count = 0 where code = pg_temp.code('fourth');
select is((select string_agg(distinct pg_temp.join_as('c', 5, 'ZZZZZZZZ'), ',') from generate_series(1, 10)),
  'invalid', '10회까지는 invalid');
select is(pg_temp.join_as('c', 5, pg_temp.code('fourth')), 'rate_limited', '11번째는 올바른 코드도 차단');
select throws_ok($$ select accept_invite(pg_temp.mid(5), pg_temp.code('fourth')) $$,
  'P0001', 'attempt_required', '한도를 넘긴 코드는 바로 보내도 확인해 주지 않는다');
reset role;
update private.invite_attempts set attempted_at = now() - interval '61 minutes';
select is(pg_temp.join_as('c', 5, pg_temp.code('fourth')), 'joined', '1시간이 지나면 풀린다');

-- 정원
reset role;
create temp table crowd as select gen_random_uuid() as id from generate_series(1, 17);
insert into auth.users (id) select id from crowd;
insert into profiles (id, display_name) select id, 'x' from crowd;
insert into group_members (id, group_id, user_id, role)
  select gen_random_uuid(), pg_temp.gid(1), id, 'member' from crowd;
select is(pg_temp.live(), 20, '정원 20명');
insert into auth.users (id) values (pg_temp.uid('d'));
select is((select count(*) from profiles where id = pg_temp.uid('d'))::int, 0, 'D 는 프로필이 없다');
select throws_ok($$ select pg_temp.join_as('d', 6, pg_temp.code('fourth')) $$, 'P0001', 'profile_required');
select pg_temp.login('d');
select throws_ok(format('select save_profile(%L)', name), 'P0001', 'invalid_name', label)
from (values (U&'\2060', 'word joiner 만 있는 이름'), (U&'\3164', '한글 채움 문자만 있는 이름'),
  (U&'\200D\FE0F', '이모지 연결 문자만 있는 이름'), (U&'\+0E0100', '이체자 선택자만 있는 이름')) v(name, label);
select save_profile(U&'\202E엄\200B마\000A아빠 👨‍👩‍👧');
select is((select display_name from profiles), '엄마 아빠 👨‍👩‍👧', '숨은 문자는 지우고 이모지는 남긴다');
select save_profile('D');
select is(pg_temp.join_as('d', 6, pg_temp.code('fourth')), 'group_full', '정원 초과');

select * from finish();
rollback;
