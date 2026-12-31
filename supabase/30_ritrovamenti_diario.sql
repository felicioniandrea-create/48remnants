-- Ritrovamenti (rarità, Punti Ritrovamento, un solo nuovo tiro) e Diario. Solo struttura: nessun contenuto.
create table public.find_rarities (id text primary key, cost smallint not null check (cost > 0), weight smallint not null check (weight >= 0));
insert into public.find_rarities values ('comune', 1, 70), ('non comune', 2, 25), ('raro', 3, 5);

alter table public.landmarks add column find_points smallint check (find_points >= 0);
alter table public.landmark_table_entries add column name text not null default '', add column short_desc text not null default '',
  add column rarity text references public.find_rarities (id);
alter table public.campaign_points add column find_total smallint, add column find_left smallint check (find_left >= 0),
  add column pending_find uuid references public.landmark_table_entries (id) on delete set null,
  add column find_rerolled boolean not null default false;
alter table public.campaigns add column explore_since timestamptz;

create table public.campaign_finds (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.campaigns (id) on delete cascade,
  entry_id uuid not null references public.landmark_table_entries (id),
  slot_id text not null,
  taken_at timestamptz not null default clock_timestamp()
);
create table public.campaign_log (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.campaigns (id) on delete cascade,
  at timestamptz not null default clock_timestamp(),
  kind text not null check (kind in ('luogo', 'ritrovamento', 'bottino', 'nodo', 'pista', 'personaggio')),
  title text not null,
  body text,
  ref uuid
);
create index campaign_log_campaign on public.campaign_log (campaign_id, at);
alter table public.find_rarities enable row level security;
alter table public.campaign_finds enable row level security;
alter table public.campaign_log enable row level security;
revoke all on public.find_rarities, public.campaign_finds, public.campaign_log from anon, authenticated;

-- ── Il Diario si scrive da sé ──
create function public.log_place() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.status in ('raggiunto', 'esplorato') and (tg_op = 'INSERT' or old.status = 'visibile') then
    insert into public.campaign_log (campaign_id, kind, title)
      values (new.campaign_id, 'luogo', coalesce(nullif((select l.name from public.landmarks l where l.id = coalesce(new.landmark_id,
        (select t.id from public.landmarks t where t.test_point = new.slot_id))), ''), 'L''Hub'));
  end if;
  return new;
end $$;
create trigger campaign_points_log after insert or update of status on public.campaign_points
  for each row execute function public.log_place();

create function public.log_loot() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.campaign_log (campaign_id, kind, title, body)
    select new.campaign_id, 'bottino', initcap(l.type), public.clean_text(l.body) from public.loot l where l.id = new.loot_id;
  return new;
end $$;
create trigger campaign_loot_diary after insert on public.campaign_loot
  for each row execute function public.log_loot();

-- Un nodo compare col nome al primo frammento suo; se è solo citato, mai il nome.
create function public.log_nodes() returns trigger language plpgsql security definer set search_path = '' as $$
declare v_node uuid;
begin
  select node_id into v_node from public.fragments where id = new.fragment_id;
  insert into public.campaign_log (campaign_id, kind, title, ref)
    select new.campaign_id, 'nodo', n.name, n.id from public.nodes n
    where n.id = v_node and not exists (select 1 from public.campaign_log g where g.campaign_id = new.campaign_id and g.kind = 'nodo' and g.ref = n.id);
  insert into public.campaign_log (campaign_id, kind, title, ref)
    select new.campaign_id, 'pista', '?', fl.node_id from public.fragment_links fl
    where fl.fragment_id = new.fragment_id
      and not exists (select 1 from public.campaign_log g where g.campaign_id = new.campaign_id and g.kind in ('nodo', 'pista') and g.ref = fl.node_id);
  return new;
end $$;
create trigger campaign_fragments_log after insert on public.campaign_fragments
  for each row execute function public.log_nodes();

create function public.log_character() returns trigger language plpgsql security definer set search_path = '' as $$
declare
  r public.campaign_characters;
  v_who text;
  v_name text;
begin
  if tg_op = 'UPDATE' and not (old.status = 'attivo' and new.status = 'archiviato') then return new; end if;
  if tg_op = 'DELETE' then r := old; else r := new; end if;
  select name into v_who from public.participants where id = r.participant_id;
  select name into v_name from public.characters where id = r.character_id;
  if v_who is not null and (tg_op <> 'DELETE' or old.status = 'attivo') then
    insert into public.campaign_log (campaign_id, kind, title)
      select r.campaign_id, 'personaggio', case tg_op
        when 'INSERT' then format('%s ha scelto %s', v_who, v_name)
        when 'DELETE' then format('%s non interpreta più %s', v_who, v_name)
        else format('%s ha lasciato la campagna: %s non è più in gioco', v_who, v_name) end
      where exists (select 1 from public.campaigns where id = r.campaign_id);
  end if;
  return r;
end $$;
create trigger campaign_characters_log after insert or update of status or delete on public.campaign_characters
  for each row execute function public.log_character();

-- ── Pesca ──
-- Solo ciò che il gruppo può permettersi; le percentuali si ridistribuiscono fra le rarità rimaste.
create function public.pick_find(p_campaign uuid, p_slot text, p_exclude uuid default null) returns uuid
language sql volatile security definer set search_path = '' as $$
  with cand as (
    select e.id, e.rarity from public.campaign_points cp
    join public.landmark_table_entries e on e.landmark_id = cp.landmark_id and e.kind = 'ritrovamenti'
    join public.find_rarities r on r.id = e.rarity and r.cost <= cp.find_left and r.weight > 0
    where cp.campaign_id = p_campaign and cp.slot_id = p_slot and e.id is distinct from p_exclude
      -- un ritrovamento con lore, una volta preso, non torna
      and not (exists (select 1 from public.fragments f where f.entry_id = e.id)
               and exists (select 1 from public.campaign_finds cf where cf.campaign_id = p_campaign and cf.entry_id = e.id))
  ), chosen as (
    select r.id from public.find_rarities r where r.id in (select rarity from cand)
    order by -ln(1.0 - random()) / r.weight limit 1
  )
  select id from cand where rarity = (select id from chosen) order by random() limit 1;
$$;

-- Ciò che il Narratore può sapere prima della presa: mai il testo completo.
create function public.find_state(p_campaign uuid, p_slot text) returns json
language sql volatile security definer set search_path = '' as $$
  select json_build_object(
    'left', coalesce(cp.find_left, 0),
    'can_draw', cp.pending_find is null and public.pick_find(p_campaign, p_slot) is not null,
    'can_reroll', cp.pending_find is not null and not cp.find_rerolled and public.pick_find(p_campaign, p_slot, cp.pending_find) is not null,
    'rerolled', cp.find_rerolled,
    'pending', (select json_build_object('id', e.id, 'name', e.name, 'short', e.short_desc, 'rarity', e.rarity, 'cost', r.cost)
                from public.landmark_table_entries e join public.find_rarities r on r.id = e.rarity where e.id = cp.pending_find))
  from public.campaign_points cp where cp.campaign_id = p_campaign and cp.slot_id = p_slot;
$$;

create function public.draw_find(p_code text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
  cp public.campaign_points;
  v_entry uuid;
begin
  select * into cp from public.campaign_points where campaign_id = c.id and slot_id = c.explore;
  if cp.landmark_id is null then raise exception 'Nessun luogo in esplorazione'; end if;
  if cp.pending_find is null then -- un doppio tocco non ripesca
    v_entry := public.pick_find(c.id, c.explore);
    if v_entry is null then raise exception 'Non c''è più nulla da trovare qui'; end if;
    update public.campaign_points set pending_find = v_entry, find_rerolled = false where campaign_id = c.id and slot_id = c.explore;
  end if;
  return public.get_landmark_sheet(p_code);
end $$;

create function public.reroll_find(p_code text, p_entry uuid) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
  cp public.campaign_points;
  v_entry uuid;
begin
  select * into cp from public.campaign_points where campaign_id = c.id and slot_id = c.explore;
  if cp.pending_find is distinct from p_entry then return public.get_landmark_sheet(p_code); end if;
  if cp.find_rerolled then raise exception 'Il nuovo tiro è già stato usato'; end if;
  v_entry := public.pick_find(c.id, c.explore, p_entry);
  if v_entry is null then raise exception 'Non c''è altro da pescare'; end if;
  update public.campaign_points set pending_find = v_entry, find_rerolled = true where campaign_id = c.id and slot_id = c.explore;
  return public.get_landmark_sheet(p_code);
end $$;

-- Provvisorio: lasciare costa 1 Punto Ritrovamento.
create function public.leave_find(p_code text, p_entry uuid) returns json
language plpgsql security definer set search_path = '' as $$
declare c public.campaigns := public.narrator_campaign(p_code);
begin
  update public.campaign_points set pending_find = null, find_rerolled = false, find_left = greatest(find_left - 1, 0)
    where campaign_id = c.id and slot_id = c.explore and pending_find = p_entry;
  return public.get_landmark_sheet(p_code);
end $$;

create function public.take_find(p_code text, p_entry uuid) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
  v_cost smallint;
begin
  select r.cost into v_cost from public.campaign_points cp
    join public.landmark_table_entries e on e.id = cp.pending_find
    join public.find_rarities r on r.id = e.rarity
    where cp.campaign_id = c.id and cp.slot_id = c.explore and cp.pending_find = p_entry;
  if v_cost is null then return public.get_landmark_sheet(p_code); end if;
  update public.campaign_points set pending_find = null, find_rerolled = false, find_left = find_left - v_cost
    where campaign_id = c.id and slot_id = c.explore and find_left >= v_cost;
  if not found then raise exception 'Punti Ritrovamento insufficienti'; end if;
  insert into public.campaign_finds (campaign_id, entry_id, slot_id) values (c.id, p_entry, c.explore);
  insert into public.campaign_log (campaign_id, kind, title, body, ref)
    select c.id, 'ritrovamento', e.name, public.clean_text(e.body), e.id from public.landmark_table_entries e where e.id = p_entry;
  insert into public.campaign_fragments (campaign_id, fragment_id, found_at)
    select c.id, f.id, clock_timestamp() from public.fragments f where f.entry_id = p_entry on conflict do nothing;
  return public.get_landmark_sheet(p_code);
end $$;

create function public.get_diary(p_code text, p_token uuid default null) returns json
language plpgsql stable security definer set search_path = '' as $$
declare c public.campaigns;
begin
  select * into c from public.campaigns where code = upper(trim(p_code));
  if c.id is null or not (coalesce(c.table_token = p_token, false) or coalesce(c.owner_id = public.current_owner(), false)
      or exists (select 1 from public.participants where campaign_id = c.id and user_id = public.current_owner())) then
    raise exception 'Non fai parte di questa campagna';
  end if;
  return (select coalesce(json_agg(json_build_object('id', g.id, 'at', g.at, 'kind', g.kind, 'title', g.title, 'body', g.body)
    order by g.at desc), '[]'::json) from public.campaign_log g where g.campaign_id = c.id);
end $$;

revoke execute on function public.log_place(), public.log_loot(), public.log_nodes(), public.log_character(),
  public.pick_find(uuid, text, uuid), public.find_state(uuid, text) from public, anon, authenticated;
revoke execute on function public.draw_find(text), public.reroll_find(text, uuid), public.leave_find(text, uuid), public.take_find(text, uuid) from public, anon;
grant execute on function public.draw_find(text), public.reroll_find(text, uuid), public.leave_find(text, uuid), public.take_find(text, uuid) to authenticated;
revoke execute on function public.get_diary(text, uuid) from public;
grant execute on function public.get_diary(text, uuid) to anon, authenticated;

-- ── Funzioni esistenti e importazione ──
do $do$
declare
  patch record;
  def text;
begin
  for patch in select * from (values
    -- I ritrovamenti non passano più dai tiri liberi.
    ('public.roll_landmark_table(text,text)', $a$public.narrator_campaign(p_code);
begin$a$, $b$public.narrator_campaign(p_code);
begin
  if p_kind <> 'incontri' then raise exception 'I ritrovamenti si pescano a parte'; end if;$b$),
    ('public.reroll_landmark_table(text,uuid)', $a$where cr.id = p_roll$a$,
     $b$where exists (select 1 from public.landmark_table_entries k where k.id = cr.entry_id and k.kind = 'incontri') and cr.id = p_roll$b$),
    ('public.get_landmark_sheet(text)', $a$cr.slot_id = cp.slot_id),$a$, $b$cr.slot_id = cp.slot_id and e.kind = 'incontri'),$b$),
    ('public.get_landmark_sheet(text)', $a$'loot', (select$a$, $b$'find', public.find_state(c.id, cp.slot_id),
    'taken', (select coalesce(json_agg(json_build_object('name', g.title, 'body', g.body) order by g.at desc), '[]'::json)
              from public.campaign_log g where g.campaign_id = c.id and g.kind = 'ritrovamento' and g.at >= c.explore_since),
    'loot', (select$b$),
    ('public.get_campaign(text)', $a$'explore', c.explore,$a$, $b$'explore', c.explore,
    'finds', case when c.explore is not null then (select coalesce(json_agg(json_build_object('name', g.title, 'body', g.body) order by g.at desc), '[]'::json)
              from public.campaign_log g where g.campaign_id = c.id and g.kind = 'ritrovamento' and g.at >= c.explore_since) end,$b$),
    ('public.start_explore(text,text)', $a$delete from public.campaign_rolls$a$,
     $b$update public.campaign_points set find_total = coalesce(find_total, l.find_points, 0), find_left = coalesce(find_left, l.find_points, 0)
    where campaign_id = c.id and slot_id = p_slot;
  delete from public.campaign_rolls$b$),
    ('public.start_explore(text,text)', $a$set explore = p_slot$a$, $b$set explore = p_slot, explore_since = clock_timestamp()$b$),
    ('public.reset_campaign(text,boolean)', $a$delete from public.campaign_fragments where campaign_id = c.id;$a$,
     $b$delete from public.campaign_finds where campaign_id = c.id;
  delete from public.campaign_fragments where campaign_id = c.id;$b$),
    -- per ultimo: cancella anche ciò che i passaggi del reset hanno scritto
    ('public.reset_campaign(text,boolean)', $a$return public.get_campaign(p_code);$a$,
     $b$delete from public.campaign_log where campaign_id = c.id;
  return public.get_campaign(p_code);$b$),
    ('public.import_content(jsonb,boolean)', $a$All''arrivo,Tensione')$a$, $b$All''arrivo,Tensione,Punti Ritrovamento')$b$),
    ('public.import_content(jsonb,boolean)', $a$'Codice,Landmark,Tabella,Testo,Nodo'$a$, $b$'Codice,Landmark,Tabella,Testo,Nodo,Nome,Descrizione breve,Rarità'$b$),
    ('public.import_content(jsonb,boolean)', $a$  for obj in$a$, $b$  errors := errors || array(
    select format('Landmark %s: mancano i Punti Ritrovamento', x ->> 'Codice') from jsonb_array_elements(lands) x
      where x ->> 'Punti Ritrovamento' !~ '^\d{1,3}$'
    union all select format('Tabelle luoghi %s: rarità mancante o sconosciuta', x ->> 'Codice') from jsonb_array_elements(entries) x
      where x ->> 'Tabella' = 'ritrovamenti' and not exists (select 1 from public.find_rarities f where f.id = lower(x ->> 'Rarità'))
    union all select format('Tabelle luoghi %s: lore su un comune', x ->> 'Codice') from jsonb_array_elements(entries) x
      where x ->> 'Tabella' = 'ritrovamenti' and lower(x ->> 'Rarità') = 'comune' and (x ->> 'Nodo' <> '' or position('[[' in x ->> 'Testo') > 0)
    union all select format('Tabelle luoghi %s: manca il nome o la descrizione breve', x ->> 'Codice') from jsonb_array_elements(entries) x
      where x ->> 'Tabella' = 'ritrovamenti' and (x ->> 'Nome' = '' or x ->> 'Descrizione breve' = '')
    union all select format('Tabelle luoghi %s: niente citazioni in nome o descrizione breve', x ->> 'Codice') from jsonb_array_elements(entries) x
      where position('[[' in concat(x ->> 'Nome', x ->> 'Descrizione breve')) > 0);

  for obj in$b$),
    ('public.import_content(jsonb,boolean)', $a$root_id, distant_sign, description, tension)$a$, $b$root_id, distant_sign, description, tension, find_points)$b$),
    ('public.import_content(jsonb,boolean)', $a$r ->> 'Tensione')$a$, $b$r ->> 'Tensione', nullif(r ->> 'Punti Ritrovamento', '')::smallint)$b$),
    ('public.import_content(jsonb,boolean)', $a$tension = excluded.tension;$a$, $b$tension = excluded.tension, find_points = excluded.find_points;$b$),
    ('public.import_content(jsonb,boolean)', $a$landmark_table_entries (code, landmark_id, kind, position, body)$a$,
     $b$landmark_table_entries (code, landmark_id, kind, position, body, name, short_desc, rarity)$b$),
    ('public.import_content(jsonb,boolean)', $a$r ->> 'Tabella'), r ->> 'Testo')$a$, $b$r ->> 'Tabella'), r ->> 'Testo',
        case when r ->> 'Tabella' = 'ritrovamenti' then r ->> 'Nome' else '' end,
        case when r ->> 'Tabella' = 'ritrovamenti' then r ->> 'Descrizione breve' else '' end,
        case when r ->> 'Tabella' = 'ritrovamenti' then lower(r ->> 'Rarità') end)$b$),
    ('public.import_content(jsonb,boolean)', $a$kind = excluded.kind, body = excluded.body$a$,
     $b$kind = excluded.kind, body = excluded.body, name = excluded.name, short_desc = excluded.short_desc, rarity = excluded.rarity$b$)
  ) as t(fn, old, new)
  loop
    def := pg_get_functiondef(patch.fn::regprocedure);
    if position(patch.old in def) = 0 then raise exception 'testo non trovato in %: %', patch.fn, patch.old; end if;
    execute replace(def, patch.old, patch.new);
  end loop;
end $do$;
