-- Heart rate, temperature and blood oxygen join blood pressure, sugar and
-- weight as numbers a patient can log, and the patient card shows the
-- latest of each to the patient's own doctor or pharmacy.
--
--   pulse:       beats a minute
--   temperature: degrees Celsius
--   oxygen:      % saturation (SpO2), from a finger pulse oximeter

------------------------------------------------------------------
-- 1. The new kinds, each within what a body (and a home device) can read.
--    The app asks for narrower ranges; these only keep out nonsense.
------------------------------------------------------------------
alter table public.health_readings drop constraint if exists health_readings_kind_check;
alter table public.health_readings add constraint health_readings_kind_check
  check (kind in ('bp', 'sugar', 'weight', 'pulse', 'temperature', 'oxygen'));

alter table public.health_readings drop constraint if exists health_readings_range_check;
alter table public.health_readings add constraint health_readings_range_check
  check (case kind
           when 'pulse' then value between 20 and 300
           when 'temperature' then value between 25 and 46
           when 'oxygen' then value between 50 and 100
           else true
         end);

------------------------------------------------------------------
-- 2. The patient card with the latest of every kind. Its columns change,
--    so the three functions are dropped and made again (in this one
--    transaction), with the same checks as before and the same privileges.
------------------------------------------------------------------
drop function if exists public.patient_card(uuid);
drop function if exists public.patient_card_by_code(text);
drop function if exists public._patient_card_row(uuid, uuid);

create function public._patient_card_row(p_patient uuid, p_viewer uuid)
returns table (
  user_id uuid, name text, avatar_url text, age integer, gender text,
  blood_group text, allergies text, chronic_conditions text,
  current_medications text, member_since timestamptz,
  visits_with_me bigint, orders_with_me bigint,
  bp_sys numeric, bp_dia numeric, bp_at timestamptz,
  sugar numeric, sugar_at timestamptz,
  weight numeric, weight_at timestamptz,
  pulse numeric, pulse_at timestamptz,
  temperature numeric, temperature_at timestamptz,
  oxygen numeric, oxygen_at timestamptz
) language sql stable security definer set search_path = public as $$
  select pp.user_id, pp.name, u.avatar_url,
         case when pp.date_of_birth is null then null
              else extract(year from age(pp.date_of_birth))::integer end,
         pp.gender, pp.blood_group, pp.allergies, pp.chronic_conditions,
         pp.current_medications, u.created_at,
         (select count(*) from public.consultations c
          where c.patient_id = p_patient and c.doctor_id = p_viewer
            and c.status = 'completed'),
         (select count(*) from public.orders o
          where o.patient_id = p_patient and o.chemist_id = p_viewer
            and o.status <> 'refunded'),
         bp.value, bp.value2, bp.taken_at,
         sg.value, sg.taken_at,
         wt.value, wt.taken_at,
         pl.value, pl.taken_at,
         tp.value, tp.taken_at,
         ox.value, ox.taken_at
  from public.patient_profiles pp
  join public.users u on u.id = pp.user_id
  left join lateral (select value, value2, taken_at from public.health_readings
                     where patient_id = p_patient and kind = 'bp'
                     order by taken_at desc limit 1) bp on true
  left join lateral (select value, taken_at from public.health_readings
                     where patient_id = p_patient and kind = 'sugar'
                     order by taken_at desc limit 1) sg on true
  left join lateral (select value, taken_at from public.health_readings
                     where patient_id = p_patient and kind = 'weight'
                     order by taken_at desc limit 1) wt on true
  left join lateral (select value, taken_at from public.health_readings
                     where patient_id = p_patient and kind = 'pulse'
                     order by taken_at desc limit 1) pl on true
  left join lateral (select value, taken_at from public.health_readings
                     where patient_id = p_patient and kind = 'temperature'
                     order by taken_at desc limit 1) tp on true
  left join lateral (select value, taken_at from public.health_readings
                     where patient_id = p_patient and kind = 'oxygen'
                     order by taken_at desc limit 1) ox on true
  where pp.user_id = p_patient;
$$;

create function public.patient_card(p_patient uuid)
returns table (
  user_id uuid, name text, avatar_url text, age integer, gender text,
  blood_group text, allergies text, chronic_conditions text,
  current_medications text, member_since timestamptz,
  visits_with_me bigint, orders_with_me bigint,
  bp_sys numeric, bp_dia numeric, bp_at timestamptz,
  sugar numeric, sugar_at timestamptz,
  weight numeric, weight_at timestamptz,
  pulse numeric, pulse_at timestamptz,
  temperature numeric, temperature_at timestamptz,
  oxygen numeric, oxygen_at timestamptz
) language plpgsql stable security definer set search_path = public as $$
declare
  v_me uuid := auth.uid();
begin
  if v_me is null or not (
       exists (select 1 from public.consultations c
               where c.patient_id = p_patient and c.doctor_id = v_me)
    or exists (select 1 from public.orders o
               where o.patient_id = p_patient and o.chemist_id = v_me)
    or public.current_role_is('admin')
  ) then
    raise exception 'not_your_patient';
  end if;
  return query select * from public._patient_card_row(p_patient, v_me);
end $$;

create function public.patient_card_by_code(p_code text)
returns table (
  user_id uuid, name text, avatar_url text, age integer, gender text,
  blood_group text, allergies text, chronic_conditions text,
  current_medications text, member_since timestamptz,
  visits_with_me bigint, orders_with_me bigint,
  bp_sys numeric, bp_dia numeric, bp_at timestamptz,
  sugar numeric, sugar_at timestamptz,
  weight numeric, weight_at timestamptz,
  pulse numeric, pulse_at timestamptz,
  temperature numeric, temperature_at timestamptz,
  oxygen numeric, oxygen_at timestamptz
) language plpgsql security definer set search_path = public as $$
declare
  v_me uuid := auth.uid();
  v_patient uuid;
  v_who text;
begin
  if v_me is null or not (
       exists (select 1 from public.doctor_profiles d where d.user_id = v_me and d.license_verified)
    or exists (select 1 from public.chemist_profiles c where c.user_id = v_me and c.verified)
  ) then
    raise exception 'verified_professionals_only';
  end if;
  select s.patient_id into v_patient from public.patient_share_codes s
  where s.code = upper(btrim(p_code)) and s.expires_at > now();
  if v_patient is null then raise exception 'card_code_expired'; end if;

  select coalesce(
    (select nullif(dp.name, '') from public.doctor_profiles dp where dp.user_id = v_me),
    (select nullif(cp.business_name, '') from public.chemist_profiles cp where cp.user_id = v_me),
    'A GoDoctor professional') into v_who;
  perform public.notify(v_patient, 'card_viewed', 'Your health card was opened',
    v_who || ' opened your GoDoctor health card.', '{}'::jsonb);

  return query select * from public._patient_card_row(v_patient, v_me);
end $$;

------------------------------------------------------------------
-- 3. Privileges, as before: the row builder is internal; the two cards are
--    for signed-in users (each checks who is asking).
------------------------------------------------------------------
revoke all on function public._patient_card_row(uuid, uuid) from public, anon, authenticated;
revoke all on function
  public.patient_card(uuid),
  public.patient_card_by_code(text)
from public, anon;
grant execute on function
  public.patient_card(uuid),
  public.patient_card_by_code(text)
to authenticated;

notify pgrst, 'reload schema';
