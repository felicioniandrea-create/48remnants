-- get_campaign dice anche di quali luoghi è stato trovato il bottino principale.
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
    -- Luoghi di cui è stato trovato il bottino principale (fisso, nell'ultima area o senza area).
    'looted', (
      select coalesce(json_agg(distinct cl.slot_id), '[]'::json)
      from public.campaign_loot cl
      join public.campaign_points cp on cp.campaign_id = cl.campaign_id and cp.slot_id = cl.slot_id
      join public.loot lo on lo.id = cl.loot_id and lo.landmark_id = cp.landmark_id
      where cl.campaign_id = c.id and (lo.area_id is null or lo.area_id = (
        select a.id from public.landmark_areas a where a.landmark_id = cp.landmark_id order by a.position desc limit 1))),
    'participants', coalesce((
      select json_agg(json_build_object('id', p.id, 'name', p.name, 'guest', p.user_id is null,
                                        'creator', coalesce(p.user_id = c.owner_id, false),
                                        'online', coalesce(p.seen_at > now() - interval '25 seconds', false))
                      order by p.created_at, p.id)
      from public.participants p where p.campaign_id = c.id), '[]'::json))
  from public.campaigns c where c.code = upper(trim(p_code));
$$;
