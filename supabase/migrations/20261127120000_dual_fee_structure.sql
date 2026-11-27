-- Dual fee structure. Apply after 20261120190000_client_rls.sql.
-- Safe to re-run. Does not reset a row an admin has already changed.
--
-- booking_fee_per_seat_zmw is Zambian kwacha added per seat on top of the
-- operator fare. operator_commission_rate is a fraction of that fare from
-- 0 to 1 (0.1000 = 10%). It is not a percent. Commission stays off until
-- operator_commission_enabled is true.
--
-- Each booking stores the breakdown. Later edits to fee_settings do not
-- rewrite those columns. NULL means a legacy booking: fare is
-- bus_price * passenger count, booking fee and commission and platform fee
-- are 0, and the operator payout and total equal the fare.

create table if not exists public.fee_settings (
  singleton boolean primary key default true,
  booking_fee_per_seat_zmw numeric(12, 2) not null default 20,
  operator_commission_enabled boolean not null default false,
  operator_commission_rate numeric(5, 4) not null default 0,
  updated_at timestamptz not null default now(),
  constraint fee_settings_singleton check (singleton),
  constraint fee_settings_booking_fee_per_seat_zmw_non_negative
    check (booking_fee_per_seat_zmw >= 0),
  constraint fee_settings_operator_commission_rate_fraction_chk
    check (operator_commission_rate >= 0 and operator_commission_rate <= 1)
);

comment on table public.fee_settings is
  'Single live row of passenger booking fee and operator commission.';
comment on column public.fee_settings.booking_fee_per_seat_zmw is
  'ZMW charged per seat on top of the operator fare.';
comment on column public.fee_settings.operator_commission_rate is
  'Fraction of fare_subtotal, from 0 to 1 inclusive. 0.1000 means 10 percent of the fare. Not a percent.';

alter table public.fee_settings enable row level security;

revoke all on table public.fee_settings from public, anon, authenticated, service_role;
grant select on table public.fee_settings to anon, authenticated, service_role;
grant update (
  booking_fee_per_seat_zmw,
  operator_commission_enabled,
  operator_commission_rate,
  updated_at
) on table public.fee_settings to authenticated;

drop policy if exists fee_settings_read on public.fee_settings;
create policy fee_settings_read
  on public.fee_settings
  for select
  to anon, authenticated
  using (true);

drop policy if exists fee_settings_admin_update on public.fee_settings;
create policy fee_settings_admin_update
  on public.fee_settings
  for update
  to authenticated
  using ((select public.is_admin()))
  with check ((select public.is_admin()));

insert into public.fee_settings (
  singleton,
  booking_fee_per_seat_zmw,
  operator_commission_enabled,
  operator_commission_rate
) values (true, 20, false, 0)
on conflict (singleton) do nothing;

create or replace function public.set_fee_settings_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

revoke all on function public.set_fee_settings_updated_at() from public, anon, authenticated;

drop trigger if exists set_fee_settings_updated_at on public.fee_settings;
create trigger set_fee_settings_updated_at
  before update on public.fee_settings
  for each row execute function public.set_fee_settings_updated_at();

create or replace function public.set_fee_settings(
  _booking_fee_per_seat_zmw numeric,
  _operator_commission_enabled boolean,
  _operator_commission_rate numeric
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  _row public.fee_settings%rowtype;
begin
  if not public.is_admin() then
    raise exception 'Forbidden: admin only';
  end if;
  if _booking_fee_per_seat_zmw is null or _booking_fee_per_seat_zmw < 0 then
    raise exception 'Booking fee must be zero or more ZMW';
  end if;
  if _operator_commission_rate is null
     or _operator_commission_rate < 0
     or _operator_commission_rate > 1 then
    raise exception 'operator_commission_rate must be a fraction from 0 to 1';
  end if;

  update public.fee_settings
     set booking_fee_per_seat_zmw = round(_booking_fee_per_seat_zmw, 2),
         operator_commission_enabled = coalesce(_operator_commission_enabled, false),
         operator_commission_rate = round(_operator_commission_rate, 4)
   where singleton
   returning * into _row;

  if not found then
    insert into public.fee_settings (
      singleton,
      booking_fee_per_seat_zmw,
      operator_commission_enabled,
      operator_commission_rate
    ) values (
      true,
      round(_booking_fee_per_seat_zmw, 2),
      coalesce(_operator_commission_enabled, false),
      round(_operator_commission_rate, 4)
    )
    returning * into _row;
  end if;

  return jsonb_build_object(
    'booking_fee_per_seat_zmw', _row.booking_fee_per_seat_zmw,
    'operator_commission_enabled', _row.operator_commission_enabled,
    'operator_commission_rate', _row.operator_commission_rate,
    'updated_at', _row.updated_at
  );
end;
$$;

revoke all on function public.set_fee_settings(numeric, boolean, numeric) from public, anon;
grant execute on function public.set_fee_settings(numeric, boolean, numeric) to authenticated;

-- Reads the live row. create_booking calls this while it is already definer.
create or replace function public.snapshot_booking_fees(
  _price numeric,
  _passenger_count integer
)
returns table (
  fare_subtotal numeric(12, 2),
  booking_fee numeric(12, 2),
  total_amount numeric(12, 2),
  operator_commission numeric(12, 2),
  operator_payout numeric(12, 2),
  platform_fee numeric(12, 2)
)
language plpgsql
stable
set search_path = public
as $$
declare
  _fee_per_seat numeric(12, 2);
  _commission_on boolean;
  _commission_rate numeric(5, 4);
  _count integer := greatest(coalesce(_passenger_count, 1), 1);
  _fare numeric(12, 2);
  _fee numeric(12, 2);
  _commission numeric(12, 2);
begin
  if coalesce(_price, 0) < 0 then
    raise exception 'Fare cannot be negative';
  end if;

  select s.booking_fee_per_seat_zmw,
         s.operator_commission_enabled,
         s.operator_commission_rate
    into _fee_per_seat, _commission_on, _commission_rate
  from public.fee_settings s
  where s.singleton;

  if not found then
    _fee_per_seat := 20;
    _commission_on := false;
    _commission_rate := 0;
  end if;

  _fare := round(coalesce(_price, 0) * _count, 2);
  _fee := round(_fee_per_seat * _count, 2);
  _commission := case
    when coalesce(_commission_on, false) then round(_fare * _commission_rate, 2)
    else 0
  end;

  return query
  select _fare::numeric(12, 2),
         _fee::numeric(12, 2),
         (_fare + _fee)::numeric(12, 2),
         _commission::numeric(12, 2),
         (_fare - _commission)::numeric(12, 2),
         (_fee + _commission)::numeric(12, 2);
end;
$$;

revoke all on function public.snapshot_booking_fees(numeric, integer) from public;
grant execute on function public.snapshot_booking_fees(numeric, integer) to anon, authenticated;

alter table public.bookings
  add column if not exists fare_subtotal numeric(12, 2),
  add column if not exists booking_fee numeric(12, 2),
  add column if not exists total_amount numeric(12, 2),
  add column if not exists operator_commission numeric(12, 2),
  add column if not exists operator_payout numeric(12, 2),
  add column if not exists platform_fee numeric(12, 2);

comment on column public.bookings.fare_subtotal is
  'Operator fare for this booking: bus_price times seats, frozen at booking time.';
comment on column public.bookings.booking_fee is
  'Passenger booking fee frozen at booking time. NULL on legacy rows.';
comment on column public.bookings.total_amount is
  'Amount charged to the passenger: fare_subtotal + booking_fee.';
comment on column public.bookings.operator_commission is
  'Fraction of fare_subtotal kept by VOYA when commission was enabled. 0 when it was off.';
comment on column public.bookings.operator_payout is
  'fare_subtotal minus operator_commission.';
comment on column public.bookings.platform_fee is
  'booking_fee plus operator_commission. VOYA covers the payment provider fee from this amount.';

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'bookings_fare_subtotal_non_negative'
      and conrelid = 'public.bookings'::regclass
  ) then
    alter table public.bookings
      add constraint bookings_fare_subtotal_non_negative
      check (fare_subtotal is null or fare_subtotal >= 0);
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'bookings_booking_fee_non_negative'
      and conrelid = 'public.bookings'::regclass
  ) then
    alter table public.bookings
      add constraint bookings_booking_fee_non_negative
      check (booking_fee is null or booking_fee >= 0);
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'bookings_total_amount_non_negative'
      and conrelid = 'public.bookings'::regclass
  ) then
    alter table public.bookings
      add constraint bookings_total_amount_non_negative
      check (total_amount is null or total_amount >= 0);
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'bookings_operator_commission_non_negative'
      and conrelid = 'public.bookings'::regclass
  ) then
    alter table public.bookings
      add constraint bookings_operator_commission_non_negative
      check (operator_commission is null or operator_commission >= 0);
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'bookings_operator_payout_non_negative'
      and conrelid = 'public.bookings'::regclass
  ) then
    alter table public.bookings
      add constraint bookings_operator_payout_non_negative
      check (operator_payout is null or operator_payout >= 0);
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'bookings_platform_fee_non_negative'
      and conrelid = 'public.bookings'::regclass
  ) then
    alter table public.bookings
      add constraint bookings_platform_fee_non_negative
      check (platform_fee is null or platform_fee >= 0);
  end if;
  if not exists (
    select 1 from pg_constraint
    where conname = 'bookings_fee_snapshot_consistent'
      and conrelid = 'public.bookings'::regclass
  ) then
    alter table public.bookings
      add constraint bookings_fee_snapshot_consistent
      check (
        (
          fare_subtotal is null
          and booking_fee is null
          and total_amount is null
          and operator_commission is null
          and operator_payout is null
          and platform_fee is null
        )
        or (
          fare_subtotal is not null
          and booking_fee is not null
          and total_amount is not null
          and operator_commission is not null
          and operator_payout is not null
          and platform_fee is not null
          and total_amount = fare_subtotal + booking_fee
          and operator_payout = fare_subtotal - operator_commission
          and platform_fee = booking_fee + operator_commission
          and operator_commission <= fare_subtotal
        )
      );
  end if;
end $$;

-- Legacy rows leave the snapshot columns null. Stats use this fare.
create or replace function public.booking_fare_subtotal(
  _fare_subtotal numeric,
  _bus_price numeric,
  _passengers jsonb
)
returns numeric
language sql
immutable
set search_path = public
as $$
  select coalesce(
    _fare_subtotal,
    round(
      coalesce(_bus_price, 0) * case
        when jsonb_typeof(_passengers) = 'array'
             and jsonb_array_length(_passengers) > 0
        then jsonb_array_length(_passengers)
        else 1
      end,
      2
    )
  );
$$;

revoke all on function public.booking_fare_subtotal(numeric, numeric, jsonb)
  from public, anon, authenticated;

create or replace function public.create_booking(
  _schedule_id uuid,
  _travel_date date,
  _passengers jsonb,
  _payment_provider text,
  _payment_phone text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  _uid uuid := (select auth.uid());
  _sched public.bus_schedules%rowtype;
  _op_name text;
  _count int;
  _seats text[];
  _taken text[];
  _clash text[];
  _primary jsonb;
  _provider text;
  _status text;
  _ref text;
  _booking public.bookings%rowtype;
  _seat text;
  _i int;
  _fare numeric(12, 2);
  _fee numeric(12, 2);
  _total numeric(12, 2);
  _commission numeric(12, 2);
  _payout numeric(12, 2);
  _platform numeric(12, 2);
begin
  if _uid is null then
    raise exception 'You must be signed in to book';
  end if;
  if _travel_date is null then
    raise exception 'A travel date is required';
  end if;
  if _passengers is null
     or jsonb_typeof(_passengers) <> 'array'
     or jsonb_array_length(_passengers) = 0 then
    raise exception 'At least one passenger is required';
  end if;

  _count := jsonb_array_length(_passengers);
  if _count > 5 then
    raise exception 'At most 5 passengers per booking';
  end if;

  _provider := public.normalize_payment_provider(_payment_provider);
  if _provider <> 'cash' and length(btrim(coalesce(_payment_phone, ''))) < 9 then
    raise exception 'A mobile money phone number is required';
  end if;

  perform public.expire_stale_holds();

  select * into _sched
  from public.bus_schedules
  where id = _schedule_id
  for update;

  if not found then
    raise exception 'That bus is no longer listed';
  end if;
  if not _sched.is_active then
    raise exception 'That bus is no longer available for booking';
  end if;
  if not exists (
    select 1 from public.operators o
    where o.id = _sched.operator_id and o.is_active
  ) then
    raise exception 'That operator is not accepting bookings';
  end if;

  select array_agg(distinct upper(trim(coalesce(p->>'seatNumber', p->>'seat_number', ''))))
    into _seats
  from jsonb_array_elements(_passengers) p
  where coalesce(trim(coalesce(p->>'seatNumber', p->>'seat_number', '')), '') <> '';

  if _seats is null or array_length(_seats, 1) is distinct from _count then
    raise exception 'Each passenger needs their own seat';
  end if;

  select coalesce(array_agg(s), '{}') into _taken
  from public.booked_seats(_schedule_id, _travel_date) s;

  select array_agg(s) into _clash
  from unnest(_seats) s
  where s = any(_taken);

  if _clash is not null then
    raise exception 'Seat % has just been taken, please pick another',
      array_to_string(_clash, ', ');
  end if;

  select o.name into _op_name
  from public.operators o
  where o.id = _sched.operator_id;

  _primary := _passengers->0;
  _status := case when _provider = 'cash' then 'Confirmed' else 'Pending Payment' end;

  select f.fare_subtotal, f.booking_fee, f.total_amount,
         f.operator_commission, f.operator_payout, f.platform_fee
    into _fare, _fee, _total, _commission, _payout, _platform
  from public.snapshot_booking_fees(_sched.price::numeric, _count) f;

  -- bus_price stays the per-seat fare copied from the schedule.
  -- The charged total is the snapshotted total_amount.
  for _i in 1..6 loop
    _ref := upper(substr(encode(extensions.gen_random_bytes(5), 'hex'), 1, 8));
    begin
      insert into public.bookings (
        user_id, reference, bus_id, bus_operator, bus_origin, bus_destination,
        bus_departure_time, bus_arrival_time, bus_duration, bus_price,
        bus_available_seats, bus_class, passengers, passenger_name,
        passenger_phone, passenger_id, seat_number, payment_provider,
        payment_phone, status, booked_at, operator_id, travel_date,
        fare_subtotal, booking_fee, total_amount,
        operator_commission, operator_payout, platform_fee
      ) values (
        _uid,
        _ref,
        _sched.id::text,
        coalesce(_op_name, ''),
        _sched.origin,
        _sched.destination,
        _sched.departure_time,
        _sched.arrival_time,
        _sched.duration,
        _sched.price,
        _sched.total_seats,
        coalesce(_sched.bus_class, 'Standard'),
        _passengers,
        coalesce(_primary->>'name', ''),
        coalesce(_primary->>'phone', ''),
        nullif(coalesce(_primary->>'idNumber', _primary->>'nrc'), ''),
        array_to_string(_seats, ', '),
        _provider,
        nullif(btrim(coalesce(_payment_phone, '')), ''),
        _status,
        now(),
        _sched.operator_id,
        _travel_date,
        _fare,
        _fee,
        _total,
        _commission,
        _payout,
        _platform
      )
      returning * into _booking;
      exit;
    exception
      when unique_violation then
        if _i = 6 then
          raise;
        end if;
    end;
  end loop;

  foreach _seat in array _seats loop
    insert into public.booking_seats (booking_id, bus_id, travel_date, seat_number)
    values (_booking.id, _sched.id::text, _travel_date, _seat);
  end loop;

  return jsonb_build_object(
    'id', _booking.id,
    'user_id', _booking.user_id,
    'bus_id', _booking.bus_id,
    'operator_id', _booking.operator_id,
    'reference', _booking.reference,
    'passengers', _booking.passengers,
    'seat_number', _booking.seat_number,
    'bus_price', _booking.bus_price,
    'fare_subtotal', _booking.fare_subtotal,
    'booking_fee', _booking.booking_fee,
    'total_amount', _booking.total_amount,
    'operator_commission', _booking.operator_commission,
    'operator_payout', _booking.operator_payout,
    'platform_fee', _booking.platform_fee,
    'payment_provider', _booking.payment_provider,
    'payment_phone', _booking.payment_phone,
    'status', _booking.status,
    'booked_at', _booking.booked_at,
    'travel_date', _booking.travel_date,
    'departure_id', _booking.departure_id,
    'bus_operator', _booking.bus_operator,
    'bus_origin', _booking.bus_origin,
    'bus_destination', _booking.bus_destination,
    'bus_departure_time', _booking.bus_departure_time,
    'bus_arrival_time', _booking.bus_arrival_time,
    'bus_duration', _booking.bus_duration,
    'bus_schedules', jsonb_build_object(
      'origin', _sched.origin,
      'destination', _sched.destination,
      'departure_time', _sched.departure_time,
      'arrival_time', _sched.arrival_time
    ),
    'operators', jsonb_build_object('name', _op_name)
  );
exception
  when unique_violation then
    raise exception 'Seat has just been taken, please pick another';
end;
$$;

create or replace function public.cancel_booking(_booking_id text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid := _booking_id::uuid;
begin
  if not exists (
    select 1 from public.bookings
    where id = v_id
      and (
        user_id = (select auth.uid())
        or public.is_admin()
      )
  ) then
    raise exception 'Booking not found or not authorized';
  end if;

  update public.bookings
     set status = 'Cancelled'
   where id = v_id
     and status in ('Pending Payment', 'Confirmed', 'Payment Failed');

  delete from public.booking_seats where booking_id = v_id;

  return (
    select jsonb_build_object(
      'id', b.id,
      'user_id', b.user_id,
      'bus_id', b.bus_id,
      'operator_id', b.operator_id,
      'reference', b.reference,
      'passengers', b.passengers,
      'seat_number', b.seat_number,
      'bus_price', b.bus_price,
      'fare_subtotal', b.fare_subtotal,
      'booking_fee', b.booking_fee,
      'total_amount', b.total_amount,
      'operator_commission', b.operator_commission,
      'operator_payout', b.operator_payout,
      'platform_fee', b.platform_fee,
      'payment_provider', b.payment_provider,
      'payment_phone', b.payment_phone,
      'status', b.status,
      'booked_at', b.booked_at,
      'travel_date', b.travel_date,
      'departure_id', b.departure_id,
      'bus_origin', b.bus_origin,
      'bus_destination', b.bus_destination,
      'bus_departure_time', b.bus_departure_time,
      'bus_arrival_time', b.bus_arrival_time,
      'bus_operator', b.bus_operator
    )
    from public.bookings b
    where b.id = v_id
  );
end;
$$;

create or replace function public.check_in_booking(_booking_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  _op uuid;
begin
  select operator_id into _op from public.bookings where id = _booking_id;
  if not found then
    raise exception 'Booking not found';
  end if;
  if not (public.is_admin() or public.is_operator_member(_op)) then
    raise exception 'Forbidden';
  end if;

  update public.bookings
     set status = 'Checked-in'
   where id = _booking_id
     and status = 'Confirmed';

  return (
    select jsonb_build_object(
      'id', b.id,
      'user_id', b.user_id,
      'bus_id', b.bus_id,
      'operator_id', b.operator_id,
      'reference', b.reference,
      'passengers', b.passengers,
      'seat_number', b.seat_number,
      'bus_price', b.bus_price,
      'fare_subtotal', b.fare_subtotal,
      'booking_fee', b.booking_fee,
      'total_amount', b.total_amount,
      'operator_commission', b.operator_commission,
      'operator_payout', b.operator_payout,
      'platform_fee', b.platform_fee,
      'payment_provider', b.payment_provider,
      'payment_phone', b.payment_phone,
      'status', b.status,
      'booked_at', b.booked_at,
      'travel_date', b.travel_date,
      'bus_origin', b.bus_origin,
      'bus_destination', b.bus_destination,
      'bus_departure_time', b.bus_departure_time,
      'bus_arrival_time', b.bus_arrival_time,
      'bus_operator', b.bus_operator
    )
    from public.bookings b
    where b.id = _booking_id
  );
end;
$$;

create or replace function public.get_admin_stats()
returns json
language plpgsql
security definer
set search_path = public
as $$
declare
  result json;
begin
  if not public.is_admin() then
    raise exception 'Forbidden: admin only';
  end if;

  select json_build_object(
    'totalUsers', (select count(*)::int from public.profiles),
    'totalBookings', (select count(*)::int from public.bookings),
    'confirmedBookings', (select count(*)::int from public.bookings where status = 'Confirmed'),
    'cancelledBookings', (select count(*)::int from public.bookings where status = 'Cancelled'),
    'completedBookings', (select count(*)::int from public.bookings where status = 'Completed'),
    'pendingBookings', (select count(*)::int from public.bookings where status = 'Pending Payment'),
    'paymentFailedBookings', (select count(*)::int from public.bookings where status = 'Payment Failed'),
    'totalRevenue', round(coalesce(sum(paid.fare_subtotal), 0), 2),
    'fareVolume', round(coalesce(sum(paid.fare_subtotal), 0), 2),
    'platformFees', round(coalesce(sum(paid.platform_fee), 0), 2),
    'operatorPayouts', round(coalesce(sum(paid.operator_payout), 0), 2),
    'collectedTotal', round(coalesce(sum(paid.total_amount), 0), 2),
    'activeOperators', (select count(*)::int from public.operators where is_active = true),
    'totalOperators', (select count(*)::int from public.operators),
    'activeRoutes', (select count(*)::int from public.bus_schedules where is_active = true)
  ) into result
  from (
    select
      public.booking_fare_subtotal(b.fare_subtotal, b.bus_price, b.passengers) as fare_subtotal,
      coalesce(b.booking_fee, 0) as booking_fee,
      coalesce(b.operator_commission, 0) as operator_commission,
      coalesce(
        b.operator_payout,
        public.booking_fare_subtotal(b.fare_subtotal, b.bus_price, b.passengers)
      ) as operator_payout,
      coalesce(b.platform_fee, 0) as platform_fee,
      coalesce(
        b.total_amount,
        public.booking_fare_subtotal(b.fare_subtotal, b.bus_price, b.passengers)
      ) as total_amount
    from public.bookings b
    where b.status in ('Confirmed', 'Completed', 'Checked-in')
  ) paid;

  return result;
end;
$$;

grant execute on function public.create_booking(uuid, date, jsonb, text, text) to authenticated;
grant execute on function public.cancel_booking(text) to authenticated;
grant execute on function public.check_in_booking(uuid) to authenticated;
grant execute on function public.get_admin_stats() to authenticated;
