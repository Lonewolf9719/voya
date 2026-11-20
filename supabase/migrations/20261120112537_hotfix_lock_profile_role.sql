-- Hotfix already applied on the live project as hotfix_lock_profile_role.
-- Kept here so the repo matches production. Safe to re-run.
-- anon has no INSERT/UPDATE on profiles. Authenticated may UPDATE only the
-- columns granted below, and INSERT only the columns granted below.
-- guard_profile_privileged_columns forces passenger/NULL operator on insert
-- for everyone except service_role, table owners, and is_admin(). A user may
-- set their own role to operator only when they already own that operator.

revoke insert, update on table public.profiles from anon, authenticated;

grant update (full_name, phone, email, avatar_url, updated_at, role, operator_id)
  on table public.profiles to authenticated;
-- role/operator_id stay updatable at the grant level so an admin session can
-- still change them. The trigger below is what actually rejects non-admins.
grant insert (user_id, full_name, phone, email, avatar_url)
  on table public.profiles to authenticated;

create or replace function public.guard_profile_privileged_columns()
returns trigger
language plpgsql
security invoker
set search_path = public
as $$
declare
  _privileged boolean;
begin
  _privileged := coalesce(auth.role(), '') = 'service_role'
              or current_user in ('postgres', 'supabase_admin', 'service_role', 'supabase_auth_admin')
              or coalesce(public.is_admin(), false);

  if _privileged then
    return new;
  end if;

  if tg_op = 'INSERT' then
    new.role := 'passenger';
    new.operator_id := null;
    return new;
  end if;

  -- UPDATE by a non-admin
  if new.id is distinct from old.id or new.user_id is distinct from old.user_id then
    raise exception 'Not allowed to change profile ownership' using errcode = '42501';
  end if;

  if new.role is distinct from old.role or new.operator_id is distinct from old.operator_id then
    -- Narrow exception: a user who is a verified OWNER of an operator (operator_members)
    -- may link their own profile to that operator as role 'operator'.
    if new.role = 'operator'
       and new.operator_id is not null
       and old.user_id = auth.uid()
       and exists (select 1 from public.operator_members om
                   where om.user_id = auth.uid()
                     and om.operator_id = new.operator_id
                     and om.role = 'owner') then
      return new;
    end if;
    raise exception 'Only an admin can change role or operator_id' using errcode = '42501';
  end if;

  return new;
end;
$$;

revoke all on function public.guard_profile_privileged_columns() from public, anon, authenticated;

drop trigger if exists guard_profile_privileged_columns on public.profiles;
create trigger guard_profile_privileged_columns
  before insert or update on public.profiles
  for each row execute function public.guard_profile_privileged_columns();
