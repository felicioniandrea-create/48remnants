-- Landmark: ognuno ha il proprio "segno da lontano" (GAME_DESIGN.md, sezione 6).
-- I testi si scrivono direttamente nel database: il repository è pubblico.
create table public.landmarks (
  id uuid primary key default gen_random_uuid(),
  category text not null check (category in ('risveglio', 'hub', 'rovina', 'santuario', 'caverna')),
  distant_sign text not null default '',
  -- Solo per la mappa di prova: assegnazione fissa a un punto. Con la pesca sarà per campagna.
  test_point text unique
);
alter table public.landmarks enable row level security;
revoke all on public.landmarks from anon, authenticated;

insert into public.landmarks (test_point, category) values
  ('R', 'risveglio'), ('HUB', 'hub'),
  ('L1', 'rovina'), ('L2', 'caverna'), ('L3', 'santuario'), ('L4', 'caverna'),
  ('L5', 'rovina'), ('L6', 'santuario'), ('L7', 'caverna'), ('L8', 'rovina');

-- Segni dei punti della mappa: { "L1": "testo", ... }. Basta il codice della campagna, come per get_campaign.
create function public.get_map_signs(p_code text) returns json
language sql stable security definer set search_path = '' as $$
  select coalesce(json_object_agg(l.test_point, l.distant_sign), '{}'::json)
  from public.landmarks l
  where l.test_point is not null and l.distant_sign <> ''
    and exists (select 1 from public.campaigns where code = upper(trim(p_code)));
$$;
revoke execute on function public.get_map_signs(text) from public;
grant execute on function public.get_map_signs(text) to anon, authenticated;
