begin;

-- 1. Stitch semantics as data
alter table stitch_types
  add column consumes int,
  add column produces int,
  add column base_stitch_id uuid references stitch_types(id),
  add column uk_name text;

update stitch_types set consumes = 1, produces = 1 where abbreviation in ('sc','hdc','dc','sl st', 'tr','dtr','trtr','fpdc','bpdc','fptr','bptr');
update stitch_types set consumes = 1, produces = 2 where abbreviation = 'inc';
update stitch_types set consumes = 2, produces = 1 where abbreviation = 'dec';
update stitch_types set consumes = 0, produces = 1 where abbreviation = 'ch';
update stitch_types
  set base_stitch_id = (select id from stitch_types where abbreviation = 'sc')
  where abbreviation in ('inc','dec');

-- Fails on purpose if any stitch type was missed above
alter table stitch_types
  alter column consumes set not null,
  alter column produces set not null,
  add constraint stitch_types_consumes_check check (consumes >= 0),
  add constraint stitch_types_produces_check check (produces >= 0);

-- 2. Calibration table
create table stitch_calibration (
  id uuid primary key default gen_random_uuid(),
  stitch_type_id uuid not null references stitch_types(id),
  yarn_weight_category text not null,
  hook_size_mm numeric not null check (hook_size_mm > 0),
  yarn_per_stitch_mean numeric,   -- metres
  yarn_per_stitch_sd numeric,
  height_mm_mean numeric,
  height_mm_sd numeric,
  width_mm_mean numeric,
  width_mm_sd numeric,
  n_samples int not null default 0,
  source text not null default 'placeholder' check (source in ('measured','placeholder')),
  measured_on date,
  notes text,
  unique (stitch_type_id, yarn_weight_category, hook_size_mm),
  check (source = 'placeholder' or n_samples >= 1)
);

-- 3. Repeat groups
create table repeat_groups (
  id uuid primary key default gen_random_uuid(),
  round_id uuid not null references rounds(id) on delete cascade,
  repeat_count int not null check (repeat_count >= 1)
);
alter table stitch_blocks
  add column group_id uuid references repeat_groups(id) on delete cascade;

-- 4. Small additions
alter table patterns
  add column start_type text not null default 'magic_ring'
  check (start_type in ('magic_ring'));
alter table rounds
  add column declared_count int check (declared_count >= 0);

-- 5. Uniqueness (delete either line if 2.1 showed it already exists)
alter table rounds
  add constraint rounds_pattern_round_unique unique (pattern_id, round_number);
alter table stitch_blocks
  add constraint stitch_blocks_round_order_unique unique (round_id, sequence_order);

-- 6. Access rules
alter table stitch_calibration enable row level security;
create policy "signed-in users can read calibration" on stitch_calibration
  for select to authenticated using (true);

alter table repeat_groups enable row level security;
create policy "owners manage their groups" on repeat_groups
  for all to authenticated
  using (exists (
    select 1 from rounds r join patterns p on p.id = r.pattern_id
    where r.id = repeat_groups.round_id and p.user_id = auth.uid()))
  with check (exists (
    select 1 from rounds r join patterns p on p.id = r.pattern_id
    where r.id = repeat_groups.round_id and p.user_id = auth.uid()));

commit;