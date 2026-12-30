-- Scoperte: misteri, nodi, frammenti, importazione dal foglio e lettura. Solo struttura: nessun contenuto.

-- ── Codici del foglio sugli oggetti, per aggiornarli senza duplicarli ──
alter table public.landmarks add column code text unique;
alter table public.loot add column code text unique;
alter table public.landmark_table_entries add column code text unique;
alter table public.moves add column code text unique;
-- Le mosse base già presenti prendono il codice del foglio, così l'importazione le aggiorna.
update public.moves set code = 'MOSSA-BASE-' || position where landmark_id is null;

-- ── Contenuti ──
create table public.mysteries (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name text not null,
  color text not null check (color ~ '^#[0-9A-Fa-f]{6}$')
);
create table public.nodes (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  mystery_id uuid not null references public.mysteries (id),
  name text not null
);
-- Il testo resta sull'oggetto. Le fonti future si aggiungono come altre colonne di origine.
create table public.fragments (
  id uuid primary key default gen_random_uuid(),
  node_id uuid not null references public.nodes (id),
  loot_id uuid unique references public.loot (id) on delete cascade,
  entry_id uuid unique references public.landmark_table_entries (id) on delete cascade,
  constraint fragments_one_source check (num_nonnulls(loot_id, entry_id) = 1)
);
create table public.fragment_links (
  fragment_id uuid not null references public.fragments (id) on delete cascade,
  node_id uuid not null references public.nodes (id) on delete cascade,
  primary key (fragment_id, node_id)
);
-- ── Stato di ogni campagna ──
create table public.campaign_fragments (
  campaign_id uuid not null references public.campaigns (id) on delete cascade,
  fragment_id uuid not null references public.fragments (id) on delete cascade,
  found_at timestamptz not null default now(),
  primary key (campaign_id, fragment_id)
);
alter table public.mysteries enable row level security;
alter table public.nodes enable row level security;
alter table public.fragments enable row level security;
alter table public.fragment_links enable row level security;
alter table public.campaign_fragments enable row level security;
revoke all on public.mysteries, public.nodes, public.fragments, public.fragment_links, public.campaign_fragments from anon, authenticated;

-- Prendere un bottino sblocca il suo frammento.
create function public.unlock_loot_fragment() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.campaign_fragments (campaign_id, fragment_id, found_at)
    select new.campaign_id, f.id, new.found_at from public.fragments f where f.loot_id = new.loot_id
    on conflict do nothing;
  return new;
end $$;
create trigger campaign_loot_fragment after insert on public.campaign_loot
  for each row execute function public.unlock_loot_fragment();

-- ── Citazioni: [[CODICE-NODO|parole]] ──
create function public.clean_text(t text) returns text
language sql immutable set search_path = '' as $$
  select regexp_replace(t, '\[\[([^][|]+)\|([^][|]+)\]\]', '\2', 'g');
$$;

-- Il testo a pezzi: il client riceve parole e nodi, mai la sintassi né i codici.
create function public.text_parts(t text) returns json
language plpgsql stable security definer set search_path = '' as $$
declare
  plain text[] := regexp_split_to_array(t, '\[\[[^][|]+\|[^][|]+\]\]');
  m text[];
  i int := 1;
  parts jsonb := '[]';
begin
  for m in select regexp_matches(t, '\[\[([^][|]+)\|([^][|]+)\]\]', 'g') loop
    if plain[i] <> '' then parts := parts || jsonb_build_object('text', plain[i]); end if;
    parts := parts || jsonb_build_object('text', m[2], 'node', (select n.id from public.nodes n where n.code = trim(m[1])));
    i := i + 1;
  end loop;
  if plain[i] <> '' then parts := parts || jsonb_build_object('text', plain[i]); end if;
  return parts::json;
end $$;

-- ── Importazione ──
-- Una scheda del foglio (intestazione + righe) come oggetti colonna -> valore.
create function public.sheet_rows(sheet jsonb) returns setof jsonb
language sql immutable set search_path = '' as $$
  select o from (
    select r.i, (select jsonb_object_agg(h.name, trim(coalesce(r.v ->> (h.j::int - 1), '')))
                 from jsonb_array_elements_text(sheet -> 0) with ordinality h(name, j)) as o,
           exists (select 1 from jsonb_array_elements_text(r.v) c where trim(c) <> '') as filled
    from jsonb_array_elements(sheet) with ordinality r(v, i) where r.i > 1
  ) x where filled order by i;
$$;

-- p_data: {"Landmark": [[...]], "Aree": ..., "Mosse": ..., "Tabelle luoghi": ..., "Bottino": ..., "Misteri": ..., "Nodi": ..., "Liste": ...}
-- Se c'è anche un solo errore non scrive nulla. p_examples include le righe ES- (solo per le prove).
create function public.import_content(p_data jsonb, p_examples boolean default false) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  errors text[] := '{}';
  warnings text[] := '{}';
  r jsonb;
  tab text;
  col text;
  lands jsonb; areas jsonb; moves jsonb; entries jsonb; loots jsonb; mys jsonb; nods jsonb; roots jsonb;
  land_codes text[]; all_land_codes text[]; node_codes text[]; mystery_codes text[]; root_names text[];
  v_id uuid;
  v_node uuid;
  v_land uuid;
  obj record;
begin
  for tab, col in select * from (values
    ('Landmark', 'Codice,Stato,Nome,Categoria,Sessioni (1-3),Punti Sfida,Radice,Da lontano,All''arrivo,Tensione'),
    ('Aree', 'Landmark,N. area (1-5),Testo'),
    ('Mosse', 'Codice,Landmark (vuoto = base),Ordine,Testo,Costo PS,Si sblocca dopo (% PS spesi)'),
    ('Tabelle luoghi', 'Codice,Landmark,Tabella,Testo,Nodo'),
    ('Bottino', 'Codice,Stato,Tipo,Testo,Rango (nascosto),Landmark (vuoto = si pesca),Radice 1,Radice 2,Radice 3,Nodo'),
    ('Misteri', 'Codice,Nome,Colore'),
    ('Nodi', 'Codice,Mistero,Nome'),
    ('Liste', 'Radici,Tipo di radice')) t(a, b)
  loop
    if p_data -> tab -> 0 is null then
      errors := errors || format('Manca la scheda %s', tab);
    else
      errors := errors || array(select format('Scheda %s: manca la colonna %s', tab, c) from unnest(string_to_array(col, ',')) c
                                where not (p_data -> tab -> 0) ? c);
    end if;
  end loop;
  if errors <> '{}' then return jsonb_build_object('ok', false, 'errors', errors); end if;

  -- Righe da importare: le ES- solo per prova, le altre solo se pronte (dove c'è lo Stato).
  all_land_codes := array(select x ->> 'Codice' from public.sheet_rows(p_data -> 'Landmark') x);
  select coalesce(jsonb_agg(x), '[]') into lands from public.sheet_rows(p_data -> 'Landmark') x
    where case when x ->> 'Codice' like 'ES-%' then p_examples else x ->> 'Stato' = 'pronto' end;
  land_codes := array(select x ->> 'Codice' from jsonb_array_elements(lands) x);
  select coalesce(jsonb_agg(x), '[]') into areas from public.sheet_rows(p_data -> 'Aree') x
    where x ->> 'Landmark' = any(land_codes) or not x ->> 'Landmark' = any(all_land_codes);
  select coalesce(jsonb_agg(x), '[]') into moves from public.sheet_rows(p_data -> 'Mosse') x
    where case when x ->> 'Codice' like 'ES-%' and not p_examples then false
               else x ->> 'Landmark (vuoto = base)' = '' or x ->> 'Landmark (vuoto = base)' = any(land_codes)
                    or not x ->> 'Landmark (vuoto = base)' = any(all_land_codes) end;
  select coalesce(jsonb_agg(x), '[]') into entries from public.sheet_rows(p_data -> 'Tabelle luoghi') x
    where case when x ->> 'Codice' like 'ES-%' and not p_examples then false
               else x ->> 'Landmark' = any(land_codes) or not x ->> 'Landmark' = any(all_land_codes) end;
  select coalesce(jsonb_agg(x), '[]') into loots from public.sheet_rows(p_data -> 'Bottino') x
    where case when x ->> 'Codice' like 'ES-%' then p_examples else x ->> 'Stato' = 'pronto' end;
  select coalesce(jsonb_agg(x), '[]') into mys from public.sheet_rows(p_data -> 'Misteri') x
    where p_examples or x ->> 'Codice' not like 'ES-%';
  select coalesce(jsonb_agg(x), '[]') into nods from public.sheet_rows(p_data -> 'Nodi') x
    where p_examples or x ->> 'Codice' not like 'ES-%';
  select coalesce(jsonb_agg(x), '[]') into roots from public.sheet_rows(p_data -> 'Liste') x where x ->> 'Radici' <> '';
  mystery_codes := array(select x ->> 'Codice' from jsonb_array_elements(mys) x);
  node_codes := array(select x ->> 'Codice' from jsonb_array_elements(nods) x);
  root_names := array(select x ->> 'Radici' from jsonb_array_elements(roots) x) || array(select name from public.roots);

  -- Codici mancanti o doppi
  for tab, r in select * from (values ('Landmark', lands), ('Mosse', moves), ('Tabelle luoghi', entries), ('Bottino', loots), ('Misteri', mys), ('Nodi', nods)) t(a, b) loop
    errors := errors || array(select format('%s: riga senza codice', tab) from jsonb_array_elements(r) x where x ->> 'Codice' = '');
    errors := errors || array(select format('%s: codice doppio %s', tab, x ->> 'Codice') from jsonb_array_elements(r) x
                              where x ->> 'Codice' <> '' group by x ->> 'Codice' having count(*) > 1);
  end loop;
  errors := errors || array(select format('Aree: %s, area %s ripetuta', x ->> 'Landmark', x ->> 'N. area (1-5)')
    from jsonb_array_elements(areas) x group by x ->> 'Landmark', x ->> 'N. area (1-5)' having count(*) > 1);

  -- Valori
  errors := errors || array(
    select format('Landmark %s: categoria sconosciuta', x ->> 'Codice') from jsonb_array_elements(lands) x
      where not exists (select 1 from public.landmark_categories k where k.id = x ->> 'Categoria')
    union all select format('Landmark %s: radice sconosciuta', x ->> 'Codice') from jsonb_array_elements(lands) x
      where x ->> 'Radice' <> '' and not x ->> 'Radice' = any(root_names)
    union all select format('Landmark %s: sessioni deve essere 1, 2 o 3', x ->> 'Codice') from jsonb_array_elements(lands) x
      where x ->> 'Sessioni (1-3)' !~ '^[1-3]?$'
    union all select format('Landmark %s: Punti Sfida non numerici', x ->> 'Codice') from jsonb_array_elements(lands) x
      where x ->> 'Punti Sfida' !~ '^\d{0,3}$'
    union all select format('Aree: landmark inesistente %s', x ->> 'Landmark') from jsonb_array_elements(areas) x
      where not x ->> 'Landmark' = any(land_codes)
    union all select format('Aree: %s, numero area non valido', x ->> 'Landmark') from jsonb_array_elements(areas) x
      where x ->> 'N. area (1-5)' !~ '^[1-5]$'
    union all select format('Mosse %s: landmark inesistente', x ->> 'Codice') from jsonb_array_elements(moves) x
      where x ->> 'Landmark (vuoto = base)' <> '' and not x ->> 'Landmark (vuoto = base)' = any(land_codes)
    union all select format('Mosse %s: numeri non validi', x ->> 'Codice') from jsonb_array_elements(moves) x
      where x ->> 'Ordine' !~ '^\d{1,3}$' or x ->> 'Costo PS' !~ '^\d{1,3}$'
         or (x ->> 'Landmark (vuoto = base)' <> '') <> (x ->> 'Si sblocca dopo (% PS spesi)' ~ '^(100|\d{1,2})$')
    union all select format('Tabelle luoghi %s: landmark inesistente', x ->> 'Codice') from jsonb_array_elements(entries) x
      where not x ->> 'Landmark' = any(land_codes)
    union all select format('Tabelle luoghi %s: tabella sconosciuta', x ->> 'Codice') from jsonb_array_elements(entries) x
      where x ->> 'Tabella' not in ('incontri', 'ritrovamenti')
    union all select format('Tabelle luoghi %s: Nodo su una voce che non è un ritrovamento', x ->> 'Codice') from jsonb_array_elements(entries) x
      where x ->> 'Nodo' <> '' and x ->> 'Tabella' <> 'ritrovamenti'
    union all select format('Bottino %s: tipo sconosciuto', x ->> 'Codice') from jsonb_array_elements(loots) x
      where x ->> 'Tipo' not in ('comune', 'reliquia', 'chiave')
    union all select format('Bottino %s: rango non numerico', x ->> 'Codice') from jsonb_array_elements(loots) x
      where x ->> 'Rango (nascosto)' !~ '^\d{0,3}$'
    union all select format('Bottino %s: landmark inesistente o non pronto', x ->> 'Codice') from jsonb_array_elements(loots) x
      where x ->> 'Landmark (vuoto = si pesca)' <> '' and not x ->> 'Landmark (vuoto = si pesca)' = any(land_codes)
    union all select format('Bottino %s: radice sconosciuta %s', x ->> 'Codice', v) from jsonb_array_elements(loots) x,
      lateral (values (x ->> 'Radice 1'), (x ->> 'Radice 2'), (x ->> 'Radice 3')) q(v) where v <> '' and not v = any(root_names)
    union all select format('Misteri %s: colore non valido (serve #RRGGBB)', x ->> 'Codice') from jsonb_array_elements(mys) x
      where x ->> 'Colore' !~ '^#[0-9A-Fa-f]{6}$'
    union all select format('Misteri %s: manca il nome', x ->> 'Codice') from jsonb_array_elements(mys) x where x ->> 'Nome' = ''
    union all select format('Nodi %s: manca il nome', x ->> 'Codice') from jsonb_array_elements(nods) x where x ->> 'Nome' = ''
    union all select format('Nodi %s: mistero inesistente %s', x ->> 'Codice', x ->> 'Mistero') from jsonb_array_elements(nods) x
      where not x ->> 'Mistero' = any(mystery_codes));

  -- Frammenti e citazioni
  for obj in
    select 'Bottino ' || (x ->> 'Codice') as label, x ->> 'Testo' as body, x ->> 'Nodo' as node, true as readable from jsonb_array_elements(loots) x
    union all select 'Tabelle luoghi ' || (x ->> 'Codice'), x ->> 'Testo', x ->> 'Nodo', x ->> 'Tabella' = 'ritrovamenti' from jsonb_array_elements(entries) x
    union all select 'Landmark ' || (x ->> 'Codice'), concat_ws(' ', x ->> 'Da lontano', x ->> 'All''arrivo', x ->> 'Tensione'), '', false from jsonb_array_elements(lands) x
    union all select 'Aree ' || (x ->> 'Landmark'), x ->> 'Testo', '', false from jsonb_array_elements(areas) x
    union all select 'Mosse ' || (x ->> 'Codice'), x ->> 'Testo', '', false from jsonb_array_elements(moves) x
  loop
    if obj.node <> '' and not obj.node = any(node_codes) then
      errors := errors || format('%s: nodo inesistente %s', obj.label, obj.node);
    end if;
    if public.clean_text(obj.body) ~ '\[\[|\]\]' then
      errors := errors || format('%s: parentesi di citazione rotte', obj.label);
    elsif public.clean_text(obj.body) <> obj.body then
      if not obj.readable then
        errors := errors || format('%s: le citazioni si possono usare solo nel bottino e nei ritrovamenti', obj.label);
      elsif obj.node = '' then
        errors := errors || format('%s: cita un nodo ma non ha un Nodo proprio', obj.label);
      end if;
      errors := errors || array(select format('%s: cita un nodo inesistente %s', obj.label, trim(q[1]))
        from regexp_matches(obj.body, '\[\[([^][|]+)\|[^][|]+\]\]', 'g') q where not trim(q[1]) = any(node_codes));
    end if;
  end loop;

  if errors <> '{}' then return jsonb_build_object('ok', false, 'errors', errors); end if;

  -- Scrittura
  for r in select * from jsonb_array_elements(roots) loop
    update public.roots set kind = r ->> 'Tipo di radice' where name = r ->> 'Radici' and r ->> 'Tipo di radice' <> '';
    if not exists (select 1 from public.roots where name = r ->> 'Radici') then
      insert into public.roots (name, kind) values (r ->> 'Radici', r ->> 'Tipo di radice');
    end if;
  end loop;
  for r in select * from jsonb_array_elements(mys) loop
    insert into public.mysteries (code, name, color) values (r ->> 'Codice', r ->> 'Nome', r ->> 'Colore')
      on conflict (code) do update set name = excluded.name, color = excluded.color;
  end loop;
  for r in select * from jsonb_array_elements(nods) loop
    insert into public.nodes (code, name, mystery_id)
      values (r ->> 'Codice', r ->> 'Nome', (select id from public.mysteries where code = r ->> 'Mistero'))
      on conflict (code) do update set name = excluded.name, mystery_id = excluded.mystery_id;
  end loop;
  for r in select * from jsonb_array_elements(lands) loop
    insert into public.landmarks (code, name, category, depth, challenge_points, root_id, distant_sign, description, tension)
      values (r ->> 'Codice', r ->> 'Nome', r ->> 'Categoria', nullif(r ->> 'Sessioni (1-3)', '')::smallint,
        nullif(r ->> 'Punti Sfida', '')::smallint, (select id from public.roots where name = r ->> 'Radice' limit 1),
        r ->> 'Da lontano', r ->> 'All''arrivo', r ->> 'Tensione')
      on conflict (code) do update set name = excluded.name, category = excluded.category, depth = excluded.depth,
        challenge_points = excluded.challenge_points, root_id = excluded.root_id, distant_sign = excluded.distant_sign,
        description = excluded.description, tension = excluded.tension;
  end loop;
  for r in select * from jsonb_array_elements(areas) loop
    insert into public.landmark_areas (landmark_id, position, body)
      values ((select id from public.landmarks where code = r ->> 'Landmark'), (r ->> 'N. area (1-5)')::smallint, r ->> 'Testo')
      on conflict (landmark_id, position) do update set body = excluded.body;
  end loop;
  -- roll_kind delle mosse base non sta nel foglio: resta com'è.
  for r in select * from jsonb_array_elements(moves) loop
    insert into public.moves (code, landmark_id, position, body, cost, unlock_percent)
      values (r ->> 'Codice', (select id from public.landmarks where code = r ->> 'Landmark (vuoto = base)'),
        (r ->> 'Ordine')::smallint, r ->> 'Testo', (r ->> 'Costo PS')::smallint,
        nullif(r ->> 'Si sblocca dopo (% PS spesi)', '')::smallint)
      on conflict (code) do update set landmark_id = excluded.landmark_id, position = excluded.position,
        body = excluded.body, cost = excluded.cost, unlock_percent = excluded.unlock_percent;
  end loop;
  for r in select * from jsonb_array_elements(entries) loop
    v_land := (select id from public.landmarks where code = r ->> 'Landmark');
    insert into public.landmark_table_entries (code, landmark_id, kind, position, body)
      values (r ->> 'Codice', v_land, r ->> 'Tabella',
        1 + (select count(*) from public.landmark_table_entries e where e.landmark_id = v_land and e.kind = r ->> 'Tabella'), r ->> 'Testo')
      on conflict (code) do update set landmark_id = excluded.landmark_id, kind = excluded.kind, body = excluded.body
      returning id into v_id;
    v_node := (select id from public.nodes where code = r ->> 'Nodo');
    if v_node is null then
      delete from public.fragments where entry_id = v_id;
    else
      insert into public.fragments (node_id, entry_id) values (v_node, v_id)
        on conflict (entry_id) do update set node_id = excluded.node_id;
    end if;
  end loop;
  for r in select * from jsonb_array_elements(loots) loop
    insert into public.loot (code, type, body, rank, landmark_id)
      values (r ->> 'Codice', r ->> 'Tipo', r ->> 'Testo', nullif(r ->> 'Rango (nascosto)', '')::smallint,
        (select id from public.landmarks where code = r ->> 'Landmark (vuoto = si pesca)'))
      on conflict (code) do update set type = excluded.type, body = excluded.body, rank = excluded.rank, landmark_id = excluded.landmark_id
      returning id into v_id;
    delete from public.loot_roots where loot_id = v_id;
    insert into public.loot_roots (loot_id, root_id)
      select distinct v_id, x.id from public.roots x where x.name in (r ->> 'Radice 1', r ->> 'Radice 2', r ->> 'Radice 3');
    v_node := (select id from public.nodes where code = r ->> 'Nodo');
    if v_node is null then
      delete from public.fragments where loot_id = v_id;
    else
      insert into public.fragments (node_id, loot_id) values (v_node, v_id)
        on conflict (loot_id) do update set node_id = excluded.node_id;
    end if;
  end loop;

  -- Collegamenti, ricavati di nuovo da tutti i testi dei frammenti.
  delete from public.fragment_links where true;
  insert into public.fragment_links (fragment_id, node_id)
    select distinct f.id, n.id
    from public.fragments f
    left join public.loot lo on lo.id = f.loot_id
    left join public.landmark_table_entries e on e.id = f.entry_id
    cross join lateral regexp_matches(coalesce(lo.body, e.body), '\[\[([^][|]+)\|[^][|]+\]\]', 'g') q
    join public.nodes n on n.code = trim(q[1])
    where n.id <> f.node_id;

  -- Bottini già presi che ora hanno un frammento.
  insert into public.campaign_fragments (campaign_id, fragment_id, found_at)
    select cl.campaign_id, f.id, cl.found_at from public.campaign_loot cl join public.fragments f on f.loot_id = cl.loot_id
    on conflict do nothing;

  warnings := array(
    select format('Nodo %s senza frammenti', n.code) from public.nodes n
      where not exists (select 1 from public.fragments f where f.node_id = n.id)
    union all select format('Nel database ma non fra le righe importate: %s %s', s.kind, s.code) from (
      select 'landmark' as kind, code from public.landmarks where code is not null and not code = any(land_codes)
      union all select 'mossa', code from public.moves m where code is not null and code not in (select x ->> 'Codice' from jsonb_array_elements(moves) x)
      union all select 'voce di tabella', code from public.landmark_table_entries where code is not null and code not in (select x ->> 'Codice' from jsonb_array_elements(entries) x)
      union all select 'bottino', code from public.loot where code is not null and code not in (select x ->> 'Codice' from jsonb_array_elements(loots) x)
      union all select 'mistero', code from public.mysteries where not code = any(mystery_codes)
      union all select 'nodo', code from public.nodes where not code = any(node_codes)) s);

  return jsonb_build_object('ok', true, 'warnings', warnings, 'imported', jsonb_build_object(
    'landmark', jsonb_array_length(lands), 'aree', jsonb_array_length(areas), 'mosse', jsonb_array_length(moves),
    'voci', jsonb_array_length(entries), 'bottini', jsonb_array_length(loots), 'misteri', jsonb_array_length(mys),
    'nodi', jsonb_array_length(nods), 'frammenti', (select count(*) from public.fragments),
    'collegamenti', (select count(*) from public.fragment_links)));
end $$;

-- ── Lettura: solo ciò che la campagna ha il diritto di vedere ──
create function public.get_discoveries(p_code text, p_token uuid default null) returns json
language plpgsql stable security definer set search_path = '' as $$
declare
  c public.campaigns;
  member boolean;
  result json;
begin
  select * into c from public.campaigns where code = upper(trim(p_code));
  member := exists (select 1 from public.participants where campaign_id = c.id and user_id = public.current_owner());
  if c.id is null or not (member or coalesce(c.table_token = p_token, false)) then
    raise exception 'Non fai parte di questa campagna';
  end if;
  if member and public.map_locked(c.id) then
    return json_build_object('mysteries', '[]'::json, 'nodes', '[]'::json, 'fragments', '[]'::json);
  end if;
  with found as (
    select f.id, f.node_id, cf.found_at, public.text_parts(coalesce(lo.body, e.body)) as parts
    from public.campaign_fragments cf
    join public.fragments f on f.id = cf.fragment_id
    left join public.loot lo on lo.id = f.loot_id
    left join public.landmark_table_entries e on e.id = f.entry_id
    where cf.campaign_id = c.id
  ), visible as (
    select n.id, n.mystery_id, n.name,
      (select count(*) from found x where x.node_id = n.id) as own,
      (select count(*) from public.fragments f where f.node_id = n.id) as total
    from public.nodes n
    where n.id in (select node_id from found)
       or n.id in (select l.node_id from public.fragment_links l where l.fragment_id in (select id from found))
  )
  select json_build_object(
    'mysteries', (select coalesce(json_agg(json_build_object('id', m.id, 'name', m.name, 'color', m.color,
        'more', exists (select 1 from public.fragments f join public.nodes n on n.id = f.node_id
                        where n.mystery_id = m.id and f.id not in (select id from found))) order by m.code), '[]'::json)
      from public.mysteries m where m.id in (select mystery_id from visible)),
    'nodes', (select coalesce(json_agg(json_build_object('id', v.id, 'mystery', v.mystery_id,
        'state', case when v.own = 0 then 'citato' when v.own = v.total then 'completo' else 'parziale' end,
        'name', case when v.own > 0 then v.name end,
        'more', v.total > v.own) order by v.id), '[]'::json) from visible v),
    'fragments', (select coalesce(json_agg(json_build_object('id', x.id, 'node', x.node_id, 'found_at', x.found_at, 'parts', x.parts)
        order by x.found_at, x.id), '[]'::json) from found x))
  into result;
  return result;
end $$;

revoke execute on function public.unlock_loot_fragment(), public.clean_text(text), public.text_parts(text),
  public.sheet_rows(jsonb), public.import_content(jsonb, boolean) from public, anon, authenticated;
revoke execute on function public.get_discoveries(text, uuid) from public;
grant execute on function public.get_discoveries(text, uuid) to anon, authenticated;

-- ── Funzioni esistenti: il reset cancella le scoperte, la scheda mostra il testo senza citazioni ──
do $do$
declare
  patch record;
  def text;
begin
  for patch in select * from (values
    ('public.reset_campaign(text,boolean)', $a$delete from public.campaign_loot where campaign_id = c.id;$a$,
     $b$delete from public.campaign_fragments where campaign_id = c.id;
  delete from public.campaign_loot where campaign_id = c.id;$b$),
    ('public.get_landmark_sheet(text)', $a$'body', lo.body$a$, $b$'body', public.clean_text(lo.body)$b$),
    ('public.get_landmark_sheet(text)', $a$'body', e.body$a$, $b$'body', public.clean_text(e.body)$b$)
  ) as t(fn, old, new)
  loop
    def := pg_get_functiondef(patch.fn::regprocedure);
    if position(patch.old in def) = 0 then raise exception 'testo non trovato in %', patch.fn; end if;
    execute replace(def, patch.old, patch.new);
  end loop;
end $do$;
