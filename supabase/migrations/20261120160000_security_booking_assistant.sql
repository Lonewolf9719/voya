-- Apply on the existing VOYA database (wbdmfjxozwxetninqiew) AFTER
-- 20261120112537_hotfix_lock_profile_role.sql. Do not run against an empty
-- database. Every statement is re-runnable.
--
-- Admin authority moves to user_roles / has_role(). profiles.role remains the
-- passenger/operator label. The live guard trigger calls is_admin(), so
-- replacing is_admin() is enough for that trigger to follow user_roles.
--
-- This repo never created app_role, user_roles, or has_role(uuid, app_role).
-- Create them when the live database does not already have them. The enum
-- labels match AppRole in supabase/database.types.ts.

-- ---------------------------------------------------------------------------
-- Admin role source of truth
-- ---------------------------------------------------------------------------

do $$
begin
  if not exists (
    select 1
    from pg_type t
    join pg_namespace n on n.oid = t.typnamespace
    where n.nspname = 'public'
      and t.typname = 'app_role'
  ) then
    create type public.app_role as enum ('admin', 'user');
  end if;

  if to_regclass('public.user_roles') is null then
    create table public.user_roles (
      id uuid primary key default gen_random_uuid(),
      user_id uuid not null,
      role public.app_role not null,
      unique (user_id, role)
    );
    alter table public.user_roles enable row level security;
  end if;

  if not exists (
    select 1
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname = 'has_role'
      and p.pronargs = 2
      and p.proargtypes[0] = 'uuid'::regtype::oid
      and p.proargtypes[1] = 'public.app_role'::regtype::oid
  ) then
    create function public.has_role(_user_id uuid, _role public.app_role)
    returns boolean
    language sql
    stable
    security definer
    set search_path = public
    as $fn$
      select exists (
        select 1
        from public.user_roles
        where user_id = _user_id
          and role = _role
      );
    $fn$;
  end if;
end $$;

insert into public.user_roles (user_id, role)
select p.user_id, 'admin'::public.app_role
from public.profiles p
where lower(p.role) = 'admin'
on conflict (user_id, role) do nothing;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.has_role((select auth.uid()), 'admin'::public.app_role);
$$;

create or replace function public.is_operator_member(_operator_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.operator_members
    where user_id = (select auth.uid())
      and operator_id = _operator_id
  );
$$;

create or replace function public.get_my_operator_ids()
returns table(operator_id uuid)
language sql
stable
security definer
set search_path = public
as $$
  select om.operator_id
  from public.operator_members om
  where om.user_id = (select auth.uid())
    and om.role = 'owner';
$$;

-- Signup must not copy a role out of user-editable metadata. handle_new_user
-- is security definer, so the profile guard treats it as privileged and would
-- accept role='admin' from metadata. Phone and name are not privileged.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (user_id, full_name, email, phone)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', ''),
    new.email,
    nullif(new.raw_user_meta_data->>'phone', '')
  );
  return new;
end;
$$;

create or replace function public.sync_user_email()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.profiles set email = new.email where user_id = new.id;
  return new;
end;
$$;

create or replace function public.set_device_token_updated_at()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- Seats, references, payment provider values
-- ---------------------------------------------------------------------------

create table if not exists public.booking_seats (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  bus_id text not null,
  travel_date date not null,
  seat_number text not null,
  unique (bus_id, travel_date, seat_number)
);

alter table public.booking_seats enable row level security;
revoke all on table public.booking_seats from public, anon, authenticated;

create index if not exists booking_seats_booking_id_idx
  on public.booking_seats (booking_id);

insert into public.booking_seats (booking_id, bus_id, travel_date, seat_number)
select b.id,
       b.bus_id,
       coalesce(b.travel_date, b.booked_at::date),
       upper(trim(p->>'seatNumber'))
from public.bookings b
cross join lateral jsonb_array_elements(
  case when jsonb_typeof(b.passengers) = 'array' then b.passengers else '[]'::jsonb end
) p
where coalesce(trim(p->>'seatNumber'), '') <> ''
  and b.status not in ('Cancelled', 'No-show', 'Payment Failed', 'Refunded')
on conflict (bus_id, travel_date, seat_number) do nothing;

create unique index if not exists bookings_reference_key
  on public.bookings (reference);

create index if not exists bookings_operator_id_idx on public.bookings (operator_id);
create index if not exists bookings_user_id_idx on public.bookings (user_id);
create index if not exists bus_schedules_operator_id_idx on public.bus_schedules (operator_id);
create index if not exists operator_members_operator_id_idx on public.operator_members (operator_id);
create index if not exists profiles_operator_id_idx on public.profiles (operator_id);

-- Live name is a UNIQUE CONSTRAINT (its backing index cannot be dropped
-- with DROP INDEX). Fall back to DROP INDEX only if it is a plain index.
do $$
begin
  if exists (
    select 1
    from pg_constraint
    where conname = 'device_tokens_user_token_unique'
      and conrelid = 'public.device_tokens'::regclass
  ) then
    alter table public.device_tokens
      drop constraint device_tokens_user_token_unique;
  elsif exists (
    select 1
    from pg_indexes
    where schemaname = 'public'
      and indexname = 'device_tokens_user_token_unique'
  ) then
    drop index public.device_tokens_user_token_unique;
  end if;
end $$;

-- The upsert in notification_service uses onConflict: user_id,token.
create unique index if not exists device_tokens_user_token_unique
  on public.device_tokens (user_id, token);

update public.bookings
set payment_provider = case lower(btrim(payment_provider))
  when 'airtel' then 'airtel_money'
  when 'airtel money' then 'airtel_money'
  when 'mtn' then 'mtn_momo'
  when 'mtn momo' then 'mtn_momo'
  when 'zamtel' then 'zamtel_kwacha'
  when 'zamtel kwacha' then 'zamtel_kwacha'
  when 'cash' then 'cash'
  when 'pay at station' then 'cash'
  else payment_provider
end
where payment_provider is not null
  and payment_provider not in ('airtel_money', 'mtn_momo', 'zamtel_kwacha', 'cash');

alter table public.bookings drop constraint if exists bookings_status_check;
alter table public.bookings add constraint bookings_status_check
  check (status in (
    'Pending Payment', 'Confirmed', 'Payment Failed', 'Cancelled',
    'Checked-in', 'Completed', 'No-show', 'Refunded'
  )) not valid;

create or replace function public.normalize_payment_provider(_provider text)
returns text
language plpgsql
immutable
set search_path = public
as $$
declare
  v text := lower(btrim(coalesce(_provider, '')));
begin
  if v in ('airtel', 'airtel money', 'airtel_money') then
    return 'airtel_money';
  elsif v in ('mtn', 'mtn momo', 'mtn_momo') then
    return 'mtn_momo';
  elsif v in ('zamtel', 'zamtel kwacha', 'zamtel_kwacha') then
    return 'zamtel_kwacha';
  elsif v in ('cash', 'pay at station', 'pay_at_station') then
    return 'cash';
  end if;
  raise exception 'Unsupported payment provider';
end;
$$;

-- shortcut: holds free on the next booked_seats or create_booking call, add a cron that calls expire_stale_holds when a seat must free while nobody searches.
create or replace function public.expire_stale_holds()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.bookings
     set status = 'Payment Failed'
   where status = 'Pending Payment'
     and coalesce(payment_initiated_at, booked_at) < now() - interval '20 minutes';

  delete from public.booking_seats bs
   using public.bookings b
   where bs.booking_id = b.id
     and b.status in ('Cancelled', 'No-show', 'Payment Failed', 'Refunded');
end;
$$;

-- The text overload inserted Confirmed bookings with no seat check and was
-- executable by anon. The uuid overload ignored travel_date. One function remains.
drop function if exists public.create_booking(text, date, text, jsonb, text);
drop function if exists public.create_booking(uuid, text, jsonb, text);
drop function if exists public.booked_seats(uuid);

create or replace function public.booked_seats(_schedule_id uuid, _travel_date date)
returns setof text
language plpgsql
volatile
security definer
set search_path = public
as $$
begin
  perform public.expire_stale_holds();

  return query
  select distinct upper(trim(s))
  from public.bookings b
  cross join lateral unnest(
    case
      when jsonb_typeof(b.passengers) = 'array'
           and jsonb_array_length(b.passengers) > 0
      then (
        select array_agg(p->>'seatNumber')
        from jsonb_array_elements(b.passengers) p
      )
      else string_to_array(coalesce(b.seat_number, ''), ',')
    end
  ) s
  where b.bus_id = _schedule_id::text
    and b.travel_date = _travel_date
    and b.status not in ('Cancelled', 'No-show', 'Payment Failed', 'Refunded')
    and not (
      b.status = 'Pending Payment'
      and coalesce(b.payment_initiated_at, b.booked_at) < now() - interval '20 minutes'
    )
    and coalesce(trim(s), '') <> '';
end;
$$;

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

  -- bus_price stays the per-seat fare copied from the schedule. The amount
  -- charged is bus_price times the passenger count, computed on the server.
  for _i in 1..6 loop
    _ref := upper(substr(encode(extensions.gen_random_bytes(5), 'hex'), 1, 8));
    begin
      insert into public.bookings (
        user_id, reference, bus_id, bus_operator, bus_origin, bus_destination,
        bus_departure_time, bus_arrival_time, bus_duration, bus_price,
        bus_available_seats, bus_class, passengers, passenger_name,
        passenger_phone, passenger_id, seat_number, payment_provider,
        payment_phone, status, booked_at, operator_id, travel_date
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
        _travel_date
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

create or replace function public.admin_cancel_booking(_booking_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Forbidden: admin only';
  end if;
  update public.bookings set status = 'Cancelled' where id = _booking_id;
  delete from public.booking_seats where booking_id = _booking_id;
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

create or replace function public.touch_payment_attempt(
  _booking_id uuid,
  _transaction_id text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.bookings
     set payment_initiated_at = now(),
         payment_transaction_id = coalesce(nullif(_transaction_id, ''), payment_transaction_id)
   where id = _booking_id
     and user_id = (select auth.uid())
     and status in ('Pending Payment', 'Payment Failed');

  if not found then
    raise exception 'Booking is not awaiting payment';
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Operators and schedules
-- ---------------------------------------------------------------------------

drop policy if exists "Authenticated users can create operators" on public.operators;

create or replace function public.register_operator(
  _name text,
  _phone text default null,
  _email text default null,
  _contact_person text default null,
  _description text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  _uid uuid := (select auth.uid());
  _op public.operators%rowtype;
begin
  if _uid is null then
    raise exception 'You must be signed in';
  end if;
  if coalesce(btrim(_name), '') = '' then
    raise exception 'Company name is required';
  end if;
  if exists (
    select 1 from public.profiles
    where user_id = _uid and operator_id is not null
  ) then
    raise exception 'This account is already linked to an operator';
  end if;

  insert into public.operators (
    name, phone, email, contact_person, description, is_active
  ) values (
    btrim(_name),
    nullif(btrim(coalesce(_phone, '')), ''),
    nullif(btrim(coalesce(_email, '')), ''),
    nullif(btrim(coalesce(_contact_person, '')), ''),
    nullif(btrim(coalesce(_description, '')), ''),
    false
  )
  returning * into _op;

  insert into public.operator_members (user_id, operator_id, role)
  values (_uid, _op.id, 'owner');

  update public.profiles
     set role = 'operator',
         operator_id = _op.id
   where user_id = _uid;

  return jsonb_build_object(
    'id', _op.id,
    'name', _op.name,
    'phone', _op.phone,
    'email', _op.email,
    'logo_url', _op.logo_url,
    'contact_person', _op.contact_person,
    'description', _op.description,
    'is_active', _op.is_active,
    'created_at', _op.created_at
  );
end;
$$;

create or replace function public.set_operator_active(_operator_id uuid, _active boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Forbidden: admin only';
  end if;
  update public.operators set is_active = _active where id = _operator_id;
end;
$$;

create or replace function public.set_user_role(_user_id uuid, _role text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not public.is_admin() then
    raise exception 'Forbidden: admin only';
  end if;

  if _role = 'admin' then
    insert into public.user_roles (user_id, role)
    values (_user_id, 'admin'::public.app_role)
    on conflict (user_id, role) do nothing;
    update public.profiles set role = 'admin' where user_id = _user_id;
  elsif _role = 'operator' then
    delete from public.user_roles
     where user_id = _user_id and role = 'admin'::public.app_role;
    update public.profiles set role = 'operator' where user_id = _user_id;
  elsif _role = 'passenger' then
    delete from public.user_roles
     where user_id = _user_id and role = 'admin'::public.app_role;
    update public.profiles set role = 'passenger' where user_id = _user_id;
  else
    raise exception 'Unsupported role';
  end if;
end;
$$;

create or replace function public.create_schedule(
  _origin text,
  _destination text,
  _departure_time text,
  _arrival_time text,
  _price integer,
  _total_seats integer,
  _bus_class text,
  _duration text default ''
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  _op uuid;
  _row public.bus_schedules%rowtype;
  _name text;
begin
  select om.operator_id into _op
  from public.operator_members om
  where om.user_id = (select auth.uid())
    and om.role = 'owner'
  limit 1;

  if _op is null then
    raise exception 'Only an operator owner can add schedules';
  end if;
  if _price is null or _price < 0 or _total_seats is null or _total_seats < 1 then
    raise exception 'Price and seats are required';
  end if;

  insert into public.bus_schedules (
    operator_id, origin, destination, departure_time, arrival_time,
    duration, price, total_seats, available_seats, bus_class, is_active
  ) values (
    _op, btrim(_origin), btrim(_destination), btrim(_departure_time),
    btrim(_arrival_time), coalesce(_duration, ''), _price, _total_seats,
    _total_seats, coalesce(nullif(btrim(_bus_class), ''), 'Standard'), true
  )
  returning * into _row;

  select name into _name from public.operators where id = _op;

  return jsonb_build_object(
    'id', _row.id,
    'operator_id', _row.operator_id,
    'origin', _row.origin,
    'destination', _row.destination,
    'departure_time', _row.departure_time,
    'arrival_time', _row.arrival_time,
    'duration', _row.duration,
    'price', _row.price,
    'bus_class', _row.bus_class,
    'total_seats', _row.total_seats,
    'available_seats', _row.available_seats,
    'is_active', _row.is_active,
    'operators', jsonb_build_object('name', _name)
  );
end;
$$;

create or replace function public.set_schedule_active(_schedule_id uuid, _is_active boolean)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  _op uuid;
begin
  select operator_id into _op from public.bus_schedules where id = _schedule_id;
  if _op is null then
    raise exception 'Schedule not found';
  end if;
  if not (public.is_admin() or public.is_operator_member(_op)) then
    raise exception 'Forbidden';
  end if;
  update public.bus_schedules set is_active = _is_active where id = _schedule_id;
end;
$$;

create or replace function public.search_departures(
  _origin text,
  _destination text,
  _travel_date date
)
returns table(
  schedule_id uuid,
  departure_id uuid,
  operator_id uuid,
  operator_name text,
  origin text,
  destination text,
  departure_time text,
  arrival_time text,
  duration text,
  price integer,
  bus_class text,
  total_seats integer,
  available_seats integer,
  travel_date date
)
language sql
stable
security definer
set search_path = public
as $$
  select
    s.id as schedule_id,
    null::uuid as departure_id,
    s.operator_id,
    o.name as operator_name,
    s.origin,
    s.destination,
    s.departure_time,
    s.arrival_time,
    s.duration,
    s.price,
    s.bus_class,
    s.total_seats,
    greatest(
      0,
      s.total_seats - coalesce((
        select sum(jsonb_array_length(b.passengers))
        from public.bookings b
        where b.bus_id = s.id::text
          and b.travel_date = _travel_date
          and b.status not in ('Cancelled', 'No-show', 'Payment Failed', 'Refunded')
          and not (
            b.status = 'Pending Payment'
            and coalesce(b.payment_initiated_at, b.booked_at) < now() - interval '20 minutes'
          )
      ), 0)::integer
    )::integer as available_seats,
    _travel_date as travel_date
  from public.bus_schedules s
  join public.operators o on o.id = s.operator_id
  where s.origin ilike _origin
    and s.destination ilike _destination
    and s.is_active = true
    and o.is_active = true
  order by s.departure_time;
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
    'totalRevenue', (select coalesce(sum(bus_price), 0)::int from public.bookings where status in ('Confirmed', 'Completed', 'Checked-in')),
    'activeOperators', (select count(*)::int from public.operators where is_active = true),
    'totalOperators', (select count(*)::int from public.operators),
    'activeRoutes', (select count(*)::int from public.bus_schedules where is_active = true)
  ) into result;

  return result;
end;
$$;

-- ---------------------------------------------------------------------------
-- Assistant quota. The edge function calls this with the user JWT.
-- ---------------------------------------------------------------------------

create table if not exists public.assistant_usage (
  user_id uuid not null,
  window_start timestamptz not null,
  request_count integer not null default 0,
  primary key (user_id, window_start)
);

alter table public.assistant_usage enable row level security;
revoke all on table public.assistant_usage from public, anon, authenticated;

create or replace function public.consume_assistant_quota()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  _uid uuid := (select auth.uid());
  _window timestamptz := date_trunc('hour', now());
  _count integer;
  _limit integer := 30;
begin
  if _uid is null then
    raise exception 'Not authenticated';
  end if;

  insert into public.assistant_usage (user_id, window_start, request_count)
  values (_uid, _window, 1)
  on conflict (user_id, window_start)
  do update set request_count = public.assistant_usage.request_count + 1
  returning request_count into _count;

  return jsonb_build_object(
    'allowed', _count <= _limit,
    'limit', _limit,
    'count', _count
  );
end;
$$;

create table if not exists public.search_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null,
  origin text not null,
  destination text not null,
  travel_date date,
  searched_at timestamptz not null default now()
);

alter table public.search_history enable row level security;
revoke all on table public.search_history from public, anon;
drop policy if exists search_history_own on public.search_history;
create policy search_history_own on public.search_history
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
grant select, insert, delete on public.search_history to authenticated;

-- ---------------------------------------------------------------------------
-- Bookings are written only by security-definer RPCs.
-- ---------------------------------------------------------------------------

drop policy if exists "Users can insert their own bookings" on public.bookings;

revoke insert, update, delete on table public.bookings from public, anon, authenticated;
grant select on table public.bookings to authenticated;

drop policy if exists "Operators can update their bookings" on public.bookings;
create policy "Operators can update their bookings"
  on public.bookings
  for update
  to authenticated
  using (public.is_operator_member(operator_id))
  with check (public.is_operator_member(operator_id));

drop policy if exists "Operators can update own schedules" on public.bus_schedules;
create policy "Operators can update own schedules"
  on public.bus_schedules
  for update
  to authenticated
  using (public.is_operator_member(operator_id))
  with check (public.is_operator_member(operator_id));

-- Wrap auth.uid() so the planner evaluates it once per statement.
drop policy if exists "Users can view their own bookings" on public.bookings;
create policy "Users can view their own bookings"
  on public.bookings for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Admins can view all bookings" on public.bookings;
create policy "Admins can view all bookings"
  on public.bookings for select to authenticated
  using (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "Admins can delete schedules" on public.bus_schedules;
create policy "Admins can delete schedules"
  on public.bus_schedules for delete to authenticated
  using (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "Admins can insert schedules" on public.bus_schedules;
create policy "Admins can insert schedules"
  on public.bus_schedules for insert to authenticated
  with check (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "Admins can update schedules" on public.bus_schedules;
create policy "Admins can update schedules"
  on public.bus_schedules for update to authenticated
  using (public.has_role((select auth.uid()), 'admin'::public.app_role))
  with check (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "Admins can view all schedules" on public.bus_schedules;
create policy "Admins can view all schedules"
  on public.bus_schedules for select to authenticated
  using (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "Users can delete their own tokens" on public.device_tokens;
create policy "Users can delete their own tokens"
  on public.device_tokens for delete to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users can insert their own tokens" on public.device_tokens;
create policy "Users can insert their own tokens"
  on public.device_tokens for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can update their own tokens" on public.device_tokens;
create policy "Users can update their own tokens"
  on public.device_tokens for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can view their own tokens" on public.device_tokens;
create policy "Users can view their own tokens"
  on public.device_tokens for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Users can view their own profile" on public.profiles;
create policy "Users can view their own profile"
  on public.profiles for select
  using ((select auth.uid()) = user_id);

drop policy if exists "Users can update their own profile" on public.profiles;
create policy "Users can update their own profile"
  on public.profiles for update
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users can view own roles" on public.user_roles;
create policy "Users can view own roles"
  on public.user_roles for select to authenticated
  using (user_id = (select auth.uid()));

drop policy if exists "Admins can view all roles" on public.user_roles;
create policy "Admins can view all roles"
  on public.user_roles for select to authenticated
  using (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "Admins can insert roles" on public.user_roles;
create policy "Admins can insert roles"
  on public.user_roles for insert to authenticated
  with check (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "Admins can delete roles" on public.user_roles;
create policy "Admins can delete roles"
  on public.user_roles for delete to authenticated
  using (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists operators_update on public.operators;
create policy operators_update
  on public.operators for update to authenticated
  using (id in (
    select operator_members.operator_id
    from public.operator_members
    where operator_members.user_id = (select auth.uid())
      and operator_members.role = 'owner'
  ))
  with check (id in (
    select operator_members.operator_id
    from public.operator_members
    where operator_members.user_id = (select auth.uid())
      and operator_members.role = 'owner'
  ));

-- Table-level UPDATE (granted to authenticated today) ignores a column
-- revoke, so take UPDATE away and give back only the non-privileged columns.
-- is_active stays admin-only via set_operator_active. verified is revoked
-- when that column exists.
revoke update on table public.operators from public, anon, authenticated;
grant update (name, phone, email, logo_url, contact_person, description)
  on table public.operators to authenticated;

do $$
begin
  if exists (
    select 1
    from information_schema.columns
    where table_schema = 'public'
      and table_name = 'operators'
      and column_name = 'verified'
  ) then
    execute 'revoke update (verified) on table public.operators from public, anon, authenticated';
  end if;
end $$;

create or replace function public.guard_operator_activation()
returns trigger
language plpgsql
security invoker
set search_path = public
as $$
declare
  privileged boolean;
begin
  privileged := coalesce(auth.role(), '') = 'service_role'
    or current_user in ('postgres', 'supabase_admin', 'service_role')
    or coalesce(public.is_admin(), false);

  if privileged then
    return new;
  end if;

  if tg_op = 'INSERT' and new.is_active is true then
    new.is_active := false;
    return new;
  end if;

  if tg_op = 'UPDATE' and new.is_active is distinct from old.is_active then
    raise exception 'Only an admin can change whether an operator is active'
      using errcode = '42501';
  end if;

  return new;
end;
$$;

revoke all on function public.guard_operator_activation() from public, anon, authenticated;

drop trigger if exists guard_operator_activation on public.operators;
create trigger guard_operator_activation
  before insert or update on public.operators
  for each row execute function public.guard_operator_activation();

-- ---------------------------------------------------------------------------
-- Execute grants. Anon keeps search only. Trigger functions are not RPCs.
-- ---------------------------------------------------------------------------

do $$
declare
  r record;
begin
  for r in
    select p.oid::regprocedure as sig
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
  loop
    execute format('revoke all on function %s from public, anon, authenticated', r.sig);
  end loop;
end $$;

do $$
begin
  if exists (select 1 from pg_roles where rolname = 'supabase_auth_admin') then
    grant execute on function public.handle_new_user() to supabase_auth_admin;
    grant execute on function public.sync_user_email() to supabase_auth_admin;
  end if;
end $$;

grant execute on function public.search_departures(text, text, date) to anon, authenticated;
grant execute on function public.booked_seats(uuid, date) to authenticated;
grant execute on function public.create_booking(uuid, date, jsonb, text, text) to authenticated;
grant execute on function public.cancel_booking(text) to authenticated;
grant execute on function public.admin_cancel_booking(uuid) to authenticated;
grant execute on function public.check_in_booking(uuid) to authenticated;
grant execute on function public.touch_payment_attempt(uuid, text) to authenticated;
grant execute on function public.register_operator(text, text, text, text, text) to authenticated;
grant execute on function public.set_operator_active(uuid, boolean) to authenticated;
grant execute on function public.set_user_role(uuid, text) to authenticated;
grant execute on function public.create_schedule(text, text, text, text, integer, integer, text, text) to authenticated;
grant execute on function public.set_schedule_active(uuid, boolean) to authenticated;
grant execute on function public.get_admin_stats() to authenticated;
grant execute on function public.consume_assistant_quota() to authenticated;
grant execute on function public.is_admin() to authenticated;
grant execute on function public.has_role(uuid, public.app_role) to authenticated;
grant execute on function public.is_operator_member(uuid) to authenticated;
grant execute on function public.get_my_operator_ids() to authenticated;
do $$
begin
  if exists (
    select 1
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname = 'get_user_operator_name'
  ) then
    grant execute on function public.get_user_operator_name() to authenticated;
  end if;
end $$;
grant execute on function public.set_device_token_updated_at() to authenticated;
-- Not created in this repo. Grant only when the live database already has it.
do $$
begin
  if exists (
    select 1
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname = 'update_updated_at_column'
      and pg_get_function_identity_arguments(p.oid) = ''
  ) then
    grant execute on function public.update_updated_at_column() to authenticated;
  end if;
end $$;

-- Re-running this file revokes every public function, including ones added later.
-- Restore the webhook applier when it already exists so that revoke is not sticky.
do $$
begin
  if exists (
    select 1
    from pg_proc p
    join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname = 'apply_payment_webhook'
  ) then
    revoke all on function public.apply_payment_webhook(uuid, text, text) from public, anon, authenticated;
    grant execute on function public.apply_payment_webhook(uuid, text, text) to service_role;
  end if;
end $$;

-- decrement_seats stays revoked from anon and authenticated (loop above).
-- service_role retains its existing grant because the loop does not revoke it.
