-- Struttura dei landmark (GAME_DESIGN.md, sezioni 6, 7, 12, 13). Solo struttura:
-- i contenuti si scrivono nel database, mai nei file (il repository è pubblico).
-- Tutte le tabelle sono chiuse all'app: le letture arriveranno con funzioni dedicate.

-- ── Contenuti ──
create table public.landmark_categories (id text primary key, name text not null);
insert into public.landmark_categories (id, name)
  select distinct category, initcap(category) from public.landmarks;

create table public.roots (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  kind text not null check (kind in ('cultura', 'rivelazione'))
);

alter table public.landmarks
  drop constraint landmarks_category_check,
  add constraint landmarks_category_fkey foreign key (category) references public.landmark_categories (id),
  add column name text not null default '',
  add column depth smallint check (depth between 1 and 3),
  add column root_id uuid references public.roots (id),
  add column description text not null default '',
  add column tension text not null default '',
  add column challenge_points smallint check (challenge_points > 0);

create table public.landmark_areas (
  id uuid primary key default gen_random_uuid(),
  landmark_id uuid not null references public.landmarks (id) on delete cascade,
  position smallint not null check (position between 1 and 5), -- l'ultima si apre a PS esauriti
  body text not null default '',
  unique (landmark_id, position),
  unique (id, landmark_id)
);

-- Senza landmark = mossa base (uguale per tutti); con landmark = mossa speciale.
create table public.moves (
  id uuid primary key default gen_random_uuid(),
  landmark_id uuid references public.landmarks (id) on delete cascade,
  position smallint not null default 1,
  body text not null default '',
  cost smallint not null default 1 check (cost >= 0),
  unlock_percent smallint check (unlock_percent between 0 and 100),
  check ((landmark_id is null) = (unlock_percent is null))
);

create table public.landmark_table_entries (
  id uuid primary key default gen_random_uuid(),
  landmark_id uuid not null references public.landmarks (id) on delete cascade,
  kind text not null check (kind in ('incontri', 'ritrovamenti')),
  position smallint not null default 1,
  body text not null default ''
);

create table public.loot (
  id uuid primary key default gen_random_uuid(),
  body text not null default '',
  type text not null check (type in ('comune', 'reliquia', 'chiave')),
  rank smallint, -- nascosto a narratore e giocatori
  landmark_id uuid references public.landmarks (id), -- vuoto = pescato a caso
  area_id uuid,
  check (area_id is null or landmark_id is not null),
  foreign key (area_id, landmark_id) references public.landmark_areas (id, landmark_id)
);
create table public.loot_roots (
  loot_id uuid not null references public.loot (id) on delete cascade,
  root_id uuid not null references public.roots (id),
  primary key (loot_id, root_id)
);

create table public.map_slots (id text primary key);
create table public.slot_categories (
  slot_id text not null references public.map_slots (id) on delete cascade,
  category_id text not null references public.landmark_categories (id),
  primary key (slot_id, category_id)
);
insert into public.map_slots (id) select test_point from public.landmarks where test_point is not null;
insert into public.slot_categories (slot_id, category_id)
  select test_point, category from public.landmarks where test_point is not null;

-- ── Stato di ogni campagna ──
alter table public.participants add constraint participants_id_campaign_key unique (id, campaign_id);

-- Nessuna riga = punto nascosto.
create table public.campaign_points (
  campaign_id uuid not null references public.campaigns (id) on delete cascade,
  slot_id text not null references public.map_slots (id),
  status text not null default 'visibile' check (status in ('visibile', 'raggiunto', 'esplorato')),
  landmark_id uuid references public.landmarks (id), -- pescato; le ripetizioni le evita la pesca
  narrator_id uuid,
  ps_total smallint check (ps_total >= 0), -- copiato alla pesca
  ps_left smallint check (ps_left >= 0),
  primary key (campaign_id, slot_id),
  check (ps_left <= ps_total),
  foreign key (narrator_id, campaign_id) references public.participants (id, campaign_id)
    on delete set null (narrator_id)
);

create table public.campaign_areas (
  campaign_id uuid not null,
  slot_id text not null,
  area_id uuid not null references public.landmark_areas (id),
  opened_at timestamptz not null default now(),
  primary key (campaign_id, slot_id, area_id),
  foreign key (campaign_id, slot_id) references public.campaign_points on delete cascade
);

create table public.campaign_rolls (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null,
  slot_id text not null,
  entry_id uuid not null references public.landmark_table_entries (id),
  rolled_at timestamptz not null default now(),
  foreign key (campaign_id, slot_id) references public.campaign_points on delete cascade
);

create table public.campaign_loot (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.campaigns (id) on delete cascade,
  loot_id uuid not null references public.loot (id),
  slot_id text,
  area_id uuid references public.landmark_areas (id),
  holder_id uuid,
  found_at timestamptz not null default now(),
  foreign key (campaign_id, slot_id) references public.campaign_points on delete cascade,
  foreign key (holder_id, campaign_id) references public.participants (id, campaign_id)
    on delete set null (holder_id)
);

do $$
declare t text;
begin
  foreach t in array array['landmark_categories', 'roots', 'landmark_areas', 'moves', 'landmark_table_entries',
    'loot', 'loot_roots', 'map_slots', 'slot_categories', 'campaign_points', 'campaign_areas', 'campaign_rolls', 'campaign_loot']
  loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;
