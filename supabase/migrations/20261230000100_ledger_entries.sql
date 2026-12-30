-- 공유 가계부의 테이블과, 나간 구성원·닫힌 그룹의 처리. 설계: docs/stages/stage-4.md
--
-- 읽기는 PowerSync, 쓰기는 apply_ledger_changes 로만 한다. 앱 역할에는 테이블
-- 권한을 주지 않는다. 금액은 원 단위 정수다.

-- 몫은 {"<사용자 id>": 원} 이고 합이 금액과 같다. 어떤 경로로도 합이 틀린 행이
-- 저장되지 않게 테이블이 직접 검사한다.
create function private.is_valid_shares(shares jsonb, amount bigint) returns boolean
language plpgsql immutable set search_path = '' as $$
declare
  key text;
  value jsonb;
  won numeric;
  people int := 0;
  total numeric := 0;
begin
  if shares is null or jsonb_typeof(shares) <> 'object' then
    return false;
  end if;
  for key, value in select * from jsonb_each(shares) loop
    if key !~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' or jsonb_typeof(value) <> 'number' then
      return false;
    end if;
    won := value::numeric;
    if won < 0 or won <> trunc(won) then
      return false;
    end if;
    people := people + 1;
    total := total + won;
  end loop;
  return coalesce(people between 1 and 40 and total = amount, false);
end
$$;

-- 송금은 "보낸 사람이 냈고 받은 사람의 몫이 전액" 인 행이다.
create function private.is_valid_transfer(shares jsonb, sender uuid) returns boolean
language sql immutable set search_path = '' as $$
  select count(*) = 1 and bool_and(person <> sender::text)
  from jsonb_object_keys(shares) person
$$;

create table public.ledger_entries (
  id uuid primary key,
  group_id uuid not null references public.groups (id),
  kind text not null check (kind in ('expense', 'transfer')),
  amount bigint not null check (amount between 1 and 999999999),
  title text check (char_length(title) between 1 and 1000 and title = btrim(title)),
  category text check (category ~ '^[a-z_]{1,30}$'),
  -- 시간대 없는 날짜. 어디서 봐도 적은 날 그대로다.
  spent_on date not null check (spent_on between '2000-01-01' and '2100-12-31'),
  paid_by uuid not null references public.profiles (id),
  shares jsonb not null,
  -- 금액·낸 사람·몫을 쓸 때마다 앱이 새로 만든다. 충돌 판정에 쓴다.
  revision uuid not null,
  created_by uuid not null references public.profiles (id),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  check (private.is_valid_shares(shares, amount)),
  check (case kind
    when 'transfer' then category is null and title is null
      and private.is_valid_transfer(shares, paid_by)
    else category is not null
  end)
);

create index ledger_entries_group_id_idx on public.ledger_entries (group_id);
-- 한도를 셀 때 쓴다.
create index ledger_entries_live_idx on public.ledger_entries (group_id) where deleted_at is null;

-- 이미 처리한 revision. 응답을 잃고 다시 보낸 변경을 충돌로 착각하지 않게 한다.
create table private.ledger_revisions (
  id uuid primary key,
  entry_id uuid not null references public.ledger_entries (id),
  user_id uuid not null,
  applied_at timestamptz not null default now()
);

-- 살아 있는 그룹에서 나간 사람과 그때의 이름. 남은 사람이 누구와 정산할지 알아야
-- 한다. 나간 뒤에 바꾼 이름은 옛 그룹에 전하지 않는다.
create table public.former_members (
  -- group_members.id 와 같다.
  id uuid primary key references public.group_members (id),
  group_id uuid not null references public.groups (id),
  user_id uuid not null references public.profiles (id),
  name text not null,
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index former_members_group_id_idx on public.former_members (group_id);
create index former_members_user_id_idx on public.former_members (user_id);

alter table public.ledger_entries enable row level security;
alter table public.former_members enable row level security;
alter table private.ledger_revisions enable row level security;
revoke all on public.ledger_entries, public.former_members, private.ledger_revisions
  from anon, authenticated;

-- 나가기, 내보내기, 계정 삭제, 다시 참여가 모두 deleted_at 을 바꾸므로 여기 한 곳에서 처리한다.
create function private.track_former_member() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.deleted_at is null then
    update public.former_members f set deleted_at = now(), updated_at = now()
    where f.id = new.id;
    return null;
  end if;
  -- 그룹이 닫히면 볼 사람이 없으므로 이름을 남기지 않는다.
  insert into public.former_members as f (id, group_id, user_id, name)
  select new.id, new.group_id, new.user_id, p.display_name
  from public.profiles p, public.groups g
  where p.id = new.user_id and g.id = new.group_id and g.deleted_at is null
  on conflict (id) do update
  set name = excluded.name, updated_at = now(), deleted_at = null;
  return null;
end
$$;

create trigger track_former_member after update of deleted_at on public.group_members
  for each row when ((old.deleted_at is null) <> (new.deleted_at is null))
  execute function private.track_former_member();

-- 이 표가 생기기 전에 나간 사람. 그때의 이름은 남아 있지 않아 지금 이름을 쓴다.
insert into public.former_members (id, group_id, user_id, name)
select m.id, m.group_id, m.user_id, p.display_name
from public.group_members m
join public.groups g on g.id = m.group_id and g.deleted_at is null
join public.profiles p on p.id = m.user_id
where m.deleted_at is not null;

-- 닫힌 그룹은 되살릴 방법이 없으므로 사람이 쓴 글을 모두 지운다. 금액은 남는다.
create function private.erase_group_content(target uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.groups g set name = '삭제된 그룹', updated_at = now() where g.id = target;
  update public.shopping_items i
  set name = '삭제된 항목', quantity = null, updated_at = now(),
    deleted_at = coalesce(i.deleted_at, now())
  where i.group_id = target;
  update public.ledger_entries e
  set title = case when e.kind = 'expense' then '삭제된 항목' end, updated_at = now(),
    deleted_at = coalesce(e.deleted_at, now())
  where e.group_id = target;
  update public.former_members f
  set name = '탈퇴한 구성원', updated_at = now(), deleted_at = coalesce(f.deleted_at, now())
  where f.group_id = target;
end
$$;

-- 그룹 삭제, 혼자 나가기, 혼자인 소유자의 계정 삭제가 모두 여기를 지난다.
create or replace function private.close_group(target uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.groups set deleted_at = now(), updated_at = now() where id = target;
  update public.group_members set deleted_at = now(), updated_at = now()
  where group_id = target and deleted_at is null;
  perform private.revoke_invites(target);
  perform private.erase_group_content(target);
end
$$;

-- 이 규칙이 생기기 전에 닫힌 그룹.
do $$
begin
  perform private.erase_group_content(g.id) from public.groups g where g.deleted_at is not null;
end
$$;

-- 내용 지우기는 close_group 으로 옮겼다. 나간 그룹에 남은 이름도 지운다.
create or replace function public.delete_account() returns void
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
  target uuid;
  heir uuid;
begin
  for target in
    select g.id from public.groups g
    where g.id in (
      select m.group_id from public.group_members m
      where m.user_id = uid and m.deleted_at is null
    )
    order by g.id for update
  loop
    -- 잠그기를 기다리는 사이에 역할이 바뀌었을 수 있어 여기서 다시 읽는다.
    if exists (
      select 1 from public.group_members m
      where m.group_id = target and m.user_id = uid
        and m.role = 'owner' and m.deleted_at is null
    ) then
      select m.user_id into heir from public.group_members m
      where m.group_id = target and m.user_id <> uid and m.deleted_at is null
      order by m.joined_at, m.id limit 1;
      if heir is null then
        perform private.close_group(target);
      else
        perform private.change_owner(target, uid, heir);
      end if;
    end if;
  end loop;

  update public.group_members m set deleted_at = now(), updated_at = now()
  where m.user_id = uid and m.deleted_at is null;
  update public.profiles p
  set display_name = '탈퇴한 구성원', updated_at = now(), deleted_at = now()
  where p.id = uid;
  -- 위에서 트리거가 적은 이름까지 지우도록 구성원 행을 고친 뒤에 한다.
  update public.former_members f set name = '탈퇴한 구성원', updated_at = now()
  where f.user_id = uid;
  delete from private.invite_attempts a where a.user_id = uid;
  delete from auth.users where id = uid;
end
$$;

revoke execute on all functions in schema private from public, anon;
revoke execute on function
  private.is_valid_shares(jsonb, bigint),
  private.is_valid_transfer(jsonb, uuid),
  private.track_former_member(),
  private.erase_group_content(uuid)
from authenticated;
