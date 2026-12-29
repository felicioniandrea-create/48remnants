-- La mappa si scopre esplorando: si salvano i punti in cui il gruppo è stato (crocevia compresi);
-- da questi l'app ricava ciò che è stato scoperto.
alter table public.campaigns add column trail text[] not null default '{}';
update public.campaigns c set trail = array(
  select cp.slot_id from public.campaign_points cp
  where cp.campaign_id = c.id and cp.status in ('raggiunto', 'esplorato') and cp.slot_id <> c.group_point
) || c.group_point;

create or replace function public.get_campaign(p_code text) returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'code', c.code, 'name', c.name, 'narrator_id', c.narrator_id,
    'table', c.table_token is not null,
    'table_online', coalesce(c.table_seen_at > now() - interval '25 seconds', false),
    'mine', coalesce(c.owner_id = public.current_owner(), false),
    'me', (select p.id from public.participants p where p.campaign_id = c.id and p.user_id = public.current_owner()),
    'group', c.group_point,
    'trail', c.trail,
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

create or replace function public.move_group(p_code text, p_from text, p_to text) returns json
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
  update public.campaigns set group_point = p_to, trail = case when p_to = any(trail) then trail else trail || p_to end where id = c.id;
  -- Arrivando su un luogo, il landmark resta fissato per la campagna (per ora quello di prova).
  insert into public.campaign_points (campaign_id, slot_id, status, landmark_id)
    select c.id, s.id, 'raggiunto', (select t.id from public.landmarks t where t.test_point = s.id)
    from public.map_slots s where s.id = p_to
  on conflict (campaign_id, slot_id) do update set
    status = case when campaign_points.status = 'esplorato' then 'esplorato' else 'raggiunto' end,
    landmark_id = coalesce(campaign_points.landmark_id, excluded.landmark_id);
  return public.get_campaign(p_code);
end $$;

create or replace function public.create_campaign(p_name text, p_tutorial boolean default false) returns json
language plpgsql security definer set search_path = '' as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  v_user uuid := public.current_owner();
  v_nick text;
  v_code text;
  v_id uuid;
  v_participant uuid;
begin
  select nickname into v_nick from public.profiles where user_id = v_user;
  if v_nick is null then raise exception 'Accedi e scegli un nickname'; end if;
  loop
    select string_agg(substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1), '')
      into v_code from generate_series(1, 6);
    exit when not exists (select 1 from public.campaigns where code = v_code);
  end loop;
  insert into public.campaigns (code, name, owner_id, tutorial, group_point, trail)
    values (v_code, trim(p_name), v_user, p_tutorial, case when p_tutorial then 'R' else 'HUB' end,
      array[case when p_tutorial then 'R' else 'HUB' end])
    returning id into v_id;
  insert into public.participants (campaign_id, name, is_facilitator, user_id) values (v_id, v_nick, true, v_user)
    returning id into v_participant;
  update public.campaigns set narrator_id = v_participant where id = v_id;
  return public.get_campaign(v_code);
end $$;

create or replace function public.reset_campaign(p_code text, p_tutorial boolean default true) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns;
  u uuid := public.current_owner();
begin
  select * into c from public.campaigns where code = upper(trim(p_code)) for update;
  if c.id is null then raise exception 'Campagna non trovata'; end if;
  if u is null or (c.owner_id is distinct from u
    and not exists (select 1 from public.participants p where p.id = c.narrator_id and p.user_id = u)) then
    raise exception 'Solo il Narratore o il Creatore possono azzerare la campagna';
  end if;
  delete from public.campaign_loot where campaign_id = c.id;
  delete from public.campaign_points where campaign_id = c.id; -- con aree aperte e tiri
  update public.campaigns set tutorial = p_tutorial, group_point = case when p_tutorial then 'R' else 'HUB' end,
    trail = array[case when p_tutorial then 'R' else 'HUB' end] where id = c.id;
  return public.get_campaign(p_code);
end $$;
