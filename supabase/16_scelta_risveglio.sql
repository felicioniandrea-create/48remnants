-- Alla creazione e al reset si sceglie se partire dal Risveglio (con tutorial) o dall'Hub.
alter table public.campaigns add column tutorial boolean not null default false;

drop function public.create_campaign(text);
create function public.create_campaign(p_name text, p_tutorial boolean default false) returns json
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
  insert into public.campaigns (code, name, owner_id, tutorial, group_point)
    values (v_code, trim(p_name), v_user, p_tutorial, case when p_tutorial then 'R' else 'HUB' end)
    returning id into v_id;
  insert into public.participants (campaign_id, name, is_facilitator, user_id) values (v_id, v_nick, true, v_user)
    returning id into v_participant;
  update public.campaigns set narrator_id = v_participant where id = v_id;
  return public.get_campaign(v_code);
end $$;
revoke execute on function public.create_campaign(text, boolean) from public, anon;
grant execute on function public.create_campaign(text, boolean) to authenticated;

drop function public.reset_campaign(text);
create function public.reset_campaign(p_code text, p_tutorial boolean default true) returns json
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
  update public.campaigns set tutorial = p_tutorial, group_point = case when p_tutorial then 'R' else 'HUB' end where id = c.id;
  return public.get_campaign(p_code);
end $$;
revoke execute on function public.reset_campaign(text, boolean) from public, anon;
grant execute on function public.reset_campaign(text, boolean) to authenticated;
