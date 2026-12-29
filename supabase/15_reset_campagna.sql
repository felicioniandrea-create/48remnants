-- Reset dei dati di gioco di una campagna (Narratore o Creatore). Restano campagna, partecipanti e narratore.
create function public.reset_campaign(p_code text) returns json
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
  update public.campaigns set group_point = 'R' where id = c.id;
  return public.get_campaign(p_code);
end $$;
revoke execute on function public.reset_campaign(text) from public, anon;
grant execute on function public.reset_campaign(text) to authenticated;
