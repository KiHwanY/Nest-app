-- 초대와 계정 삭제 RPC. 설계: docs/stages/stage-2.md 결정 5, 서버 스키마

-- 8자, 32종(I·L·O·U 제외). 256 은 32 로 나누어떨어지므로 치우침이 없다.
create function private.new_invite_code() returns text
language sql volatile set search_path = '' as $$
  select string_agg(
    substr('0123456789ABCDEFGHJKMNPQRSTVWXYZ', get_byte(bytes, i) % 32 + 1, 1), '' order by i)
  from (select extensions.gen_random_bytes(8) as bytes) random, generate_series(0, 7) as i
$$;

create function public.get_or_create_invite(group_id uuid, renew boolean default false)
returns table (code text, expires_at timestamptz, remaining_uses int)
language plpgsql security definer set search_path = '' as $$
#variable_conflict use_column
declare
  target uuid := get_or_create_invite.group_id;
begin
  perform private.lock_group_as_owner(target, private.require_user());
  if renew or not exists (
    select 1 from public.group_invites i
    where i.group_id = target and i.revoked_at is null
      and i.expires_at > now() and i.used_count < i.max_uses
  ) then
    perform private.revoke_invites(target);
    insert into public.group_invites (group_id, code, expires_at, max_uses)
    values (target, private.new_invite_code(), now() + interval '7 days', 10);
  end if;
  return query
    select i.code, i.expires_at, i.max_uses - i.used_count
    from public.group_invites i
    where i.group_id = target and i.revoked_at is null;
end
$$;

create function public.revoke_invite(group_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  perform private.lock_group_as_owner(group_id, private.require_user());
  perform private.revoke_invites(group_id);
end
$$;

-- 결과를 예외 대신 상태 값으로 돌려준다. 예외를 던지면 트랜잭션이 되돌아가
-- 실패 횟수 기록도 사라져 추측 제한이 동작하지 않는다.
create function public.accept_invite(member_id uuid, code text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_profile();
  target uuid;
  invite public.group_invites;
begin
  delete from private.invite_attempts a
  where a.user_id = uid and a.attempted_at <= now() - interval '1 hour';
  if (select count(*) from private.invite_attempts a where a.user_id = uid) >= 10 then
    return jsonb_build_object('status', 'rate_limited');
  end if;

  select i.group_id into target from public.group_invites i where i.code = accept_invite.code;
  -- 초대를 읽은 뒤 그룹을 잠그고, 잠근 상태에서 초대를 다시 확인한다.
  perform 1 from public.groups g where g.id = target and g.deleted_at is null for update;
  if found then
    if exists (
      select 1 from public.group_members m
      where m.group_id = target and m.user_id = uid and m.deleted_at is null
    ) then
      return jsonb_build_object('status', 'already_member', 'group_id', target);
    end if;
    select * into invite from public.group_invites i
    where i.code = accept_invite.code and i.revoked_at is null
      and i.expires_at > now() and i.used_count < i.max_uses
    for update;
  end if;

  if invite.id is null then
    insert into private.invite_attempts (user_id) values (uid);
    return jsonb_build_object('status', 'invalid');
  end if;
  if (select count(*) from public.group_members m
      where m.group_id = target and m.deleted_at is null) >= 20 then
    return jsonb_build_object('status', 'group_full');
  end if;
  if (select count(*) from public.group_members m
      where m.user_id = uid and m.deleted_at is null) >= 10 then
    return jsonb_build_object('status', 'limit_reached');
  end if;

  insert into public.group_members as m (id, group_id, user_id, role)
  values (accept_invite.member_id, target, uid, 'member')
  on conflict on constraint group_members_group_id_user_id_key do update
  set role = 'member', joined_at = now(), updated_at = now(), deleted_at = null;
  update public.group_invites i set used_count = i.used_count + 1 where i.id = invite.id;
  return jsonb_build_object('status', 'joined', 'group_id', target);
end
$$;

create function public.delete_account() returns void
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

-- 앱이 부를 수 있는 함수의 전체 목록. tests/database 의 허용 목록과 같아야 한다.
revoke execute on all functions in schema public from public, anon, authenticated;
revoke execute on all functions in schema private from public, anon, authenticated;
grant execute on function
  private.my_group_ids(),
  private.my_peer_ids(),
  public.save_profile(text),
  public.create_group(uuid, uuid, text),
  public.rename_group(uuid, text),
  public.delete_group(uuid),
  public.leave_group(uuid),
  public.remove_member(uuid, uuid),
  public.transfer_ownership(uuid, uuid),
  public.get_or_create_invite(uuid, boolean),
  public.revoke_invite(uuid),
  public.accept_invite(uuid, text),
  public.delete_account()
to authenticated;
