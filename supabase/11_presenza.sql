-- Presenza in tempo reale: chi ha la campagna aperta sullo schermo.
-- Il dispositivo segnala "sono qui" ogni 10 secondi; dopo 25 secondi di silenzio risulta assente.
alter table public.participants add column seen_at timestamptz;
alter table public.campaigns add column table_seen_at timestamptz;

create function public.ping_campaign(p_code text, p_token uuid default null) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid;
  v_user uuid;
begin
  select id into v_id from public.campaigns where code = upper(trim(p_code));
  if v_id is null then return; end if;
  if p_token is not null then
    update public.campaigns set table_seen_at = now() where id = v_id and table_token = p_token;
    return;
  end if;
  v_user := public.current_owner();
  if v_user is null then return; end if;
  -- Si è presenti in una sola campagna alla volta.
  update public.participants set seen_at = case when campaign_id = v_id then now() end
  where user_id = v_user and (campaign_id = v_id or seen_at is not null);
end $$;

create function public.leave_presence(p_code text, p_token uuid default null) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid;
begin
  select id into v_id from public.campaigns where code = upper(trim(p_code));
  if p_token is not null then
    update public.campaigns set table_seen_at = null where id = v_id and table_token = p_token;
  else
    update public.participants set seen_at = null where campaign_id = v_id and user_id = public.current_owner();
  end if;
end $$;

create or replace function public.get_campaign(p_code text) returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'code', c.code, 'name', c.name, 'narrator_id', c.narrator_id,
    'table', c.table_token is not null,
    'table_online', coalesce(c.table_seen_at > now() - interval '25 seconds', false),
    'mine', coalesce(c.owner_id = public.current_owner(), false),
    'me', (select p.id from public.participants p where p.campaign_id = c.id and p.user_id = public.current_owner()),
    'participants', coalesce((
      select json_agg(json_build_object('id', p.id, 'name', p.name, 'guest', p.user_id is null,
                                        'creator', coalesce(p.user_id = c.owner_id, false),
                                        'online', coalesce(p.seen_at > now() - interval '25 seconds', false))
                      order by p.created_at, p.id)
      from public.participants p where p.campaign_id = c.id), '[]'::json))
  from public.campaigns c where c.code = upper(trim(p_code));
$$;

revoke execute on function public.ping_campaign(text, uuid), public.leave_presence(text, uuid) from public;
grant execute on function public.ping_campaign(text, uuid), public.leave_presence(text, uuid) to anon, authenticated;
