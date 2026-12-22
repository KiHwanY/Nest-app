-- 인증·그룹 테이블과 읽기 권한. 설계: docs/stages/stage-2.md 결정 4
-- 앱 역할에는 읽기만 허용한다. 쓰기는 다음 마이그레이션의 RPC 로만 한다.

-- 함수 실행 권한은 기본이 전체 공개다. 앞으로 만들 함수는 모두 막고 시작한다.
alter default privileges revoke execute on functions from public;

create schema private;
revoke all on schema private from public;
-- 정책이 private 함수를 부르려면 필요하다. Data API 에는 노출되지 않는다.
grant usage on schema private to authenticated;

create table public.profiles (
  -- 사용자 id. 계정을 지워도 정산 기록이 참조하므로 auth.users 외래 키를 두지 않는다.
  id uuid primary key,
  display_name text not null check (char_length(btrim(display_name)) between 1 and 200),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table public.groups (
  id uuid primary key,
  name text not null check (char_length(btrim(name)) between 1 and 200),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table public.group_members (
  id uuid primary key,
  group_id uuid not null references public.groups (id),
  user_id uuid not null references public.profiles (id),
  role text not null check (role in ('owner', 'member')),
  joined_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (group_id, user_id)
);

create index group_members_user_id_idx on public.group_members (user_id);
create unique index group_members_one_owner_idx on public.group_members (group_id)
  where role = 'owner' and deleted_at is null;

create table public.group_invites (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups (id),
  code text not null unique check (code ~ '^[0-9A-HJKMNP-TV-Z]{8}$'),
  expires_at timestamptz not null,
  used_count int not null default 0,
  max_uses int not null,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  check (used_count between 0 and max_uses)
);

create unique index group_invites_one_active_idx on public.group_invites (group_id)
  where revoked_at is null;

create table private.invite_attempts (
  id bigint generated always as identity primary key,
  user_id uuid not null,
  code text not null,
  attempted_at timestamptz not null default now()
);

create index invite_attempts_user_id_idx on private.invite_attempts (user_id, attempted_at);

alter table public.profiles enable row level security;
alter table public.groups enable row level security;
alter table public.group_members enable row level security;
alter table public.group_invites enable row level security;
alter table private.invite_attempts enable row level security;

revoke all on public.profiles, public.groups, public.group_members, public.group_invites
  from anon, authenticated;
grant select on public.profiles, public.groups, public.group_members to authenticated;

-- group_members 정책이 자기 자신을 조회하면 무한 재귀(42P17)가 나므로 definer 함수로 뺀다.
create function private.my_group_ids() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select group_id from public.group_members
  where user_id = (select auth.uid()) and deleted_at is null
$$;

create function private.my_peer_ids() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select peer.user_id
  from public.group_members me
  join public.group_members peer on peer.group_id = me.group_id
  where me.user_id = (select auth.uid())
    and me.deleted_at is null and peer.deleted_at is null
$$;

revoke execute on function private.my_group_ids(), private.my_peer_ids() from public;
grant execute on function private.my_group_ids(), private.my_peer_ids() to authenticated;

create policy "나와 같은 그룹 구성원의 프로필" on public.profiles
  for select to authenticated
  using (id = (select auth.uid()) or id in (select private.my_peer_ids()));

create policy "내가 속한 그룹" on public.groups
  for select to authenticated
  using (deleted_at is null and id in (select private.my_group_ids()));

create policy "내가 속한 그룹의 구성원" on public.group_members
  for select to authenticated
  using (group_id in (select private.my_group_ids()));
