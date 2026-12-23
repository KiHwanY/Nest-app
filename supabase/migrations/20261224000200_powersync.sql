-- PowerSync 가 읽을 테이블과 역할. 설계: docs/stages/stage-3.md 결정 3
--
-- 이 역할은 RLS 를 거치지 않는다. 누가 무엇을 받는지는 powersync/sync-config.yaml 의
-- 조건만이 정한다. 초대 코드와 시도 기록은 절대 넣지 않는다.
--
-- 비밀번호는 여기에 적지 않는다. 로그인할 수 없는 상태로 만들고 환경마다 따로 설정한다.

do $$
begin
  if not exists (select 1 from pg_roles where rolname = 'powersync_role') then
    create role powersync_role with replication bypassrls nologin;
  end if;
end
$$;

grant usage on schema public to powersync_role;
grant select on
  public.profiles, public.groups, public.group_members, public.shopping_items
to powersync_role;

create publication powersync for table
  public.profiles, public.groups, public.group_members, public.shopping_items;
