-- Phase 0 and Phase 1 boarding, plus push-only departure notices.
-- Apply after 20261127120000_dual_fee_structure.sql.
-- Does not change fee snapshots, booking fees, or payment amounts.
--
-- Secrets stay out of the database. Edge Functions read:
--   FCM_SERVICE_ACCOUNT_JSON, TICKET_SIGNING_PRIVATE_KEY, TICKET_SIGNING_KEY_ID
-- Clients cannot insert check-in events or departure notices. Those writes
-- go through security-definer RPCs or the service role.

-- ---------------------------------------------------------------------------
-- Ticket columns. The signature is public. Names and phone numbers are not.
-- ---------------------------------------------------------------------------

alter table public.bookings
  add column if not exists ticket_rev integer not null default 1,
  add column if not exists ticket_payload text,
  add column if not exists ticket_sig text,
  add column if not exists ticket_key_id text;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'bookings_ticket_rev_positive'
      and conrelid = 'public.bookings'::regclass
  ) then
    alter table public.bookings
      add constraint bookings_ticket_rev_positive check (ticket_rev >= 1);
  end if;
end $$;

create index if not exists bookings_bus_travel_idx
  on public.bookings (bus_id, travel_date);

-- ---------------------------------------------------------------------------
-- Public signing keys. The private key never lands in a table.
-- ---------------------------------------------------------------------------

create table if not exists public.ticket_signing_keys (
  key_id text primary key,
  public_key text not null,
  created_at timestamptz not null default now(),
  retired_at timestamptz,
  constraint ticket_signing_keys_public_key_len check (char_length(public_key) between 40 and 128)
);

alter table public.ticket_signing_keys enable row level security;
revoke all on table public.ticket_signing_keys from public, anon, authenticated;
grant select on table public.ticket_signing_keys to authenticated;
grant select, insert, update, delete on table public.ticket_signing_keys to service_role;

drop policy if exists ticket_signing_keys_read on public.ticket_signing_keys;
create policy ticket_signing_keys_read
  on public.ticket_signing_keys
  for select
  to authenticated
  using (true);

-- ---------------------------------------------------------------------------
-- Check-in events. The first acceptance wins. Retries use client_event_id.
-- ---------------------------------------------------------------------------

create table if not exists public.check_in_events (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings (id) on delete cascade,
  operator_id uuid not null,
  client_event_id uuid not null,
  device_id text not null,
  conductor_user_id uuid not null,
  scanned_at timestamptz not null,
  received_at timestamptz not null default now(),
  ticket_rev integer not null,
  result text not null,
  constraint check_in_events_client_event_id_key unique (client_event_id),
  constraint check_in_events_result_chk check (
    result in (
      'accepted',
      'duplicate',
      'rejected_wrong_trip',
      'rejected_rev',
      'conflict'
    )
  )
);

create unique index if not exists check_in_events_one_acceptance
  on public.check_in_events (booking_id)
  where result = 'accepted';

create index if not exists check_in_events_booking_id_idx
  on public.check_in_events (booking_id);

create index if not exists check_in_events_operator_id_idx
  on public.check_in_events (operator_id);

create index if not exists check_in_events_conductor_idx
  on public.check_in_events (conductor_user_id);

alter table public.check_in_events enable row level security;
revoke all on table public.check_in_events from public, anon, authenticated;
grant select on table public.check_in_events to authenticated;
grant select, insert, update, delete on table public.check_in_events to service_role;

drop policy if exists check_in_events_member_select on public.check_in_events;
create policy check_in_events_member_select
  on public.check_in_events
  for select
  to authenticated
  using (
    public.is_admin()
    or public.is_operator_member(operator_id)
  );

-- ---------------------------------------------------------------------------
-- Departure and delay notices. Push only. No SMS and no WhatsApp.
-- ---------------------------------------------------------------------------

create table if not exists public.departure_notices (
  id uuid primary key default gen_random_uuid(),
  operator_id uuid not null,
  bus_id text not null,
  travel_date date not null,
  kind text not null,
  delay_minutes integer,
  created_by uuid,
  created_at timestamptz not null default now(),
  constraint departure_notices_kind_chk check (kind in ('delay', 'departed')),
  constraint departure_notices_delay_chk check (
    (kind = 'departed' and delay_minutes is null)
    or (kind = 'delay' and delay_minutes in (15, 30, 60, 90))
  )
);

create unique index if not exists departure_notices_one_departed
  on public.departure_notices (bus_id, travel_date)
  where kind = 'departed';

create index if not exists departure_notices_trip_idx
  on public.departure_notices (bus_id, travel_date, created_at desc);

create index if not exists departure_notices_operator_idx
  on public.departure_notices (operator_id, created_at desc);

alter table public.departure_notices enable row level security;
revoke all on table public.departure_notices from public, anon, authenticated;
grant select on table public.departure_notices to authenticated;
grant select, insert, update, delete on table public.departure_notices to service_role;

drop policy if exists departure_notices_member_select on public.departure_notices;
create policy departure_notices_member_select
  on public.departure_notices
  for select
  to authenticated
  using (
    public.is_admin()
    or public.is_operator_member(operator_id)
  );

-- ---------------------------------------------------------------------------
-- Conductor membership. Clients cannot write operator_members.
-- ---------------------------------------------------------------------------

do $$
declare
  r record;
  _typ text;
  _udt text;
begin
  select c.data_type, c.udt_name
    into _typ, _udt
  from information_schema.columns c
  where c.table_schema = 'public'
    and c.table_name = 'operator_members'
    and c.column_name = 'role';

  if _typ = 'USER-DEFINED' and not exists (
    select 1
    from pg_enum e
    join pg_type t on t.oid = e.enumtypid
    join pg_namespace n on n.oid = t.typnamespace
    where n.nspname = 'public'
      and t.typname = _udt
      and e.enumlabel = 'conductor'
  ) then
    execute format('alter type public.%I add value if not exists %L', _udt, 'conductor');
  end if;

  for r in
    select con.conname
    from pg_constraint con
    where con.conrelid = 'public.operator_members'::regclass
      and con.contype = 'c'
      and pg_get_constraintdef(con.oid) ilike '%owner%'
      and pg_get_constraintdef(con.oid) not ilike '%conductor%'
  loop
    execute format('alter table public.operator_members drop constraint %I', r.conname);
  end loop;

  for r in
    select con.conname
    from pg_constraint con
    where con.conrelid = 'public.profiles'::regclass
      and con.contype = 'c'
      and pg_get_constraintdef(con.oid) ilike '%role%'
      and pg_get_constraintdef(con.oid) ilike '%passenger%'
      and pg_get_constraintdef(con.oid) not ilike '%conductor%'
  loop
    execute format('alter table public.profiles drop constraint %I', r.conname);
  end loop;
end $$;

create unique index if not exists operator_members_user_operator_uidx
  on public.operator_members (user_id, operator_id);

create index if not exists profiles_phone_idx
  on public.profiles (phone)
  where phone is not null;

alter table public.operator_members enable row level security;

do $$
declare
  r record;
begin
  for r in
    select pol.polname
    from pg_policy pol
    where pol.polrelid = 'public.operator_members'::regclass
  loop
    execute format('drop policy %I on public.operator_members', r.polname);
  end loop;
end $$;

revoke insert, update, delete on table public.operator_members from public, anon, authenticated;
grant select on table public.operator_members to authenticated;

create policy operator_members_select
  on public.operator_members
  for select
  to authenticated
  using (
    user_id = (select auth.uid())
    or public.is_admin()
    or public.is_operator_member(operator_id)
  );

create or replace function public.is_operator_owner(_operator_id uuid)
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
      and role = 'owner'
  );
$$;

-- Not granted to clients. set_user_role and invite_conductor call it.
create or replace function public.grant_conductor(_user_id uuid, _operator_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  _caller uuid := (select auth.uid());
  _profile_role text;
begin
  if _caller is null then
    raise exception 'You must be signed in';
  end if;
  if _user_id is null or _operator_id is null then
    raise exception 'A user and an operator are required';
  end if;
  if not (public.is_admin() or public.is_operator_owner(_operator_id)) then
    raise exception 'Forbidden';
  end if;
  if not exists (select 1 from public.operators where id = _operator_id) then
    raise exception 'Operator not found';
  end if;

  select role into _profile_role
  from public.profiles
  where user_id = _user_id;
  if not found then
    raise exception 'User not found';
  end if;
  if _profile_role = 'admin' then
    raise exception 'An admin account cannot be assigned as a conductor';
  end if;
  if exists (
    select 1
    from public.operator_members
    where user_id = _user_id
      and operator_id = _operator_id
      and role = 'owner'
  ) then
    raise exception 'That person already owns this operator';
  end if;
  if exists (
    select 1
    from public.operator_members
    where user_id = _user_id
      and role = 'owner'
      and operator_id <> _operator_id
  ) then
    raise exception 'That account already owns another operator';
  end if;
  if _profile_role = 'operator' and exists (
    select 1
    from public.profiles
    where user_id = _user_id
      and role = 'operator'
      and operator_id is not null
      and operator_id is distinct from _operator_id
  ) then
    raise exception 'That account already runs another operator';
  end if;

  insert into public.operator_members (user_id, operator_id, role)
  values (_user_id, _operator_id, 'conductor')
  on conflict (user_id, operator_id) do update
    set role = excluded.role
  where public.operator_members.role is distinct from 'owner';

  update public.profiles
     set role = 'conductor',
         operator_id = _operator_id
   where user_id = _user_id
     and coalesce(role, '') is distinct from 'admin';
end;
$$;

-- ---------------------------------------------------------------------------
-- Online check-in. Already Checked-in is a duplicate, not a silent success.
-- ---------------------------------------------------------------------------

drop function if exists public.check_in_booking(uuid);

create or replace function public.apply_check_in(
  _booking_id uuid,
  _bus_id text default null,
  _travel_date date default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  _row public.bookings%rowtype;
  _result text;
  _reason text;
begin
  if (select auth.uid()) is null then
    raise exception 'You must be signed in';
  end if;

  select * into _row
  from public.bookings
  where id = _booking_id
  for update;

  if not found then
    raise exception 'Booking not found';
  end if;
  if not (public.is_admin() or public.is_operator_member(_row.operator_id)) then
    raise exception 'Forbidden' using errcode = '42501';
  end if;

  if _bus_id is not null and btrim(_bus_id) <> '' and _row.bus_id is distinct from _bus_id then
    _result := 'rejected';
    _reason := 'wrong_trip';
  elsif _travel_date is not null and _row.travel_date is distinct from _travel_date then
    _result := 'rejected';
    _reason := 'wrong_trip';
  elsif _row.status = 'Checked-in' then
    _result := 'duplicate';
  elsif _row.status = 'Confirmed' then
    update public.bookings
       set status = 'Checked-in'
     where id = _booking_id
       and status = 'Confirmed';
    _result := 'accepted';
  else
    _result := 'rejected';
    _reason := _row.status;
  end if;

  select * into _row from public.bookings where id = _booking_id;

  return jsonb_build_object(
    'id', _row.id,
    'user_id', _row.user_id,
    'bus_id', _row.bus_id,
    'operator_id', _row.operator_id,
    'reference', _row.reference,
    'passengers', _row.passengers,
    'seat_number', _row.seat_number,
    'bus_price', _row.bus_price,
    'fare_subtotal', _row.fare_subtotal,
    'booking_fee', _row.booking_fee,
    'total_amount', _row.total_amount,
    'operator_commission', _row.operator_commission,
    'operator_payout', _row.operator_payout,
    'platform_fee', _row.platform_fee,
    'payment_provider', _row.payment_provider,
    'payment_phone', _row.payment_phone,
    'status', _row.status,
    'booked_at', _row.booked_at,
    'travel_date', _row.travel_date,
    'bus_origin', _row.bus_origin,
    'bus_destination', _row.bus_destination,
    'bus_departure_time', _row.bus_departure_time,
    'bus_arrival_time', _row.bus_arrival_time,
    'bus_operator', _row.bus_operator,
    'ticket_rev', _row.ticket_rev,
    'ticket_payload', _row.ticket_payload,
    'ticket_sig', _row.ticket_sig,
    'ticket_key_id', _row.ticket_key_id,
    'check_in_result', _result,
    'check_in_reason', _reason
  );
end;
$$;

create or replace function public.check_in_booking(
  _booking_id uuid,
  _bus_id text default null,
  _travel_date date default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
begin
  return public.apply_check_in(_booking_id, _bus_id, _travel_date);
end;
$$;

create or replace function public.check_in_by_reference(
  _reference text,
  _bus_id text default null,
  _travel_date date default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  _id uuid;
begin
  if coalesce(btrim(_reference), '') = '' then
    raise exception 'Reference is required';
  end if;

  select id into _id
  from public.bookings
  where reference = upper(btrim(_reference));

  if not found then
    raise exception 'Booking not found';
  end if;

  begin
    return public.apply_check_in(_id, _bus_id, _travel_date);
  exception
    when insufficient_privilege then
      raise exception 'Booking not found';
  end;
end;
$$;

-- ---------------------------------------------------------------------------
-- Manifest for one departure. Last four NRC characters only.
-- ---------------------------------------------------------------------------

create or replace function public.conductor_manifest(
  _schedule_id uuid,
  _travel_date date
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  _sched public.bus_schedules%rowtype;
  _name text;
  _rows jsonb;
begin
  if (select auth.uid()) is null then
    raise exception 'You must be signed in';
  end if;
  if _travel_date is null then
    raise exception 'Travel date is required';
  end if;

  select * into _sched
  from public.bus_schedules
  where id = _schedule_id;

  if not found then
    raise exception 'Schedule not found';
  end if;
  if not (public.is_admin() or public.is_operator_member(_sched.operator_id)) then
    raise exception 'Forbidden';
  end if;

  select o.name into _name
  from public.operators o
  where o.id = _sched.operator_id;

  select coalesce(jsonb_agg(row_to_json(p)::jsonb order by p.reference), '[]'::jsonb)
    into _rows
  from (
    select
      b.id as booking_id,
      b.reference,
      coalesce(
        (
          select jsonb_agg(bs.seat_number order by bs.seat_number)
          from public.booking_seats bs
          where bs.booking_id = b.id
        ),
        '[]'::jsonb
      ) as seats,
      b.ticket_rev,
      b.status,
      coalesce(nullif(b.passengers #>> '{0,name}', ''), 'Passenger') as display_name,
      right(
        regexp_replace(
          coalesce(b.passengers #>> '{0,nrc}', b.passengers #>> '{0,idNumber}', ''),
          '\s',
          '',
          'g'
        ),
        4
      ) as nrc_last4,
      coalesce(
        (
          select jsonb_agg(
            jsonb_build_object(
              'name', coalesce(nullif(person->>'name', ''), 'Passenger'),
              'seat', coalesce(person->>'seatNumber', person->>'seat_number', ''),
              'nrc_last4', right(
                regexp_replace(
                  coalesce(person->>'nrc', person->>'idNumber', ''),
                  '\s',
                  '',
                  'g'
                ),
                4
              )
            )
          )
          from jsonb_array_elements(
            case
              when jsonb_typeof(b.passengers) = 'array' then b.passengers
              else '[]'::jsonb
            end
          ) person
        ),
        '[]'::jsonb
      ) as party
    from public.bookings b
    where b.bus_id = _sched.id::text
      and b.travel_date = _travel_date
      and b.operator_id = _sched.operator_id
      and b.status in ('Confirmed', 'Checked-in', 'Cancelled', 'Refunded', 'No-show')
  ) p;

  return jsonb_build_object(
    'schedule_id', _sched.id,
    'operator_id', _sched.operator_id,
    'bus_id', _sched.id::text,
    'travel_date', _travel_date,
    'origin', _sched.origin,
    'destination', _sched.destination,
    'departure_time', _sched.departure_time,
    'operator_name', coalesce(_name, ''),
    'passengers', _rows
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Upload queued boardings. Server time is received_at. Phone time is evidence.
-- ---------------------------------------------------------------------------

create or replace function public.sync_check_ins(_events jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  _uid uuid := (select auth.uid());
  _admin boolean;
  _event jsonb;
  _results jsonb := '[]'::jsonb;
  _cid uuid;
  _booking_id uuid;
  _op uuid;
  _rev integer;
  _scanned timestamptz;
  _device text;
  _bus text;
  _row public.bookings%rowtype;
  _today date;
  _result text;
  _existing text;
  _constraint text;
begin
  if _uid is null then
    raise exception 'You must be signed in';
  end if;
  if _events is null or jsonb_typeof(_events) <> 'array' then
    raise exception 'Events must be a JSON array';
  end if;
  if jsonb_array_length(_events) > 50 then
    raise exception 'Too many check-in events';
  end if;

  _admin := public.is_admin();
  _today := (now() at time zone 'Africa/Lusaka')::date;

  for _event in
    select value
    from jsonb_array_elements(_events) as incoming(value)
    order by incoming.value->>'booking_id', incoming.value->>'client_event_id'
  loop
    begin
      _cid := nullif(_event->>'client_event_id', '')::uuid;
      _booking_id := nullif(_event->>'booking_id', '')::uuid;
      _op := nullif(_event->>'operator_id', '')::uuid;
      _rev := nullif(_event->>'ticket_rev', '')::integer;
      _scanned := nullif(_event->>'scanned_at', '')::timestamptz;
    exception
      when invalid_text_representation or datatype_mismatch then
        _results := _results || jsonb_build_array(jsonb_build_object(
          'client_event_id', _event->>'client_event_id',
          'result', 'dropped',
          'reason', 'invalid'
        ));
        continue;
    end;

    _device := left(btrim(coalesce(_event->>'device_id', '')), 200);
    _bus := nullif(btrim(coalesce(_event->>'bus_id', '')), '');

    if _cid is null or _booking_id is null or _op is null or _rev is null
       or _scanned is null or _device = '' or _bus is null then
      _results := _results || jsonb_build_array(jsonb_build_object(
        'client_event_id', _event->>'client_event_id',
        'result', 'dropped',
        'reason', 'invalid'
      ));
      continue;
    end if;

    if abs(extract(epoch from (now() - _scanned))) > 48 * 3600 then
      _results := _results || jsonb_build_array(jsonb_build_object(
        'client_event_id', _cid,
        'result', 'dropped',
        'reason', 'stale'
      ));
      continue;
    end if;

    if not _admin and not public.is_operator_member(_op) then
      _results := _results || jsonb_build_array(jsonb_build_object(
        'client_event_id', _cid,
        'result', 'forbidden'
      ));
      continue;
    end if;

    select e.result into _existing
    from public.check_in_events e
    where e.client_event_id = _cid;

    if found then
      _results := _results || jsonb_build_array(jsonb_build_object(
        'client_event_id', _cid,
        'result', _existing
      ));
      continue;
    end if;

    select * into _row
    from public.bookings
    where id = _booking_id
    for update;

    if not found or _row.operator_id is distinct from _op or _row.bus_id is distinct from _bus then
      if found and (_admin or public.is_operator_member(_row.operator_id)) then
        insert into public.check_in_events (
          booking_id, operator_id, client_event_id, device_id, conductor_user_id,
          scanned_at, ticket_rev, result
        ) values (
          _booking_id, _row.operator_id, _cid, _device, _uid,
          _scanned, _rev, 'rejected_wrong_trip'
        );
      end if;
      _results := _results || jsonb_build_array(jsonb_build_object(
        'client_event_id', _cid,
        'result', 'rejected_wrong_trip'
      ));
      continue;
    end if;

    if _row.travel_date is null
       or _row.travel_date < _today - 1
       or _row.travel_date > _today then
      insert into public.check_in_events (
        booking_id, operator_id, client_event_id, device_id, conductor_user_id,
        scanned_at, ticket_rev, result
      ) values (
        _booking_id, _op, _cid, _device, _uid, _scanned, _rev, 'rejected_wrong_trip'
      );
      _results := _results || jsonb_build_array(jsonb_build_object(
        'client_event_id', _cid,
        'result', 'rejected_wrong_trip'
      ));
      continue;
    end if;

    if _row.ticket_rev is distinct from _rev then
      insert into public.check_in_events (
        booking_id, operator_id, client_event_id, device_id, conductor_user_id,
        scanned_at, ticket_rev, result
      ) values (
        _booking_id, _op, _cid, _device, _uid, _scanned, _rev, 'rejected_rev'
      );
      _results := _results || jsonb_build_array(jsonb_build_object(
        'client_event_id', _cid,
        'result', 'rejected_rev'
      ));
      continue;
    end if;

    if _row.status = 'Checked-in' then
      _result := 'duplicate';
    elsif _row.status = 'Confirmed' then
      _result := 'accepted';
    else
      _result := 'conflict';
    end if;

    begin
      insert into public.check_in_events (
        booking_id, operator_id, client_event_id, device_id, conductor_user_id,
        scanned_at, ticket_rev, result
      ) values (
        _booking_id, _op, _cid, _device, _uid, _scanned, _rev, _result
      );

      if _result = 'accepted' then
        update public.bookings
           set status = 'Checked-in'
         where id = _booking_id
           and status = 'Confirmed';
      end if;
    exception
      when unique_violation then
        get stacked diagnostics _constraint = constraint_name;
        if _constraint = 'check_in_events_client_event_id_key' then
          select e.result into _result
          from public.check_in_events e
          where e.client_event_id = _cid;
        else
          _result := 'duplicate';
          insert into public.check_in_events (
            booking_id, operator_id, client_event_id, device_id, conductor_user_id,
            scanned_at, ticket_rev, result
          ) values (
            _booking_id, _op, _cid, _device, _uid, _scanned, _rev, 'duplicate'
          )
          on conflict (client_event_id) do nothing;
        end if;
    end;

    _results := _results || jsonb_build_array(jsonb_build_object(
      'client_event_id', _cid,
      'result', _result
    ));
  end loop;

  return jsonb_build_object('results', _results);
end;
$$;

-- ---------------------------------------------------------------------------
-- Roles. An owner may assign a conductor for their operator and nothing else.
-- ---------------------------------------------------------------------------

drop function if exists public.set_user_role(uuid, text);

create or replace function public.set_user_role(
  _user_id uuid,
  _role text,
  _operator_id uuid default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  _owned integer;
begin
  if (select auth.uid()) is null then
    raise exception 'You must be signed in';
  end if;

  if not public.is_admin() then
    if _role is distinct from 'conductor' then
      raise exception 'Forbidden';
    end if;
    if _operator_id is null then
      select count(*) into _owned
      from public.operator_members
      where user_id = (select auth.uid())
        and role = 'owner';
      if _owned <> 1 then
        raise exception 'An operator is required';
      end if;
      select operator_id into _operator_id
      from public.operator_members
      where user_id = (select auth.uid())
        and role = 'owner'
      order by operator_id
      limit 1;
    end if;
    perform public.grant_conductor(_user_id, _operator_id);
    return;
  end if;

  if _role is distinct from 'conductor' then
    delete from public.operator_members
     where user_id = _user_id
       and role = 'conductor';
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
    update public.profiles
       set role = 'passenger',
           operator_id = case
             when exists (
               select 1
               from public.operator_members
               where user_id = _user_id
                 and role = 'owner'
             ) then operator_id
             else null
           end
     where user_id = _user_id;
  elsif _role = 'conductor' then
    if _operator_id is null then
      raise exception 'An operator is required to assign a conductor';
    end if;
    delete from public.user_roles
     where user_id = _user_id and role = 'admin'::public.app_role;
    perform public.grant_conductor(_user_id, _operator_id);
  else
    raise exception 'Unsupported role';
  end if;
end;
$$;

create or replace function public.invite_conductor(_phone text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  _op uuid;
  _digits text;
  _matches integer;
  _uid uuid;
  _name text;
begin
  if (select auth.uid()) is null then
    raise exception 'You must be signed in';
  end if;

  select operator_id into _op
  from public.operator_members
  where user_id = (select auth.uid())
    and role = 'owner'
  order by operator_id
  limit 1;

  if _op is null then
    raise exception 'Only an operator owner can add a conductor';
  end if;

  _digits := right(regexp_replace(coalesce(_phone, ''), '[^0-9]', '', 'g'), 9);
  if char_length(_digits) < 9 then
    raise exception 'Enter a full phone number';
  end if;

  select count(*) into _matches
  from public.profiles
  where char_length(regexp_replace(coalesce(phone, ''), '[^0-9]', '', 'g')) >= 9
    and right(regexp_replace(coalesce(phone, ''), '[^0-9]', '', 'g'), 9) = _digits;

  if _matches = 0 then
    raise exception 'No Voya account uses that phone. They need to sign up first.';
  end if;
  if _matches > 1 then
    raise exception 'More than one account uses that phone';
  end if;

  select user_id, full_name into _uid, _name
  from public.profiles
  where char_length(regexp_replace(coalesce(phone, ''), '[^0-9]', '', 'g')) >= 9
    and right(regexp_replace(coalesce(phone, ''), '[^0-9]', '', 'g'), 9) = _digits;

  perform public.grant_conductor(_uid, _op);

  return jsonb_build_object(
    'ok', true,
    'user_id', _uid,
    'full_name', coalesce(_name, '')
  );
end;
$$;

-- ---------------------------------------------------------------------------
-- Grants. apply_check_in and grant_conductor are not client RPCs.
-- ---------------------------------------------------------------------------

revoke all on function public.is_operator_owner(uuid) from public, anon;
grant execute on function public.is_operator_owner(uuid) to authenticated;

revoke all on function public.grant_conductor(uuid, uuid) from public, anon, authenticated;
revoke all on function public.apply_check_in(uuid, text, date) from public, anon, authenticated;

-- The role that owns the security-definer callers must be allowed to execute
-- these internal helpers. Clients stay revoked above.
do $$
begin
  execute format(
    'grant execute on function public.grant_conductor(uuid, uuid) to %I',
    current_user
  );
  execute format(
    'grant execute on function public.apply_check_in(uuid, text, date) to %I',
    current_user
  );
end $$;

revoke all on function public.check_in_booking(uuid, text, date) from public, anon;
grant execute on function public.check_in_booking(uuid, text, date) to authenticated;

revoke all on function public.check_in_by_reference(text, text, date) from public, anon;
grant execute on function public.check_in_by_reference(text, text, date) to authenticated;

revoke all on function public.conductor_manifest(uuid, date) from public, anon;
grant execute on function public.conductor_manifest(uuid, date) to authenticated;

revoke all on function public.sync_check_ins(jsonb) from public, anon;
grant execute on function public.sync_check_ins(jsonb) to authenticated;

revoke all on function public.set_user_role(uuid, text, uuid) from public, anon;
grant execute on function public.set_user_role(uuid, text, uuid) to authenticated;

revoke all on function public.invite_conductor(text) from public, anon;
grant execute on function public.invite_conductor(text) to authenticated;
