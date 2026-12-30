-- 가계부 변경 RPC. 설계: docs/stages/stage-4.md 결정 5·6
--
-- 내용·카테고리·날짜는 필드마다 나중에 닿은 값, 돈 묶음(금액·낸 사람·몫)은 먼저 닿은
-- 값이 남는다. 돈 묶음을 필드별로 합치면 몫의 합이 금액과 달라지기 때문이다.

-- 보이는 글자가 없으면 NULL. clean_name 과 앱의 visible_text.dart 가 같은 규칙이다.
create function private.visible_text(value text) returns text
language plpgsql immutable set search_path = '' as $$
declare
  -- 지우는 문자: 소프트 하이픈, 방향 제어, 폭 없는 공백, 한글 채움 문자, 빈 점자 등
  hidden constant text := U&'[\00AD\061C\115F\1160\17B4\17B5\180E\200B\200E\200F'
    || U&'\202A-\202E\2060-\206F\2800\3164\FEFF\FFA0]';
  -- 이모지와 일부 문자 체계에 필요해 남기지만, 이것만으로는 보이지 않는다.
  joiners constant text := U&'[ \034F\180B-\180D\200C\200D\FE00-\FE0F\FFF9-\FFFB'
    || U&'\+01D173-\+01D17A\+0E0001-\+0E01EF]';
  cleaned text := btrim(regexp_replace(
    regexp_replace(value, hidden, '', 'g'), '[[:cntrl:][:space:]]+', ' ', 'g'));
begin
  if regexp_replace(cleaned, joiners, '', 'g') = '' then
    return null;
  end if;
  return cleaned;
end
$$;

create or replace function private.clean_name(value text) returns text
language plpgsql immutable set search_path = '' as $$
declare
  cleaned text := private.visible_text(value);
begin
  if cleaned is null or char_length(cleaned) > 200 then
    perform private.fail('invalid_name');
  end if;
  return cleaned;
end
$$;

-- 원 단위 정수가 아니면 NULL. 문자열 "10" 도 받지 않는다. 범위는 테이블이 검사한다.
create function private.clean_amount(value jsonb) returns bigint
language plpgsql immutable set search_path = '' as $$
begin
  if jsonb_typeof(value) = 'number' and value::numeric = trunc(value::numeric) then
    return value::numeric::bigint;
  end if;
  return null;
end
$$;

-- jsonb 는 7000.0 의 끝자리 0 을 남긴다. 기기마다 다르게 읽지 않도록 정수로 다시
-- 만든다. 앱은 컬럼이 텍스트라 JSON 을 문자열로 보낸다.
create function private.clean_shares(value text, amount bigint) returns jsonb
language plpgsql immutable set search_path = '' as $$
declare
  shares jsonb := value::jsonb;
begin
  if not private.is_valid_shares(shares, amount) then
    return null;
  end if;
  return (select jsonb_object_agg(s.key, s.value::numeric::bigint) from jsonb_each(shares) s);
end
$$;

-- 'today' 나 'infinity' 같은 값을 막는다.
create function private.clean_date(value text) returns date
language plpgsql immutable set search_path = '' as $$
begin
  if value ~ '^\d{4}-\d{2}-\d{2}$' then
    return make_date(left(value, 4)::int, substr(value, 6, 2)::int, right(value, 2)::int);
  end if;
  return null;
end
$$;

-- 낸 사람과 나눌 사람이 모두 이 그룹의 구성원이거나 구성원이었는지. 나간 사람을 막으면
-- 그 사람이 나가기 전에 오프라인에서 적은 멀쩡한 지출을 잃는다.
create function private.knows_everyone(target uuid, payer uuid, shares jsonb) returns boolean
language sql stable security definer set search_path = '' as $$
  select not exists (
    select payer as person union select k::uuid from jsonb_object_keys(shares) k
    except
    select m.user_id from public.group_members m where m.group_id = target
  )
$$;

create function private.has_ledger_room(target uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select count(*) < 10000 from public.ledger_entries e
  where e.group_id = target and e.deleted_at is null
$$;

-- 결과는 applied, ignored 또는 거부 이유(not_allowed, invalid, limit_reached, conflict,
-- deleted)다. 빠졌거나 틀린 값은 테이블의 제약이 막고, 부르는 쪽이 invalid 로 바꾼다.
create function private.add_ledger_entry(uid uuid, entry_id uuid, data jsonb) returns text
language plpgsql security definer set search_path = '' as $$
declare
  target uuid := (data ->> 'group_id')::uuid;
  payer uuid := (data ->> 'paid_by')::uuid;
  won bigint := private.clean_amount(data -> 'amount');
  split jsonb := private.clean_shares(data ->> 'shares', won);
  existing uuid;
begin
  if not private.is_member(target, uid) then
    return 'not_allowed';
  end if;
  select e.group_id into existing from public.ledger_entries e where e.id = entry_id;
  if found then
    -- 응답을 받지 못해 다시 보낸 추가다. 지운 지출이어도 되살리지 않는다.
    return case when existing = target then 'ignored' else 'not_allowed' end;
  end if;
  if not private.has_ledger_room(target) then
    return 'limit_reached';
  end if;
  if split is null or not private.knows_everyone(target, payer, split) then
    return 'invalid';
  end if;
  insert into public.ledger_entries
    (id, group_id, kind, amount, title, category, spent_on, paid_by, shares, revision,
     created_by, updated_at)
  values (
    entry_id, target, data ->> 'kind', won, private.visible_text(data ->> 'title'),
    data ->> 'category', private.clean_date(data ->> 'spent_on'), payer, split,
    (data ->> 'revision')::uuid, uid, clock_timestamp()
  );
  insert into private.ledger_revisions (id, entry_id, user_id)
  values ((data ->> 'revision')::uuid, entry_id, uid);
  return 'applied';
end
$$;

create function private.edit_ledger_entry(
  uid uuid, entry_id uuid, data jsonb, previous jsonb
) returns text
language plpgsql security definer set search_path = '' as $$
declare
  old public.ledger_entries;
  new public.ledger_entries;
  handled private.ledger_revisions;
  has_money boolean := data ?| array['amount', 'paid_by', 'shares', 'revision'];
  is_restore boolean := data ? 'deleted_at' and data ->> 'deleted_at' is null;
begin
  select * into old from public.ledger_entries e where e.id = entry_id for update;
  if not found or not private.is_member(old.group_id, uid)
    or (data ? 'group_id' and (data ->> 'group_id')::uuid is distinct from old.group_id) then
    return 'not_allowed';
  end if;
  if (data ? 'kind' and data ->> 'kind' is distinct from old.kind)
    -- 송금 기록은 지우고 다시 적는다.
    or (old.kind = 'transfer' and (has_money or data ?| array['title', 'category', 'spent_on'])) then
    return 'invalid';
  end if;

  if has_money then
    new.revision := (data ->> 'revision')::uuid;
    if new.revision is null then
      return 'invalid';
    end if;
    select * into handled from private.ledger_revisions r where r.id = new.revision;
    if found then
      return case when handled.entry_id = old.id and handled.user_id = uid
        then 'ignored' else 'invalid' end;
    end if;
  end if;

  if old.deleted_at is not null and not is_restore then
    -- 삭제가 이긴다. 고친 금액이 말없이 사라지지 않게 돈은 알려 준다.
    return case when has_money then 'deleted' else 'ignored' end;
  end if;
  if has_money and (previous ->> 'revision')::uuid is distinct from old.revision then
    return 'conflict';
  end if;

  new := old;
  if is_restore then
    if old.deleted_at is not null and not private.has_ledger_room(old.group_id) then
      return 'limit_reached';
    end if;
    new.deleted_at := null;
  elsif data ? 'deleted_at' then
    new.deleted_at := clock_timestamp();
  end if;
  if data ? 'title' then
    new.title := private.visible_text(data ->> 'title');
  end if;
  if data ? 'category' then
    new.category := data ->> 'category';
  end if;
  if data ? 'spent_on' then
    new.spent_on := private.clean_date(data ->> 'spent_on');
  end if;
  if has_money then
    new.revision := (data ->> 'revision')::uuid;
    if data ? 'amount' then
      new.amount := private.clean_amount(data -> 'amount');
    end if;
    if data ? 'paid_by' then
      new.paid_by := (data ->> 'paid_by')::uuid;
    end if;
    new.shares := private.clean_shares(
      case when data ? 'shares' then data ->> 'shares' else old.shares::text end, new.amount);
    if new.shares is null
      or not private.knows_everyone(old.group_id, new.paid_by, new.shares) then
      return 'invalid';
    end if;
  end if;

  if new is distinct from old then
    update public.ledger_entries e
    set amount = new.amount, title = new.title, category = new.category,
      spent_on = new.spent_on, paid_by = new.paid_by, shares = new.shares,
      revision = new.revision, deleted_at = new.deleted_at, updated_at = clock_timestamp()
    where e.id = entry_id;
  end if;
  if has_money then
    insert into private.ledger_revisions (id, entry_id, user_id) values (new.revision, old.id, uid);
  end if;
  return 'applied';
end
$$;

-- 요청·응답 형식, 잠금, 항목별 예외 처리는 apply_shopping_changes 와 같다.
create function public.apply_ledger_changes(user_id uuid, changes jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := private.require_user();
  change jsonb;
  outcome text;
  results jsonb := '[]';
begin
  if apply_ledger_changes.user_id is distinct from uid then
    perform private.fail('wrong_user');
  end if;
  if changes is null or jsonb_typeof(changes) <> 'array' or jsonb_array_length(changes) > 100 then
    perform private.fail('invalid_request');
  end if;

  -- 같은 그룹의 쓰기는 한 번에 하나씩, 그룹은 항상 id 순으로 잠근다.
  perform 1 from public.groups g
  where g.id in (
    select case when pg_input_is_valid(c -> 'data' ->> 'group_id', 'uuid')
      then (c -> 'data' ->> 'group_id')::uuid end
    from jsonb_array_elements(changes) c
    union
    select e.group_id from public.ledger_entries e
    where e.id in (
      select case when pg_input_is_valid(c ->> 'id', 'uuid') then (c ->> 'id')::uuid end
      from jsonb_array_elements(changes) c
    )
  )
  order by g.id for no key update;

  for change in select * from jsonb_array_elements(changes) loop
    begin
      outcome := case change ->> 'op'
        when 'put' then private.add_ledger_entry(
          uid, (change ->> 'id')::uuid, change -> 'data')
        when 'patch' then private.edit_ledger_entry(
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

revoke execute on all functions in schema private from public, anon;
revoke execute on function
  private.visible_text(text),
  private.clean_amount(jsonb),
  private.clean_shares(text, bigint),
  private.clean_date(text),
  private.knows_everyone(uuid, uuid, jsonb),
  private.has_ledger_room(uuid),
  private.add_ledger_entry(uuid, uuid, jsonb),
  private.edit_ledger_entry(uuid, uuid, jsonb, jsonb)
from authenticated;
revoke execute on function public.apply_ledger_changes(uuid, jsonb) from public, anon;
grant execute on function public.apply_ledger_changes(uuid, jsonb) to authenticated;
