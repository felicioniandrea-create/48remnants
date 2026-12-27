-- Accesso per tutti i giocatori, con un nickname unico per account.
create table public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  nickname text not null check (char_length(nickname) between 2 and 20),
  created_at timestamptz not null default now()
);
create unique index profiles_nickname_key on public.profiles (lower(nickname));
alter table public.profiles enable row level security;
revoke all on public.profiles from anon, authenticated;

-- user_id vuoto = giocatore senza dispositivo.
alter table public.participants add column user_id uuid references auth.users(id) on delete set null;
create unique index participants_user_key on public.participants (campaign_id, user_id);
create index participants_user_idx on public.participants (user_id);
update public.participants p set user_id = c.owner_id
  from public.campaigns c where c.id = p.campaign_id and p.is_facilitator and c.owner_id is not null;

create function public.get_profile() returns json
language plpgsql stable security definer set search_path = '' as $$
declare v_user uuid := public.current_owner();
begin
  if v_user is null then raise exception 'Accesso scaduto: accedi di nuovo'; end if;
  return json_build_object('nickname', (select nickname from public.profiles where user_id = v_user));
end $$;

create function public.set_nickname(p_nickname text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := public.current_owner();
  v_name text := trim(p_nickname);
begin
  if v_user is null then raise exception 'Accesso scaduto: accedi di nuovo'; end if;
  if char_length(v_name) not between 2 and 20 then raise exception 'Il nickname deve avere da 2 a 20 caratteri'; end if;
  if exists (select 1 from public.profiles where user_id = v_user) then raise exception 'Hai già un nickname'; end if;
  begin
    insert into public.profiles (user_id, nickname) values (v_user, v_name);
  exception when unique_violation then
    raise exception 'Questo nickname è già preso: scegline un altro';
  end;
  update public.participants set name = v_name where user_id = v_user;
  return public.get_profile();
end $$;

create or replace function public.get_campaign(p_code text) returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'code', c.code, 'name', c.name, 'narrator_id', c.narrator_id,
    'mine', coalesce(c.owner_id = public.current_owner(), false),
    'me', (select p.id from public.participants p where p.campaign_id = c.id and p.user_id = public.current_owner()),
    'participants', coalesce((
      select json_agg(json_build_object('id', p.id, 'name', p.name, 'guest', p.user_id is null)
                      order by p.created_at, p.id)
      from public.participants p where p.campaign_id = c.id), '[]'::json))
  from public.campaigns c where c.code = upper(trim(p_code));
$$;

create function public.create_campaign(p_name text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  v_user uuid := public.current_owner();
  v_nick text;
  v_code text;
  v_id uuid;
begin
  select nickname into v_nick from public.profiles where user_id = v_user;
  if v_nick is null then raise exception 'Accedi e scegli un nickname'; end if;
  loop
    select string_agg(substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1), '')
      into v_code from generate_series(1, 6);
    exit when not exists (select 1 from public.campaigns where code = v_code);
  end loop;
  insert into public.campaigns (code, name, owner_id) values (v_code, trim(p_name), v_user) returning id into v_id;
  insert into public.participants (campaign_id, name, is_facilitator, user_id) values (v_id, v_nick, true, v_user);
  return public.get_campaign(v_code);
end $$;

create function public.join_campaign(p_code text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := public.current_owner();
  v_nick text;
  v_id uuid;
begin
  select nickname into v_nick from public.profiles where user_id = v_user;
  if v_nick is null then raise exception 'Accedi e scegli un nickname'; end if;
  select id into v_id from public.campaigns where code = upper(trim(p_code)) for update;
  if v_id is null then raise exception 'Campagna non trovata'; end if;
  if not exists (select 1 from public.participants where campaign_id = v_id and user_id = v_user) then
    -- un giocatore aggiunto a mano con lo stesso nome viene collegato all'account
    update public.participants set user_id = v_user, name = v_nick
      where campaign_id = v_id and user_id is null and lower(name) = lower(v_nick);
    if not found then
      if (select count(*) from public.participants where campaign_id = v_id) >= 6 then
        raise exception 'La campagna ha già 6 partecipanti';
      end if;
      if exists (select 1 from public.participants where campaign_id = v_id and lower(name) = lower(v_nick)) then
        raise exception 'In questa campagna c''è già un partecipante con il tuo nickname';
      end if;
      insert into public.participants (campaign_id, name, user_id) values (v_id, v_nick, v_user);
    end if;
  end if;
  return public.get_campaign(p_code);
end $$;

create or replace function public.add_participant(p_code text, p_name text) returns json
language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  select c.id into v_id from public.campaigns c where c.code = upper(trim(p_code)) for update;
  if v_id is null then raise exception 'Campagna non trovata'; end if;
  if not exists (select 1 from public.participants where campaign_id = v_id and user_id = public.current_owner()) then
    raise exception 'Non fai parte di questa campagna';
  end if;
  if (select count(*) from public.participants where campaign_id = v_id) >= 6 then
    raise exception 'La campagna ha già 6 partecipanti';
  end if;
  if exists (select 1 from public.participants where campaign_id = v_id and lower(name) = lower(trim(p_name))) then
    raise exception 'Questo nome è già presente';
  end if;
  insert into public.participants (campaign_id, name) values (v_id, trim(p_name));
  return public.get_campaign(p_code);
end $$;

create or replace function public.set_narrator(p_code text, p_participant uuid) returns json
language plpgsql security definer set search_path = '' as $$
begin
  update public.campaigns c set narrator_id = p_participant
  where c.code = upper(trim(p_code))
    and exists (select 1 from public.participants p where p.id = p_participant and p.campaign_id = c.id)
    and exists (select 1 from public.participants p where p.campaign_id = c.id and p.user_id = public.current_owner());
  if not found then raise exception 'Operazione non consentita'; end if;
  return public.get_campaign(p_code);
end $$;

create or replace function public.list_my_campaigns() returns json
language plpgsql stable security definer set search_path = '' as $$
declare v_user uuid := public.current_owner();
begin
  if v_user is null then raise exception 'Accesso scaduto: accedi di nuovo'; end if;
  return coalesce((
    select json_agg(json_build_object('code', c.code, 'name', c.name, 'mine', coalesce(c.owner_id = v_user, false))
                    order by c.created_at desc)
    from public.campaigns c
    where c.owner_id = v_user
       or exists (select 1 from public.participants p where p.campaign_id = c.id and p.user_id = v_user)), '[]'::json);
end $$;

revoke execute on function public.create_campaign(text, text) from public, anon, authenticated;
revoke execute on function public.get_profile(), public.set_nickname(text), public.create_campaign(text),
  public.join_campaign(text), public.add_participant(text, text), public.set_narrator(text, uuid) from public, anon;
grant execute on function public.get_profile(), public.set_nickname(text), public.create_campaign(text),
  public.join_campaign(text), public.add_participant(text, text), public.set_narrator(text, uuid) to authenticated;
