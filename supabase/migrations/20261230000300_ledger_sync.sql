-- 가계부를 PowerSync 로 내보낸다. 받는 범위는 powersync/sync-config.yaml 만이 정한다.
-- private.ledger_revisions 는 넣지 않는다.
grant select on public.ledger_entries, public.former_members to powersync_role;
alter publication powersync add table public.ledger_entries, public.former_members;
