-- Nahva — per-interval splits from intervals.icu (GET /activity/{id}/intervals).
--
-- One row per interval, so splits can be queried ACROSS sessions (e.g. threshold
-- power trend). activities.intervals (jsonb) is still written in parallel from the
-- same fetch, for the front-end; this table is the queryable copy.
--
-- What the rows are: intervals.icu returns manual laps OR its own auto-detected
-- efforts from the power/HR trace. On an unstructured Zwift ride with nothing
-- detected it returns ONE segment spanning the whole ride — flagged
-- whole_activity so trend queries can exclude it.
--
-- Field names confirmed against a live payload (activity i217812826), not docs.

create table if not exists public.activity_intervals (
  activity_id     text not null references public.activities(id) on delete cascade,
  n               smallint not null,          -- 1-based, intervals.icu order
  type            text,                       -- 'WORK' | 'RECOVERY'
  label           text,                       -- null on auto-detected efforts
  group_id        text,                       -- ties repeats together, e.g. '488s@207w95rpm'
  start_s         integer,                    -- offset into the activity (start_time)
  duration_s      integer,                    -- moving_time
  elapsed_s       integer,                    -- elapsed_time
  distance_m      numeric,                    -- METRES
  avg_power       numeric,                    -- average_watts
  max_power       numeric,                    -- max_watts
  np_power        numeric,                    -- weighted_average_watts
  avg_hr          integer,
  max_hr          integer,
  avg_cadence     numeric,
  pace_s_per_km   numeric,                    -- derived from average_speed (m/s)
  intensity       numeric,                    -- 0..1 fraction of FTP (API gives a percentage)
  zone            smallint,
  whole_activity  boolean not null,           -- one segment spanning >=90% of the activity
  raw             jsonb,                      -- full interval payload (~84 fields)

  created_at      timestamptz not null default now(),
  primary key (activity_id, n)
);

comment on table public.activity_intervals is
  'Per-interval splits from intervals.icu. Replaced per activity on every sync. Exclude whole_activity rows from trend queries.';
comment on column public.activity_intervals.intensity is
  'Fraction of FTP (0.81 = 81%). intervals.icu returns a percentage; the sync divides by 100.';

create index if not exists activity_intervals_type_intensity_idx
  on public.activity_intervals (type, intensity);

alter table public.activity_intervals enable row level security;

drop policy if exists activity_intervals_read on public.activity_intervals;
create policy activity_intervals_read on public.activity_intervals
  for select to anon, authenticated using (true);
