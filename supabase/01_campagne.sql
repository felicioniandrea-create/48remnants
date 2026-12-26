-- Passo 1: campagne, partecipanti, narratore.
-- Le tabelle non sono accessibili direttamente: si passa solo dalle funzioni.

create table public.campaigns (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  name text not null check (char_length(name) between 1 and 60),
  narrator_id uuid,
  created_at timestamptz not null default now()
);

create table public.participants (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.campaigns(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 30),
  is_facilitator boolean not null default false,
  created_at timestamptz not null default now()
);
create unique index participants_name_key on public.participants (campaign_id, lower(name));

alter table public.campaigns add constraint campaigns_narrator_fk
  foreign key (narrator_id) references public.participants(id) on delete set null;
create index campaigns_narrator_idx on public.campaigns (narrator_id);

alter table public.campaigns enable row level security;
alter table public.participants enable row level security;
revoke all on public.campaigns, public.participants from anon, authenticated;

create function public.get_campaign(p_code text) returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'code', c.code, 'name', c.name, 'narrator_id', c.narrator_id,
    'participants', coalesce((
      select json_agg(json_build_object('id', p.id, 'name', p.name, 'is_facilitator', p.is_facilitator)
                      order by p.created_at, p.id)
      from public.participants p where p.campaign_id = c.id), '[]'::json))
  from public.campaigns c where c.code = upper(trim(p_code));
$$;

create function public.create_campaign(p_name text, p_facilitator text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  v_code text;
  v_id uuid;
begin
  loop
    select string_agg(substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1), '')
      into v_code from generate_series(1, 6);
    exit when not exists (select 1 from public.campaigns where code = v_code);
  end loop;
  insert into public.campaigns (code, name) values (v_code, trim(p_name)) returning id into v_id;
  insert into public.participants (campaign_id, name, is_facilitator)
    values (v_id, trim(p_facilitator), true);
  return public.get_campaign(v_code);
end $$;

create function public.add_participant(p_code text, p_name text) returns json
language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  select id into v_id from public.campaigns where code = upper(trim(p_code)) for update;
  if v_id is null then raise exception 'Campagna non trovata'; end if;
  if (select count(*) from public.participants where campaign_id = v_id) >= 6 then
    raise exception 'La campagna ha già 6 partecipanti';
  end if;
  if exists (select 1 from public.participants where campaign_id = v_id and lower(name) = lower(trim(p_name))) then
    raise exception 'Questo nome è già presente';
  end if;
  insert into public.participants (campaign_id, name) values (v_id, trim(p_name));
  return public.get_campaign(p_code);
end $$;

create function public.set_narrator(p_code text, p_participant uuid) returns json
language plpgsql security definer set search_path = '' as $$
begin
  update public.campaigns c set narrator_id = p_participant
  where c.code = upper(trim(p_code))
    and exists (select 1 from public.participants p where p.id = p_participant and p.campaign_id = c.id);
  if not found then raise exception 'Partecipante non valido'; end if;
  return public.get_campaign(p_code);
end $$;

revoke execute on function public.get_campaign(text), public.create_campaign(text, text),
  public.add_participant(text, text), public.set_narrator(text, uuid) from public;
grant execute on function public.get_campaign(text), public.create_campaign(text, text),
  public.add_participant(text, text), public.set_narrator(text, uuid) to anon, authenticated;
