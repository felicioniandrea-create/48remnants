-- "Esci dalla campagna".
-- Se non resta nessun giocatore con dispositivo (nessuno o solo Guest) la campagna viene eliminata,
-- ma solo se chi esce lo ha confermato (p_delete). Restituisce true se la campagna è stata eliminata.
-- Il Narratore che esce è sostituito a caso; il ruolo di Creatore, se serve, passa al Narratore.
create function public.leave_campaign(p_code text, p_delete boolean default false) returns boolean
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns;
  v_user uuid := public.current_owner();
  v_me uuid;
begin
  select * into c from public.campaigns where code = upper(trim(p_code)) for update;
  if c.id is null then raise exception 'Campagna non trovata'; end if;
  select id into v_me from public.participants where campaign_id = c.id and user_id = v_user;
  if v_me is null then raise exception 'Non fai parte di questa campagna'; end if;

  if not exists (select 1 from public.participants
                 where campaign_id = c.id and id <> v_me and user_id is not null) then
    if not p_delete then
      raise exception 'Sei rimasto l''unico giocatore con un dispositivo: riprova per confermare.';
    end if;
    delete from public.campaigns where id = c.id;
    return true;
  end if;

  delete from public.participants where id = v_me;
  update public.campaigns set narrator_id =
    (select id from public.participants where campaign_id = c.id and user_id is not null order by random() limit 1)
  where id = c.id and narrator_id is null;
  if c.owner_id = v_user then
    update public.campaigns set owner_id =
      (select p.user_id from public.participants p join public.campaigns k on k.narrator_id = p.id where k.id = c.id)
    where id = c.id;
  end if;
  return false;
end $$;

revoke execute on function public.leave_campaign(text, boolean) from public, anon;
grant execute on function public.leave_campaign(text, boolean) to authenticated;
