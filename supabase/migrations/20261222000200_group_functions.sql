-- 프로필·그룹·구성원 변경 RPC. 설계: docs/stages/stage-2.md 결정 4
--
-- 잠금 순서는 항상 사용자 → 그룹(id 순) → 초대다. 바꾸면 교착이 생길 수 있다.
-- 없는 그룹과 권한 없는 그룹은 똑같이 not_allowed 로 응답해 존재를 알리지 않는다.

create function private.fail(reason text) returns void
language plpgsql set search_path = '' as $$
begin
  raise exception using errcode = 'P0001', message = reason;
end
$$;

-- 계정을 지운 뒤에도 발급된 JWT 는 만료까지 유효하므로 사용자가 남아 있는지 확인한다.
-- 같은 사용자의 요청은 한 번에 하나씩 처리한다(개수 제한을 동시 요청으로 넘지 못하게).
create function private.require_user() returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
begin
  if uid is null then
    perform private.fail('not_authenticated');
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(uid::text, 0));
  if not exists (select 1 from auth.users where id = uid) then
    perform private.fail('not_authenticated');
  end if;
  return uid;
end
$$;

create function private.require_profile() returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
begin
  if not exists (select 1 from public.profiles where id = uid and deleted_at is null) then
    perform private.fail('profile_required');
  end if;
  return uid;
end
$$;

-- 보이지 않는 이름, 여러 줄 이름, 글자 방향을 뒤집는 이름을 막는다.
-- 앱의 lib/core/text/visible_text.dart 와 같은 규칙이다.
create function private.clean_name(value text) returns text
language plpgsql immutable set search_path = '' as $$
declare
  -- 지우는 문자: 소프트 하이픈, 방향 제어, 폭 없는 공백, 한글 채움 문자, 빈 점자 등
  hidden constant text := U&'[\00AD\061C\115F\1160\17B4\17B5\180E\200B\200E\200F'
    || U&'\202A-\202E\2060-\206F\2800\3164\FEFF\FFA0]';
  -- 이모지와 일부 문자 체계에 필요해 남기지만, 이것만으로는 이름이 될 수 없다.
  joiners constant text := U&'[ \034F\180B-\180D\200C\200D\FE00-\FE0F\FFF9-\FFFB'
    || U&'\+01D173-\+01D17A\+0E0001-\+0E01EF]';
  cleaned text := btrim(regexp_replace(
    regexp_replace(value, hidden, '', 'g'), '[[:cntrl:][:space:]]+', ' ', 'g'));
begin
  if cleaned is null or char_length(cleaned) not between 1 and 200
    or regexp_replace(cleaned, joiners, '', 'g') = '' then
    perform private.fail('invalid_name');
  end if;
  return cleaned;
end
$$;

-- 그룹을 잠그고 호출자의 역할을 돌려준다. 구성원이 아니면 실패한다.
create function private.lock_group(target uuid, uid uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare
  my_role text;
begin
  perform 1 from public.groups where id = target and deleted_at is null for update;
  select role into my_role from public.group_members
  where group_id = target and user_id = uid and deleted_at is null;
  if my_role is null then
    perform private.fail('not_allowed');
  end if;
  return my_role;
end
$$;

create function private.lock_group_as_owner(target uuid, uid uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if private.lock_group(target, uid) <> 'owner' then
    perform private.fail('not_allowed');
  end if;
end
$$;

create function private.revoke_invites(target uuid) returns void
language sql security definer set search_path = '' as $$
  update public.group_invites set revoked_at = now()
  where group_id = target and revoked_at is null
$$;

create function private.close_group(target uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.groups set deleted_at = now(), updated_at = now() where id = target;
  update public.group_members set deleted_at = now(), updated_at = now()
  where group_id = target and deleted_at is null;
  perform private.revoke_invites(target);
end
$$;

create function private.change_owner(target uuid, old_owner uuid, new_owner uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  -- 소유자는 그룹당 1명만 허용되므로 먼저 내린 뒤 올린다.
  update public.group_members set role = 'member', updated_at = now()
  where group_id = target and user_id = old_owner;
  update public.group_members set role = 'owner', updated_at = now()
  where group_id = target and user_id = new_owner;
end
$$;

create function public.save_profile(name text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
  cleaned text := private.clean_name(name);
begin
  insert into public.profiles as p (id, display_name) values (uid, cleaned)
  on conflict (id) do update set display_name = excluded.display_name, updated_at = now()
  where p.deleted_at is null and p.display_name <> excluded.display_name;
end
$$;

create function public.create_group(group_id uuid, member_id uuid, name text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_profile();
  cleaned text := private.clean_name(name);
begin
  -- 응답을 받지 못해 같은 요청을 다시 보낸 경우다.
  if exists (
    select 1 from public.group_members m
    where m.id = create_group.member_id and m.group_id = create_group.group_id
      and m.user_id = uid and m.role = 'owner' and m.deleted_at is null
  ) then
    return;
  end if;
  if (select count(*) from public.group_members m
      where m.user_id = uid and m.deleted_at is null) >= 10 then
    perform private.fail('limit_reached');
  end if;
  insert into public.groups (id, name) values (create_group.group_id, cleaned);
  insert into public.group_members (id, group_id, user_id, role)
  values (create_group.member_id, create_group.group_id, uid, 'owner');
exception
  when unique_violation or not_null_violation then
    perform private.fail('not_allowed');
end
$$;

create function public.rename_group(group_id uuid, name text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
  cleaned text;
begin
  perform private.lock_group_as_owner(group_id, uid);
  cleaned := private.clean_name(rename_group.name);
  update public.groups g set name = cleaned, updated_at = now()
  where g.id = rename_group.group_id and g.name <> cleaned;
end
$$;

create function public.delete_group(group_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.lock_group_as_owner(group_id, private.require_user());
  perform private.close_group(group_id);
end
$$;

create function public.leave_group(group_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
begin
  if private.lock_group(group_id, uid) = 'owner' then
    if exists (
      select 1 from public.group_members m
      where m.group_id = leave_group.group_id and m.user_id <> uid and m.deleted_at is null
    ) then
      perform private.fail('owner_must_transfer');
    end if;
    perform private.close_group(group_id);
    return;
  end if;
  update public.group_members m set deleted_at = now(), updated_at = now()
  where m.group_id = leave_group.group_id and m.user_id = uid;
end
$$;

create function public.remove_member(group_id uuid, user_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
begin
  perform private.lock_group_as_owner(group_id, uid);
  if remove_member.user_id is null or remove_member.user_id = uid then
    perform private.fail('not_allowed');
  end if;
  -- 이미 나간 사람이면 바뀌는 행이 없다. 재시도해도 결과가 같다.
  update public.group_members m set deleted_at = now(), updated_at = now()
  where m.group_id = remove_member.group_id and m.user_id = remove_member.user_id
    and m.deleted_at is null;
  -- 내보낸 사람이 알고 있는 코드로 다시 들어오지 못하게 한다.
  perform private.revoke_invites(group_id);
end
$$;

create function public.transfer_ownership(group_id uuid, user_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
begin
  perform private.lock_group_as_owner(group_id, uid);
  if transfer_ownership.user_id = uid or not exists (
    select 1 from public.group_members m
    where m.group_id = transfer_ownership.group_id
      and m.user_id = transfer_ownership.user_id and m.deleted_at is null
  ) then
    perform private.fail('not_allowed');
  end if;
  perform private.change_owner(group_id, uid, transfer_ownership.user_id);
end
$$;
