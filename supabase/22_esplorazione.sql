-- Fase di Esplorazione: scheda del landmark per il Narratore, PS, mosse, tiri e bottino.
-- I contenuti si scrivono nel database, mai nei file.
alter table public.campaigns add column explore text references public.map_slots (id);
alter table public.moves add column roll_kind text check (roll_kind in ('incontri', 'ritrovamenti'));

-- La scheda del luogo in esplorazione. Solo al Narratore. Le tabelle restano "blind" (solo i risultati) e il rango non esce.
create function public.get_landmark_sheet(p_code text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
  cp public.campaign_points;
begin
  select * into cp from public.campaign_points where campaign_id = c.id and slot_id = c.explore;
  if cp.landmark_id is null then raise exception 'Nessun luogo in esplorazione'; end if;
  return (select json_build_object(
    'slot', cp.slot_id, 'name', l.name, 'category', k.name, 'depth', l.depth, 'root', r.name,
    'sign', l.distant_sign, 'description', l.description, 'tension', l.tension,
    'ps_total', cp.ps_total, 'ps_left', cp.ps_left,
    'areas', (select coalesce(json_agg(json_build_object('position', a.position, 'body', a.body) order by a.position), '[]'::json)
              from public.landmark_areas a where a.landmark_id = l.id),
    'moves', (select coalesce(json_agg(json_build_object('id', m.id, 'body', m.body, 'cost', m.cost, 'special', m.landmark_id is not null,
                'unlock_at', ceil(cp.ps_total * coalesce(m.unlock_percent, 0) / 100.0)::int) order by m.landmark_id is not null, m.position), '[]'::json)
              from public.moves m where m.landmark_id is null or m.landmark_id = l.id),
    'rolls', (select coalesce(json_agg(json_build_object('kind', e.kind, 'body', e.body) order by cr.rolled_at desc), '[]'::json)
              from public.campaign_rolls cr join public.landmark_table_entries e on e.id = cr.entry_id
              where cr.campaign_id = c.id and cr.slot_id = cp.slot_id),
    'loot', (select coalesce(json_agg(json_build_object('id', lo.id, 'type', lo.type, 'body', lo.body, 'area', a.position,
                'found', exists (select 1 from public.campaign_loot cl where cl.campaign_id = c.id and cl.loot_id = lo.id))
                order by a.position), '[]'::json)
             from public.loot lo left join public.landmark_areas a on a.id = lo.area_id where lo.landmark_id = l.id),
    'extra', (select coalesce(json_agg(json_build_object('type', lo.type, 'body', lo.body) order by cl.found_at desc), '[]'::json)
              from public.campaign_loot cl join public.loot lo on lo.id = cl.loot_id
              where cl.campaign_id = c.id and cl.slot_id = cp.slot_id and lo.landmark_id is null))
    from public.landmarks l
    join public.landmark_categories k on k.id = l.category
    left join public.roots r on r.id = l.root_id
    where l.id = cp.landmark_id);
end $$;

create function public.start_explore(p_code text, p_slot text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
  l public.landmarks;
begin
  if c.travel is not null then raise exception 'Il gruppo è in viaggio'; end if;
  if c.group_point <> p_slot then raise exception 'Il gruppo non è più lì'; end if;
  select t.* into l from public.landmarks t where t.id = coalesce(
    (select x.landmark_id from public.campaign_points x where x.campaign_id = c.id and x.slot_id = p_slot),
    (select t2.id from public.landmarks t2 where t2.test_point = p_slot));
  if l.id is null or l.category = 'hub' then raise exception 'Qui non c''è nulla da esplorare'; end if;
  if (public.get_campaign(p_code)->'looted')::jsonb ? p_slot then raise exception 'Il bottino di questo luogo è già stato trovato'; end if;
  insert into public.campaign_points (campaign_id, slot_id, status, landmark_id, ps_total, ps_left)
    values (c.id, p_slot, 'raggiunto', l.id, coalesce(l.challenge_points, 0), coalesce(l.challenge_points, 0))
  on conflict (campaign_id, slot_id) do update set
    landmark_id = coalesce(campaign_points.landmark_id, excluded.landmark_id),
    ps_total = coalesce(campaign_points.ps_total, excluded.ps_total),
    ps_left = coalesce(campaign_points.ps_left, excluded.ps_left); -- i PS rimasti si conservano
  update public.campaigns set explore = p_slot where id = c.id;
  return public.get_campaign(p_code);
end $$;

create function public.cancel_explore(p_code text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns;
  u uuid := public.current_owner();
begin
  select * into c from public.campaigns where code = upper(trim(p_code)) for update;
  if c.id is null then raise exception 'Campagna non trovata'; end if;
  if u is null or (c.owner_id is distinct from u
    and not exists (select 1 from public.participants p where p.id = c.narrator_id and p.user_id = u)) then
    raise exception 'Solo il Narratore o il Creatore possono interrompere l''esplorazione';
  end if;
  update public.campaigns set explore = null where id = c.id;
  return public.get_campaign(p_code);
end $$;

create function public.roll_landmark_table(p_code text, p_kind text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
begin
  insert into public.campaign_rolls (campaign_id, slot_id, entry_id, rolled_at)
    select c.id, cp.slot_id, e.id, clock_timestamp()
    from public.campaign_points cp join public.landmark_table_entries e on e.landmark_id = cp.landmark_id and e.kind = p_kind
    where cp.campaign_id = c.id and cp.slot_id = c.explore order by random() limit 1;
  return public.get_landmark_sheet(p_code);
end $$;

-- p_ps_left: i PS che il Narratore vede, così un doppio tocco non spende due volte.
create function public.use_move(p_code text, p_move uuid, p_ps_left int) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
  cp public.campaign_points;
  m public.moves;
begin
  select * into cp from public.campaign_points where campaign_id = c.id and slot_id = c.explore;
  select * into m from public.moves where id = p_move and (landmark_id is null or landmark_id = cp.landmark_id);
  if m.id is null then raise exception 'Mossa non disponibile'; end if;
  if cp.ps_left <> p_ps_left then return public.get_landmark_sheet(p_code); end if;
  if cp.ps_total - cp.ps_left < ceil(cp.ps_total * coalesce(m.unlock_percent, 0) / 100.0) then raise exception 'Mossa non ancora sbloccata'; end if;
  if m.cost > cp.ps_left then raise exception 'Punti Sfida insufficienti'; end if;
  update public.campaign_points set ps_left = ps_left - m.cost where campaign_id = c.id and slot_id = c.explore;
  if m.roll_kind is not null then return public.roll_landmark_table(p_code, m.roll_kind); end if;
  return public.get_landmark_sheet(p_code);
end $$;

-- Il bottino principale (ultima area) si prende a PS esauriti e chiude l'esplorazione.
create function public.take_loot(p_code text, p_loot uuid) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
  cp public.campaign_points;
  lo public.loot;
  main boolean;
begin
  select * into cp from public.campaign_points where campaign_id = c.id and slot_id = c.explore;
  select * into lo from public.loot where id = p_loot and landmark_id = cp.landmark_id;
  if lo.id is null then raise exception 'Bottino non disponibile'; end if;
  main := lo.area_id is null or lo.area_id = (select a.id from public.landmark_areas a
    where a.landmark_id = cp.landmark_id order by a.position desc limit 1);
  if main and cp.ps_left > 0 then raise exception 'Restano Punti Sfida da spendere'; end if;
  insert into public.campaign_loot (campaign_id, loot_id, slot_id, area_id)
    select c.id, lo.id, cp.slot_id, lo.area_id
    where not exists (select 1 from public.campaign_loot x where x.campaign_id = c.id and x.loot_id = lo.id);
  if main then
    update public.campaign_points set status = 'esplorato' where campaign_id = c.id and slot_id = cp.slot_id;
    update public.campaigns set explore = null where id = c.id;
  end if;
  return public.get_campaign(p_code);
end $$;

-- Bottino secondario: pescato fra quelli senza luogo che hanno la radice del landmark, senza ripetizioni.
create function public.draw_loot(p_code text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
  v_loot uuid;
begin
  select lo.id into v_loot
    from public.campaign_points cp
    join public.landmarks l on l.id = cp.landmark_id
    join public.loot_roots lr on lr.root_id = l.root_id
    join public.loot lo on lo.id = lr.loot_id and lo.landmark_id is null
    where cp.campaign_id = c.id and cp.slot_id = c.explore
      and not exists (select 1 from public.campaign_loot x where x.campaign_id = c.id and x.loot_id = lo.id)
    order by random() limit 1;
  if v_loot is null then raise exception 'Non ci sono altri bottini da pescare'; end if;
  insert into public.campaign_loot (campaign_id, loot_id, slot_id) values (c.id, v_loot, c.explore);
  return public.get_landmark_sheet(p_code);
end $$;

revoke execute on function public.get_landmark_sheet(text), public.start_explore(text, text), public.cancel_explore(text),
  public.roll_landmark_table(text, text), public.use_move(text, uuid, int), public.take_loot(text, uuid), public.draw_loot(text) from public, anon;
grant execute on function public.get_landmark_sheet(text), public.start_explore(text, text), public.cancel_explore(text),
  public.roll_landmark_table(text, text), public.use_move(text, uuid, int), public.take_loot(text, uuid), public.draw_loot(text) to authenticated;

do $do$
declare
  patch record;
  def text;
begin
  for patch in select * from (values
    ('public.get_campaign(text)', $a$'clock', c.clock,$a$, $b$'clock', c.clock, 'explore', c.explore,$b$),
    ('public.reset_campaign(text,boolean)', $a$travel = null,$a$, $b$travel = null, explore = null,$b$),
    ('public.start_travel(text,text,text,integer,text,boolean)', $a$if c.travel is not null$a$,
     $b$if c.explore is not null then raise exception 'Il gruppo sta esplorando'; end if;
  if c.travel is not null$b$)
  ) as t(fn, old, new)
  loop
    def := pg_get_functiondef(patch.fn::regprocedure);
    if position(patch.old in def) = 0 then raise exception 'testo non trovato in %', patch.fn; end if;
    execute replace(def, patch.old, patch.new);
  end loop;
end $do$;
