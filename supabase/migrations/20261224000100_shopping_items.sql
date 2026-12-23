-- 그룹 장보기 목록. 설계: docs/stages/stage-3.md 결정 4·5
--
-- 읽기는 PowerSync, 쓰기는 apply_shopping_changes 로만 한다. 앱 역할에는 테이블
-- 권한을 주지 않는다. 시각은 모두 서버가 정하고 기기의 시각은 쓰지 않는다.

create table public.shopping_items (
  id uuid primary key,
  group_id uuid not null references public.groups (id),
  name text not null check (char_length(name) between 1 and 1000 and name = btrim(name)),
  quantity text check (char_length(quantity) between 1 and 200),
  checked_at timestamptz,
  assignee_id uuid references public.profiles (id),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index shopping_items_group_id_idx on public.shopping_items (group_id);
create index shopping_items_assignee_idx on public.shopping_items (assignee_id, group_id)
  where assignee_id is not null;

alter table public.shopping_items enable row level security;
revoke all on public.shopping_items from anon, authenticated;

create function private.is_member(target uuid, uid uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.group_members m
    join public.groups g on g.id = m.group_id
    where m.group_id = target and m.user_id = uid
      and m.deleted_at is null and g.deleted_at is null
  )
$$;

create function private.has_room(target uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select count(*) < 1000 from public.shopping_items i
  where i.group_id = target and i.deleted_at is null
$$;

-- 결과는 applied, ignored 또는 거부 이유(not_allowed, invalid, limit_reached)다.
create function private.add_shopping_item(uid uuid, item_id uuid, data jsonb) returns text
language plpgsql security definer set search_path = '' as $$
declare
  target uuid := (data ->> 'group_id')::uuid;
  assignee uuid := (data ->> 'assignee_id')::uuid;
  existing uuid;
begin
  if not private.is_member(target, uid) then
    return 'not_allowed';
  end if;
  select i.group_id into existing from public.shopping_items i where i.id = item_id;
  if found then
    -- 응답을 받지 못해 다시 보낸 추가다. 지운 항목이어도 되살리지 않는다.
    return case when existing = target then 'ignored' else 'not_allowed' end;
  end if;
  if not private.has_room(target) then
    return 'limit_reached';
  end if;
  insert into public.shopping_items
    (id, group_id, name, quantity, checked_at, assignee_id, updated_at)
  values (
    item_id, target, btrim(data ->> 'name'), nullif(btrim(data ->> 'quantity'), ''),
    case when data ->> 'checked_at' is not null then clock_timestamp() end,
    case when private.is_member(target, assignee) then assignee end,
    clock_timestamp()
  );
  return 'applied';
end
$$;

create function private.edit_shopping_item(
  uid uuid, item_id uuid, data jsonb, previous jsonb
) returns text
language plpgsql security definer set search_path = '' as $$
declare
  old public.shopping_items;
  new public.shopping_items;
begin
  select * into old from public.shopping_items i where i.id = item_id for update;
  if not found or not private.is_member(old.group_id, uid)
    or (data ? 'group_id' and (data ->> 'group_id')::uuid is distinct from old.group_id) then
    return 'not_allowed';
  end if;
  new := old;

  if data ? 'deleted_at' and data ->> 'deleted_at' is null then
    if old.deleted_at is not null and not private.has_room(old.group_id) then
      return 'limit_reached';
    end if;
    new.deleted_at := null;
  elsif old.deleted_at is not null then
    return 'ignored';
  elsif data ? 'deleted_at' then
    -- 완료된 줄 알고 지웠지만 그사이 다른 사람이 "다시 필요" 로 바꾼 항목은 남긴다.
    if previous ->> 'checked_at' is not null and old.checked_at is null then
      return 'ignored';
    end if;
    new.deleted_at := clock_timestamp();
  end if;

  if data ? 'name' then
    new.name := btrim(data ->> 'name');
  end if;
  if data ? 'quantity' then
    new.quantity := nullif(btrim(data ->> 'quantity'), '');
  end if;
  if data ? 'checked_at' then
    new.checked_at := case when data ->> 'checked_at' is not null
      then coalesce(old.checked_at, clock_timestamp()) end;
  end if;
  if data ? 'assignee_id' then
    new.assignee_id := (data ->> 'assignee_id')::uuid;
    if not private.is_member(old.group_id, new.assignee_id) then
      new.assignee_id := null;
    end if;
  end if;

  if new is distinct from old then
    update public.shopping_items i
    set name = new.name, quantity = new.quantity, checked_at = new.checked_at,
      assignee_id = new.assignee_id, deleted_at = new.deleted_at, updated_at = clock_timestamp()
    where i.id = item_id;
  end if;
  return 'applied';
end
$$;

-- 기기의 업로드 큐를 받는다. 재시도로 풀리지 않는 항목은 오류 대신 rejected 로
-- 돌려줘 큐가 막히지 않게 하고, 교착 같은 일시적 오류는 요청 전체를 실패시킨다.
create function public.apply_shopping_changes(user_id uuid, changes jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
  change jsonb;
  outcome text;
  results jsonb := '[]';
begin
  -- 로그인이 바뀐 뒤 이전 계정의 큐가 내 이름으로 올라오는 것을 막는다.
  if apply_shopping_changes.user_id is distinct from uid then
    perform private.fail('wrong_user');
  end if;
  if changes is null or jsonb_typeof(changes) <> 'array' or jsonb_array_length(changes) > 100 then
    perform private.fail('invalid_request');
  end if;

  -- 같은 그룹의 쓰기는 한 번에 하나씩, 그룹은 항상 id 순으로 잠근다. 내보내기와도
  -- 순서가 정해지므로 내보낸 뒤의 쓰기는 반드시 거부된다. 문자열로 비교하면 하이픈
  -- 없는 id 가 잠금을 피해 가고 인덱스도 쓰지 못하므로 uuid 로 바꿔 비교한다.
  perform 1 from public.groups g
  where g.id in (
    select case when pg_input_is_valid(c -> 'data' ->> 'group_id', 'uuid')
      then (c -> 'data' ->> 'group_id')::uuid end
    from jsonb_array_elements(changes) c
    union
    select i.group_id from public.shopping_items i
    where i.id in (
      select case when pg_input_is_valid(c ->> 'id', 'uuid') then (c ->> 'id')::uuid end
      from jsonb_array_elements(changes) c
    )
  )
  order by g.id for no key update;

  for change in select * from jsonb_array_elements(changes) loop
    begin
      outcome := case change ->> 'op'
        when 'put' then private.add_shopping_item(
          uid, (change ->> 'id')::uuid, change -> 'data')
        when 'patch' then private.edit_shopping_item(
          uid, (change ->> 'id')::uuid, change -> 'data', change -> 'previous')
        else 'invalid'
      end;
    exception
      when data_exception or integrity_constraint_violation then
        outcome := 'invalid';
    end;
    results := results || case
      when outcome in ('applied', 'ignored') then
        jsonb_build_object('id', change -> 'id', 'status', outcome)
      else
        jsonb_build_object('id', change -> 'id', 'status', 'rejected', 'reason', outcome)
    end;
  end loop;
  return results;
end
$$;

-- 나가기, 내보내기, 그룹 삭제, 계정 삭제가 모두 deleted_at 을 채우므로 여기 한 곳에서 처리한다.
create function private.clear_assignee() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.shopping_items i set assignee_id = null, updated_at = clock_timestamp()
  where i.group_id = new.group_id and i.assignee_id = new.user_id;
  return null;
end
$$;

create trigger clear_assignee after update of deleted_at on public.group_members
  for each row when (old.deleted_at is null and new.deleted_at is not null)
  execute function private.clear_assignee();

-- 혼자인 그룹을 닫을 때 항목 내용도 남기지 않는다. 나머지는 2단계와 같다.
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
        update public.groups g set name = '삭제된 그룹' where g.id = target;
        update public.shopping_items i
        set name = '삭제된 항목', quantity = null, updated_at = now(),
          deleted_at = coalesce(i.deleted_at, now())
        where i.group_id = target;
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
  delete from private.invite_attempts a where a.user_id = uid;
  delete from auth.users where id = uid;
end
$$;

revoke execute on all functions in schema private from public, anon;
revoke execute on function
  private.is_member(uuid, uuid),
  private.has_room(uuid),
  private.add_shopping_item(uuid, uuid, jsonb),
  private.edit_shopping_item(uuid, uuid, jsonb, jsonb),
  private.clear_assignee()
from authenticated;
revoke execute on function public.apply_shopping_changes(uuid, jsonb) from public, anon;
grant execute on function public.apply_shopping_changes(uuid, jsonb) to authenticated;
