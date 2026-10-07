-- StitchLogic: initial schema (Section 4.1 conceptual data model)
-- Ordered hierarchy: patterns -> rounds -> stitch_blocks -> stitch_types (lookup)
-- Run via: supabase db push  (or paste into the Supabase SQL editor)

create extension if not exists "pgcrypto"; -- for gen_random_uuid()

-- Lookup table: fixed stitch vocabulary (Objective 2), not hardcoded in app code
create table stitch_types (
  id uuid primary key default gen_random_uuid(),
  abbreviation text not null unique,       -- e.g. 'sc', 'dc', 'inc', 'dec'
  name text not null,                      -- e.g. 'Single Crochet'
  height_factor numeric not null,          -- relative row height, used for dimension estimate
  yarn_consumption_factor numeric not null -- relative yards used, baseline worsted weight
);

create table patterns (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  hook_size_mm numeric,
  yarn_weight_category text, -- e.g. 'worsted', 'dk', 'bulky'
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table rounds (
  id uuid primary key default gen_random_uuid(),
  pattern_id uuid not null references patterns(id) on delete cascade,
  round_number int not null,
  join_type text, -- e.g. 'joined', 'spiral', null
  unique (pattern_id, round_number)
);

create table stitch_blocks (
  id uuid primary key default gen_random_uuid(),
  round_id uuid not null references rounds(id) on delete cascade,
  stitch_type_id uuid not null references stitch_types(id),
  repeat_count int not null check (repeat_count > 0),
  sequence_order int not null,
  unique (round_id, sequence_order)
);

create table showcase_posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  pattern_id uuid references patterns(id) on delete set null, -- nullable per spec
  image_url text not null,
  caption text,
  created_at timestamptz not null default now()
);

-- Helpful indexes for the ordered-aggregation queries the calculator relies on
create index idx_rounds_pattern on rounds(pattern_id, round_number);
create index idx_blocks_round on stitch_blocks(round_id, sequence_order);
create index idx_showcase_user on showcase_posts(user_id);

-- Row Level Security: per-user data persistence (Objective 4)
alter table patterns enable row level security;
alter table rounds enable row level security;
alter table stitch_blocks enable row level security;
alter table showcase_posts enable row level security;

-- patterns: owner-only access
create policy "patterns_select_own" on patterns for select using (auth.uid() = user_id);
create policy "patterns_insert_own" on patterns for insert with check (auth.uid() = user_id);
create policy "patterns_update_own" on patterns for update using (auth.uid() = user_id);
create policy "patterns_delete_own" on patterns for delete using (auth.uid() = user_id);

-- rounds: access follows the parent pattern's owner
create policy "rounds_all_own" on rounds for all using (
  exists (select 1 from patterns p where p.id = rounds.pattern_id and p.user_id = auth.uid())
);

-- stitch_blocks: access follows the parent round's (and pattern's) owner
create policy "blocks_all_own" on stitch_blocks for all using (
  exists (
    select 1 from rounds r
    join patterns p on p.id = r.pattern_id
    where r.id = stitch_blocks.round_id and p.user_id = auth.uid()
  )
);

-- showcase_posts: owner can manage their own; everyone (incl. anon) can view,
-- since this is a public showcase gallery (Objective 4)
create policy "showcase_select_public" on showcase_posts for select using (true);
create policy "showcase_insert_own" on showcase_posts for insert with check (auth.uid() = user_id);
create policy "showcase_update_own" on showcase_posts for update using (auth.uid() = user_id);
create policy "showcase_delete_own" on showcase_posts for delete using (auth.uid() = user_id);

-- stitch_types is a shared lookup table: everyone can read, no one writes via the app
alter table stitch_types enable row level security;
create policy "stitch_types_select_all" on stitch_types for select using (true);
