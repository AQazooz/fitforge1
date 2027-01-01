-- FitForge v2 Complete Feature Schema & Expanded Catalogs (Non-Destructive)

-- 1. Support user-created custom exercises alongside global catalog
alter table public.exercises
  add column if not exists created_by uuid references auth.users(id) on delete cascade;

create index if not exists idx_exercises_created_by on public.exercises (created_by);

drop policy if exists exercises_read_authenticated on public.exercises;
create policy exercises_read_authenticated
on public.exercises for select to authenticated
using (is_active = true and (created_by is null or created_by = (select auth.uid())));

drop policy if exists exercises_insert_own on public.exercises;
create policy exercises_insert_own
on public.exercises for insert to authenticated
with check (created_by = (select auth.uid()));

drop policy if exists exercises_update_own on public.exercises;
create policy exercises_update_own
on public.exercises for update to authenticated
using (created_by = (select auth.uid()))
with check (created_by = (select auth.uid()));

drop policy if exists exercises_delete_own on public.exercises;
create policy exercises_delete_own
on public.exercises for delete to authenticated
using (created_by = (select auth.uid()));

-- 2. Support set types (warmup/working/drop/failure), supersets, and session duration
alter table public.workout_log_sets
  add column if not exists set_type text not null default 'working',
  add column if not exists superset_group text;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'workout_log_sets_set_type_check'
  ) then
    alter table public.workout_log_sets
      add constraint workout_log_sets_set_type_check
      check (set_type in ('warmup', 'working', 'drop', 'failure'));
  end if;
end $$;

alter table public.workout_logs
  add column if not exists duration_seconds integer;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'workout_logs_duration_check'
  ) then
    alter table public.workout_logs
      add constraint workout_logs_duration_check
      check (duration_seconds is null or duration_seconds >= 0);
  end if;
end $$;

-- 3. Support custom user foods alongside expanded verified catalog
alter table public.food_catalog
  add column if not exists created_by uuid references auth.users(id) on delete cascade;

create index if not exists idx_food_catalog_created_by on public.food_catalog (created_by);

drop policy if exists food_catalog_select_authenticated on public.food_catalog;
create policy food_catalog_select_authenticated
on public.food_catalog for select to authenticated
using (is_active = true and (created_by is null or created_by = (select auth.uid())));

drop policy if exists food_catalog_insert_own on public.food_catalog;
create policy food_catalog_insert_own
on public.food_catalog for insert to authenticated
with check (created_by = (select auth.uid()));

drop policy if exists food_catalog_update_own on public.food_catalog;
create policy food_catalog_update_own
on public.food_catalog for update to authenticated
using (created_by = (select auth.uid()))
with check (created_by = (select auth.uid()));

drop policy if exists food_catalog_delete_own on public.food_catalog;
create policy food_catalog_delete_own
on public.food_catalog for delete to authenticated
using (created_by = (select auth.uid()));

-- 4. Track actual fiber per nutrition entry
alter table public.nutrition_logs
  add column if not exists fiber_g numeric(6,2) not null default 0;

do $$
begin
  if not exists (
    select 1 from pg_constraint where conname = 'nutrition_logs_fiber_check'
  ) then
    alter table public.nutrition_logs
      add constraint nutrition_logs_fiber_check
      check (fiber_g >= 0);
  end if;
end $$;

-- 5. Daily hydration (water_logs)
create table if not exists public.water_logs (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  logged_on date not null default current_date,
  amount_ml integer not null check (amount_ml > 0 and amount_ml <= 10000),
  created_at timestamptz not null default now()
);

create index if not exists idx_water_logs_user_date
on public.water_logs (user_id, logged_on desc);

alter table public.water_logs enable row level security;

drop policy if exists water_logs_select_own on public.water_logs;
create policy water_logs_select_own
on public.water_logs for select to authenticated
using ((select auth.uid()) = user_id);

drop policy if exists water_logs_insert_own on public.water_logs;
create policy water_logs_insert_own
on public.water_logs for insert to authenticated
with check ((select auth.uid()) = user_id);

drop policy if exists water_logs_delete_own on public.water_logs;
create policy water_logs_delete_own
on public.water_logs for delete to authenticated
using ((select auth.uid()) = user_id);

-- 6. Saved reusable meals / templates (saved_meals)
create table if not exists public.saved_meals (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  meal_type text not null default 'lunch',
  calories integer not null check (calories >= 0 and calories <= 10000),
  protein_g numeric(6,2) not null default 0 check (protein_g >= 0),
  carbs_g numeric(6,2) not null default 0 check (carbs_g >= 0),
  fat_g numeric(6,2) not null default 0 check (fat_g >= 0),
  fiber_g numeric(6,2) not null default 0 check (fiber_g >= 0),
  serving_size text not null default '1 meal',
  created_at timestamptz not null default now()
);

create index if not exists idx_saved_meals_user_created
on public.saved_meals (user_id, created_at desc);

alter table public.saved_meals enable row level security;

drop policy if exists saved_meals_select_own on public.saved_meals;
create policy saved_meals_select_own
on public.saved_meals for select to authenticated
using ((select auth.uid()) = user_id);

drop policy if exists saved_meals_insert_own on public.saved_meals;
create policy saved_meals_insert_own
on public.saved_meals for insert to authenticated
with check ((select auth.uid()) = user_id);

drop policy if exists saved_meals_delete_own on public.saved_meals;
create policy saved_meals_delete_own
on public.saved_meals for delete to authenticated
using ((select auth.uid()) = user_id);

-- 7. Expand exercise catalog (idempotent inserts)
insert into public.exercises (name, muscle_group, equipment, instructions)
select v.name, v.muscle_group, v.equipment, v.instructions
from (values
  ('Incline Dumbbell Press', 'chest', 'dumbbell', 'Set bench to 30 degrees, press dumbbells up with controlled 2s eccentric.'),
  ('Cable Chest Fly', 'chest', 'cable', 'Keep soft bend in elbows and squeeze chest cleanly across midline.'),
  ('Chest Dip', 'chest', 'bodyweight', 'Lean slightly forward and descend until upper arms are parallel.'),
  ('Push-Up', 'chest', 'bodyweight', 'Keep core braced and lower chest to floor with elbows at 45 degrees.'),
  ('Lat Pulldown', 'upper_back', 'cable', 'Pull bar to upper chest by driving elbows down toward ribs.'),
  ('Seated Cable Row', 'upper_back', 'cable', 'Keep chest tall, pull handle to lower ribs, and pause for 1 second.'),
  ('Single-Arm Dumbbell Row', 'upper_back', 'dumbbell', 'Brace torso on bench and row dumbbell smoothly toward hip.'),
  ('Pull-Up', 'upper_back', 'bodyweight', 'Start from dead hang and pull chin cleanly above the bar.'),
  ('Face Pull', 'shoulders', 'cable', 'Pull rope toward forehead with high elbows and external rotation.'),
  ('Dumbbell Lateral Raise', 'shoulders', 'dumbbell', 'Raise dumbbells to shoulder height leading gently with elbows.'),
  ('Overhead Barbell Press', 'shoulders', 'barbell', 'Brace glutes and core; press bar vertically overhead to lockout.'),
  ('Rear Delt Cable Fly', 'shoulders', 'cable', 'Pull cables horizontally backward while keeping torso steady.'),
  ('Leg Press', 'legs', 'machine', 'Control descent to 90 degrees knee flexion without lifting lower back.'),
  ('Bulgarian Split Squat', 'legs', 'dumbbell', 'Lower back knee toward floor while driving through front midfoot.'),
  ('Romanian Deadlift', 'hamstrings', 'barbell', 'Hinge hips back with soft knees until deep hamstring stretch.'),
  ('Lying Leg Curl', 'hamstrings', 'machine', 'Curl pad smoothly while keeping hips pressed into the bench.'),
  ('Leg Extension', 'quadriceps', 'machine', 'Extend knees smoothly and pause briefly at peak contraction.'),
  ('Hip Thrust', 'glutes', 'barbell', 'Drive hips to full extension with ribs tucked and chin down.'),
  ('Standing Calf Raise', 'calves', 'machine', 'Pause 2 seconds in full stretch at the bottom of every rep.'),
  ('Barbell Bicep Curl', 'arms', 'barbell', 'Keep upper arms pinned at sides and curl without swinging torso.'),
  ('Incline Dumbbell Curl', 'arms', 'dumbbell', 'Allow full stretch at bottom and curl with controlled tempo.'),
  ('Hammer Curl', 'arms', 'dumbbell', 'Neutral grip curl targeting brachialis and forearms.'),
  ('Tricep Rope Pushdown', 'arms', 'cable', 'Keep elbows tucked to sides and spread rope apart at lockout.'),
  ('Overhead Cable Tricep Extension', 'arms', 'cable', 'Step forward slightly and extend elbows cleanly overhead.'),
  ('Hanging Leg Raise', 'core', 'bodyweight', 'Curl pelvis upward toward ribs while minimizing swing.'),
  ('Cable Woodchopper', 'core', 'cable', 'Rotate through torso with locked arms and braced abs.'),
  ('Weighted Plank', 'core', 'bodyweight', 'Keep neutral spine and glutes tight for timed holds.')
) as v(name, muscle_group, equipment, instructions)
where not exists (
  select 1 from public.exercises e where lower(e.name) = lower(v.name) and e.created_by is null
);

-- 8. Expand food catalog with Middle Eastern / Saudi & fitness staples (idempotent inserts)
insert into public.food_catalog (name, category, serving_size, calories, protein_g, carbs_g, fat_g, fiber_g)
select v.name, v.category, v.serving_size, v.calories, v.protein_g, v.carbs_g, v.fat_g, v.fiber_g
from (values
  ('Chicken Kabsa (Homemade)', 'meals', '250 g', 395, 29, 44, 11, 2.5),
  ('Grilled Hammour Fillet', 'protein', '150 g', 180, 34, 0, 4.5, 0),
  ('Laban Low Fat', 'dairy', '250 ml', 105, 8, 12, 2.5, 0),
  ('Medjool Dates (3 pcs)', 'fruit', '72 g', 200, 1.3, 54, 0.1, 4.8),
  ('Fava Beans (Ful Medames)', 'legumes', '150 g', 165, 11, 27, 1.2, 7.5),
  ('Hummus Classic', 'legumes', '60 g', 110, 4.5, 9, 6.2, 3.2),
  ('Halloumi Light', 'dairy', '60 g', 160, 14, 1.5, 11, 0),
  ('Labneh Light', 'dairy', '100 g', 115, 9, 5, 6.5, 0),
  ('Lean Beef Steak (Sirloin)', 'protein', '150 g', 270, 39, 0, 12, 0),
  ('Turkey Breast Slices', 'protein', '100 g', 110, 23, 1, 1.5, 0),
  ('Canned Tuna in Water', 'protein', '120 g', 130, 28, 0, 1.2, 0),
  ('Whey Protein Isolate', 'supplements', '30 g', 115, 27, 1, 0.5, 0),
  ('Sweet Potato Baked', 'carbs', '150 g', 135, 3, 31, 0.2, 4.5),
  ('Whole Wheat Pita Bread', 'carbs', '60 g', 160, 6, 31, 1.5, 4.2),
  ('Basmati White Rice (Cooked)', 'carbs', '150 g', 195, 4.2, 43, 0.4, 0.6),
  ('Extra Virgin Olive Oil', 'fats', '15 ml', 120, 0, 0, 14, 0),
  ('Raw Almonds', 'fats', '28 g', 164, 6, 6, 14, 3.5),
  ('Hass Avocado', 'fats', '100 g', 160, 2, 8.5, 14.7, 6.7),
  ('Fresh Mango', 'fruit', '150 g', 90, 1.2, 22.5, 0.6, 2.4),
  ('Mixed Berries', 'fruit', '120 g', 60, 1.1, 14, 0.4, 4.0)
) as v(name, category, serving_size, calories, protein_g, carbs_g, fat_g, fiber_g)
where not exists (
  select 1 from public.food_catalog f where lower(f.name) = lower(v.name) and f.created_by is null
);
