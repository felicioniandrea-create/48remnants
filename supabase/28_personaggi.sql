-- Personaggi: contenuto, segreto a parte e scelta per campagna. Qui solo la struttura: i dati si importano a database.
create table public.characters (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  status text not null default 'bozza' check (status in ('bozza', 'pronto')),
  name text not null,
  lineage text not null default '',
  tagline text not null default '',
  image text not null default ''
);
-- Nessuna funzione legge questa tabella: il ruolo non deve mai arrivare al client.
create table public.character_secrets (
  character_id uuid primary key references public.characters(id) on delete cascade,
  role text not null default ''
);
create table public.campaign_characters (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.campaigns(id) on delete cascade,
  character_id uuid not null references public.characters(id),
  participant_id uuid references public.participants(id) on delete set null,
  status text not null default 'attivo' check (status in ('attivo', 'archiviato')),
  chosen_by uuid,
  chosen_at timestamptz not null default now(),
  unique (campaign_id, character_id)
);
create unique index campaign_characters_one_active on public.campaign_characters (campaign_id, participant_id) where status = 'attivo';
alter table public.characters enable row level security;
alter table public.character_secrets enable row level security;
alter table public.campaign_characters enable row level security;
revoke all on public.characters, public.character_secrets, public.campaign_characters from anon, authenticated;

-- Quanti partecipanti sono ancora senza personaggio.
create function public.characters_missing(p_campaign uuid) returns int
language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.participants p where p.campaign_id = p_campaign
    and not exists (select 1 from public.campaign_characters cc where cc.participant_id = p.id and cc.status = 'attivo');
$$;

-- Chi guarda è un partecipante senza personaggio, e non c'è un viaggio o un'esplorazione da concludere.
create function public.map_locked(p_campaign uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.campaigns c join public.participants p on p.campaign_id = c.id
    where c.id = p_campaign and c.travel is null and c.explore is null and p.user_id = public.current_owner()
      and not exists (select 1 from public.campaign_characters cc where cc.participant_id = p.id and cc.status = 'attivo'));
$$;
revoke execute on function public.characters_missing(uuid), public.map_locked(uuid) from public, anon, authenticated;

create function public.list_characters(p_code text) returns json
language plpgsql stable security definer set search_path = '' as $$
declare v_id uuid;
begin
  select c.id into v_id from public.campaigns c join public.participants p on p.campaign_id = c.id
    where c.code = upper(trim(p_code)) and p.user_id = public.current_owner();
  if v_id is null then raise exception 'Non fai parte di questa campagna'; end if;
  return (select coalesce(json_agg(json_build_object(
      'code', ch.code, 'name', ch.name, 'lineage', ch.lineage, 'tagline', ch.tagline, 'image', ch.image,
      'taken_by', p.name, 'gone', coalesce(cc.status = 'archiviato', false)) order by ch.code), '[]'::json)
    from public.characters ch
    left join public.campaign_characters cc on cc.character_id = ch.id and cc.campaign_id = v_id
    left join public.participants p on p.id = cc.participant_id and cc.status = 'attivo'
    where ch.status = 'pronto' or cc.id is not null);
end $$;

create function public.choose_character(p_code text, p_participant uuid, p_character text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := public.current_owner();
  v_id uuid;
  v_char uuid;
begin
  select id into v_id from public.campaigns where code = upper(trim(p_code)) for update;
  if v_id is null then raise exception 'Campagna non trovata'; end if;
  if not exists (select 1 from public.participants where campaign_id = v_id and user_id = v_user) then
    raise exception 'Non fai parte di questa campagna';
  end if;
  -- Si sceglie per sé, oppure per un Guest.
  if not exists (select 1 from public.participants where id = p_participant and campaign_id = v_id
                 and (user_id = v_user or user_id is null)) then
    raise exception 'Operazione non consentita';
  end if;
  if exists (select 1 from public.campaign_characters where participant_id = p_participant and status = 'attivo') then
    raise exception 'Il personaggio è già stato scelto';
  end if;
  select id into v_char from public.characters where code = p_character and status = 'pronto';
  if v_char is null then raise exception 'Personaggio non disponibile'; end if;
  if exists (select 1 from public.campaign_characters where campaign_id = v_id and character_id = v_char) then
    raise exception 'Questo personaggio non è più disponibile';
  end if;
  insert into public.campaign_characters (campaign_id, character_id, participant_id, chosen_by)
    values (v_id, v_char, p_participant, v_user);
  return public.get_campaign(p_code);
end $$;

-- Correzione del Creatore: il personaggio torna disponibile.
create function public.remove_character(p_code text, p_participant uuid) returns json
language plpgsql security definer set search_path = '' as $$
declare c public.campaigns;
begin
  select * into c from public.campaigns where code = upper(trim(p_code)) for update;
  if c.id is null then raise exception 'Campagna non trovata'; end if;
  if not coalesce(c.owner_id = public.current_owner(), false) then
    raise exception 'Solo il Creatore della campagna può rimuovere un personaggio';
  end if;
  delete from public.campaign_characters where campaign_id = c.id and participant_id = p_participant and status = 'attivo';
  return public.get_campaign(p_code);
end $$;
revoke execute on function public.list_characters(text), public.choose_character(text, uuid, text), public.remove_character(text, uuid) from public, anon;
grant execute on function public.list_characters(text), public.choose_character(text, uuid, text), public.remove_character(text, uuid) to authenticated;

-- Funzioni esistenti: scheda della campagna, segni sulla mappa, partenze, uscita e rimozione.
do $patch$
declare
  procedure_name text;
  d text;
  -- funzione, testo cercato, testo nuovo
  patches text[][] := array[
    ['get_campaign', $a$'online', coalesce(p.seen_at > now() - interval '25 seconds', false))$a$,
      $b$'online', coalesce(p.seen_at > now() - interval '25 seconds', false),
                                        'character', (select json_build_object('code', ch.code, 'name', ch.name, 'image', ch.image)
                                                      from public.campaign_characters cc join public.characters ch on ch.id = cc.character_id
                                                      where cc.participant_id = p.id and cc.status = 'attivo'))$b$],
    ['get_campaign', $a$'group', c.group_point, 'trail', c.trail,$a$,
      $b$'missing', public.characters_missing(c.id),
    'group', case when not public.map_locked(c.id) then c.group_point end,
    'trail', case when not public.map_locked(c.id) then c.trail end,$b$],
    ['get_campaign', $a$where cp.slot_id is not null or s.id in ('R', 'HUB')),$a$,
      $b$where (cp.slot_id is not null or s.id in ('R', 'HUB')) and not public.map_locked(c.id)),$b$],
    ['get_campaign', $a$where cl.campaign_id = c.id and (lo.area_id$a$, $b$where cl.campaign_id = c.id and not public.map_locked(c.id) and (lo.area_id$b$],
    ['get_map_signs', $a$where code = upper(trim(p_code)));$a$, $b$where code = upper(trim(p_code)) and not public.map_locked(id));$b$],
    ['start_travel', $a$if c.explore is not null then$a$,
      $b$if public.characters_missing(c.id) > 0 then raise exception 'Non tutti hanno un personaggio'; end if;
  if c.explore is not null then$b$],
    ['start_explore', $a$if c.travel is not null then$a$,
      $b$if public.characters_missing(c.id) > 0 then raise exception 'Non tutti hanno un personaggio'; end if;
  if c.travel is not null then$b$],
    -- Rimosso dal Creatore: il personaggio torna disponibile.
    ['remove_participant', $a$delete from public.participants
  where id = p_participant$a$,
      $b$delete from public.campaign_characters cc using public.participants p
  where cc.campaign_id = c.id and cc.participant_id = p_participant and cc.status = 'attivo'
    and p.id = p_participant and p.user_id is distinct from c.owner_id;
  delete from public.participants
  where id = p_participant$b$],
    -- Chi esce abbandona il personaggio, che non torna disponibile.
    ['leave_campaign', $a$delete from public.participants where id = v_me;$a$,
      $b$update public.campaign_characters set status = 'archiviato' where participant_id = v_me and status = 'attivo';
  delete from public.participants where id = v_me;$b$]
  ];
begin
  for i in 1 .. array_length(patches, 1) loop
    select pg_get_functiondef(oid) into d from pg_proc where pronamespace = 'public'::regnamespace and proname = patches[i][1];
    if position(patches[i][2] in d) = 0 then raise exception 'Testo non trovato in % (passo %)', patches[i][1], i; end if;
    execute replace(d, patches[i][2], patches[i][3]);
  end loop;
end $patch$;
