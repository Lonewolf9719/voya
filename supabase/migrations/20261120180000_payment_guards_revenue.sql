-- Payment hold cap, webhook idempotency, and admin revenue.
-- Safe to re-run. Does not rename live columns. Title Case statuses stay.
-- Apply after 20261120160000_security_booking_assistant.sql.

alter table public.bookings
  add column if not exists payment_attempt_count integer not null default 0;

create table if not exists public.payment_webhook_events (
  transaction_id text primary key,
  booking_id uuid not null references public.bookings(id) on delete cascade,
  event text not null,
  applied_at timestamptz not null default now()
);

alter table public.payment_webhook_events enable row level security;
revoke all on table public.payment_webhook_events from public, anon, authenticated;

-- At most 3 touches per booking. Each touch refreshes the 20-minute hold.
-- A retry after Payment Failed takes the seats back when they are free.
create or replace function public.touch_payment_attempt(
  _booking_id uuid,
  _transaction_id text default null
)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  _row public.bookings%rowtype;
  _seats text[];
  _seat text;
  _cap integer := 3;
begin
  select * into _row
  from public.bookings
  where id = _booking_id
    and user_id = (select auth.uid())
  for update;

  if not found then
    raise exception 'Booking is not awaiting payment';
  end if;
  if _row.status not in ('Pending Payment', 'Payment Failed') then
    raise exception 'Booking is not awaiting payment';
  end if;
  if coalesce(_row.payment_attempt_count, 0) >= _cap then
    raise exception 'Payment attempts for this booking are capped';
  end if;

  if not exists (
    select 1 from public.booking_seats where booking_id = _booking_id
  ) then
    select coalesce(array_agg(distinct seat), '{}'::text[]) into _seats
    from (
      select upper(trim(coalesce(p->>'seatNumber', p->>'seat_number', ''))) as seat
      from jsonb_array_elements(
        case
          when jsonb_typeof(_row.passengers) = 'array' then _row.passengers
          else '[]'::jsonb
        end
      ) p
      where coalesce(trim(coalesce(p->>'seatNumber', p->>'seat_number', '')), '') <> ''
      union
      select upper(trim(s))
      from unnest(string_to_array(coalesce(_row.seat_number, ''), ',')) s
      where coalesce(trim(s), '') <> ''
    ) seats;

    if _seats is null or array_length(_seats, 1) is null then
      raise exception 'This booking has no seats to hold';
    end if;

    begin
      foreach _seat in array _seats loop
        insert into public.booking_seats (booking_id, bus_id, travel_date, seat_number)
        values (
          _row.id,
          _row.bus_id,
          coalesce(_row.travel_date, _row.booked_at::date),
          _seat
        );
      end loop;
    exception
      when unique_violation then
        raise exception 'Seat has just been taken';
    end;
  end if;

  update public.bookings
     set payment_initiated_at = now(),
         payment_transaction_id = coalesce(nullif(btrim(coalesce(_transaction_id, '')), ''), payment_transaction_id),
         payment_attempt_count = coalesce(payment_attempt_count, 0) + 1
   where id = _booking_id;
end;
$$;

revoke all on function public.touch_payment_attempt(uuid, text) from public, anon;
grant execute on function public.touch_payment_attempt(uuid, text) to authenticated;

-- Service-role webhook applier. First event for a transaction_id wins.
-- A failure cannot move Confirmed / Checked-in / Completed backwards.
-- A success cannot confirm Cancelled or a hold older than 20 minutes.
create or replace function public.apply_payment_webhook(
  _booking_id uuid,
  _transaction_id text,
  _event text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  _row public.bookings%rowtype;
  _inserted integer;
  _expired boolean;
  _fresh_retry boolean;
begin
  if _event not in ('payment.success', 'payment.failed') then
    return jsonb_build_object('ok', true, 'ignored', true, 'reason', 'unsupported_event');
  end if;
  if coalesce(btrim(_transaction_id), '') = '' then
    raise exception 'transaction_id is required';
  end if;

  select * into _row
  from public.bookings
  where id = _booking_id
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'error', 'not_found');
  end if;

  insert into public.payment_webhook_events (transaction_id, booking_id, event)
  values (btrim(_transaction_id), _booking_id, _event)
  on conflict (transaction_id) do nothing;
  get diagnostics _inserted = row_count;

  if _inserted = 0 then
    return jsonb_build_object(
      'ok', true,
      'duplicate', true,
      'status', _row.status
    );
  end if;

  _expired := _row.status = 'Pending Payment'
    and now() - coalesce(_row.payment_initiated_at, _row.booked_at) >= interval '20 minutes';
  _fresh_retry := _row.status = 'Payment Failed'
    and _row.payment_initiated_at is not null
    and now() - _row.payment_initiated_at < interval '20 minutes';

  if _event = 'payment.failed' then
    if _row.status in ('Confirmed', 'Checked-in', 'Completed') then
      return jsonb_build_object(
        'ok', true, 'ignored', true, 'reason', 'already_paid', 'status', _row.status
      );
    end if;
    if _row.status in ('Cancelled', 'No-show', 'Refunded') then
      return jsonb_build_object(
        'ok', true, 'ignored', true, 'reason', 'not_payable', 'status', _row.status
      );
    end if;
    update public.bookings
       set status = 'Payment Failed',
           payment_transaction_id = btrim(_transaction_id)
     where id = _booking_id
       and status in ('Pending Payment', 'Payment Failed');
    delete from public.booking_seats where booking_id = _booking_id;
    return jsonb_build_object('ok', true, 'status', 'Payment Failed');
  end if;

  if _row.status in ('Confirmed', 'Checked-in', 'Completed') then
    return jsonb_build_object(
      'ok', true, 'ignored', true, 'reason', 'already_paid', 'status', _row.status
    );
  end if;

  if _row.status = 'Cancelled' or _row.status in ('No-show', 'Refunded') or _expired or (
    _row.status = 'Payment Failed' and not _fresh_retry
  ) then
    if _expired then
      update public.bookings
         set status = 'Payment Failed'
       where id = _booking_id
         and status = 'Pending Payment';
      delete from public.booking_seats where booking_id = _booking_id;
    end if;
    return jsonb_build_object(
      'ok', true,
      'ignored', true,
      'reason', case when _expired or _row.status = 'Payment Failed' then 'expired_hold' else 'not_payable' end,
      'status', case when _expired then 'Payment Failed' else _row.status end
    );
  end if;

  if _row.status not in ('Pending Payment', 'Payment Failed') then
    return jsonb_build_object(
      'ok', true, 'ignored', true, 'reason', 'not_payable', 'status', _row.status
    );
  end if;

  update public.bookings
     set status = 'Confirmed',
         payment_transaction_id = btrim(_transaction_id)
   where id = _booking_id
     and status in ('Pending Payment', 'Payment Failed');

  return jsonb_build_object('ok', true, 'status', 'Confirmed');
end;
$$;

revoke all on function public.apply_payment_webhook(uuid, text, text) from public, anon, authenticated;
grant execute on function public.apply_payment_webhook(uuid, text, text) to service_role;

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
    'totalRevenue', (
      select coalesce(sum(
        b.bus_price * case
          when jsonb_typeof(b.passengers) = 'array' and jsonb_array_length(b.passengers) > 0
          then jsonb_array_length(b.passengers)
          else 1
        end
      ), 0)::bigint
      from public.bookings b
      where b.status in ('Confirmed', 'Completed', 'Checked-in')
    ),
    'activeOperators', (select count(*)::int from public.operators where is_active = true),
    'totalOperators', (select count(*)::int from public.operators),
    'activeRoutes', (select count(*)::int from public.bus_schedules where is_active = true)
  ) into result;

  return result;
end;
$$;

grant execute on function public.get_admin_stats() to authenticated;
