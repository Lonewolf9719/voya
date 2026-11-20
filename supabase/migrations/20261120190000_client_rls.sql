-- Selects the app and admin portal make that earlier policies do not cover.
-- Apply after 20261120180000_payment_guards_revenue.sql. Safe to re-run.
-- Policies are permissive, so an existing live policy is left in place.

grant select on table public.profiles to authenticated;
grant select on table public.operators to authenticated;
grant select on table public.bus_schedules to authenticated;
grant select on table public.bookings to authenticated;
grant select, insert, update, delete on table public.device_tokens to authenticated;

drop policy if exists "Admins can view all profiles" on public.profiles;
create policy "Admins can view all profiles"
  on public.profiles for select to authenticated
  using (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "Operators can view staff profiles" on public.profiles;
create policy "Operators can view staff profiles"
  on public.profiles for select to authenticated
  using (
    operator_id is not null
    and public.is_operator_member(operator_id)
  );

drop policy if exists "Admins can view all operators" on public.operators;
create policy "Admins can view all operators"
  on public.operators for select to authenticated
  using (public.has_role((select auth.uid()), 'admin'::public.app_role));

drop policy if exists "Members can view their operator" on public.operators;
create policy "Members can view their operator"
  on public.operators for select to authenticated
  using (public.is_operator_member(id));

drop policy if exists "Operators can view their bookings" on public.bookings;
create policy "Operators can view their bookings"
  on public.bookings for select to authenticated
  using (public.is_operator_member(operator_id));

drop policy if exists "Operators can view their schedules" on public.bus_schedules;
create policy "Operators can view their schedules"
  on public.bus_schedules for select to authenticated
  using (public.is_operator_member(operator_id));
