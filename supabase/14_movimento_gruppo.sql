-- Posizione del gruppo e luoghi già toccati, per campagna. Solo il Narratore muove il gruppo.
alter table public.campaigns add column group_point text not null default 'HUB';

create or replace function public.get_campaign(p_code text) returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'code', c.code, 'name', c.name, 'narrator_id', c.narrator_id,
    'table', c.table_token is not null,
    'table_online', coalesce(c.table_seen_at > now() - interval '25 seconds', false),
    'mine', coalesce(c.owner_id = public.current_owner(), false),
    'me', (select p.id from public.participants p where p.campaign_id = c.id and p.user_id = public.current_owner()),
    'group', c.group_point,
    -- Luoghi su cui il gruppo è transitato, con il nome. Hub e Risveglio lo sono sempre.
    'visited', (
      select coalesce(json_object_agg(s.id, coalesce(l.name, '')), '{}'::json)
      from public.map_slots s
      left join public.campaign_points cp
        on cp.campaign_id = c.id and cp.slot_id = s.id and cp.status in ('raggiunto', 'esplorato')
      left join public.landmarks l
        on l.id = coalesce(cp.landmark_id, (select t.id from public.landmarks t where t.test_point = s.id))
      where cp.slot_id is not null or s.id in ('R', 'HUB')),
    'participants', coalesce((
      select json_agg(json_build_object('id', p.id, 'name', p.name, 'guest', p.user_id is null,
                                        'creator', coalesce(p.user_id = c.owner_id, false),
                                        'online', coalesce(p.seen_at > now() - interval '25 seconds', false))
                      order by p.created_at, p.id)
      from public.participants p where p.campaign_id = c.id), '[]'::json))
  from public.campaigns c where c.code = upper(trim(p_code));
$$;

-- p_from evita di muovere il gruppo da una mappa non aggiornata.
create function public.move_group(p_code text, p_from text, p_to text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns;
begin
  select * into c from public.campaigns where code = upper(trim(p_code)) for update;
  if c.id is null then raise exception 'Campagna non trovata'; end if;
  if not exists (select 1 from public.participants p where p.id = c.narrator_id and p.user_id = public.current_owner()) then
    raise exception 'Solo il Narratore può muovere il gruppo';
  end if;
  if c.group_point <> p_from then raise exception 'Il gruppo si è già spostato'; end if;
  if p_to <> all (array['C1', 'C2', 'C3']) and not exists (select 1 from public.map_slots where id = p_to) then
    raise exception 'Punto sconosciuto';
  end if;
  update public.campaigns set group_point = p_to where id = c.id;
  -- Arrivando su un luogo, il landmark resta fissato per la campagna (per ora quello di prova).
  insert into public.campaign_points (campaign_id, slot_id, status, landmark_id)
    select c.id, s.id, 'raggiunto', (select t.id from public.landmarks t where t.test_point = s.id)
    from public.map_slots s where s.id = p_to
  on conflict (campaign_id, slot_id) do update set
    status = case when campaign_points.status = 'esplorato' then 'esplorato' else 'raggiunto' end,
    landmark_id = coalesce(campaign_points.landmark_id, excluded.landmark_id);
  return public.get_campaign(p_code);
end $$;
revoke execute on function public.move_group(text, text, text) from public, anon;
grant execute on function public.move_group(text, text, text) to authenticated;
