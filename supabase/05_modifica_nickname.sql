-- Il nickname si può modificare dal profilo.
create or replace function public.set_nickname(p_nickname text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid := public.current_owner();
  v_name text := trim(p_nickname);
begin
  if v_user is null then raise exception 'Accesso scaduto: accedi di nuovo'; end if;
  if char_length(v_name) not between 2 and 20 then raise exception 'Il nickname deve avere da 2 a 20 caratteri'; end if;
  begin
    insert into public.profiles (user_id, nickname) values (v_user, v_name)
      on conflict (user_id) do update set nickname = excluded.nickname;
  exception when unique_violation then
    raise exception 'Questo nickname è già preso: scegline un altro';
  end;
  begin
    update public.participants set name = v_name where user_id = v_user;
  exception when unique_violation then
    raise exception 'In una tua campagna c''è già un partecipante con questo nome';
  end;
  return public.get_profile();
end $$;
