begin;

-- Organizer assignments are separate from members' RSVP and EXCON duties.
create table public.event_attendee_roles (
  event_id uuid not null references public.events(id) on delete cascade,
  member_id uuid not null references public.profiles(id) on delete cascade,
  role text not null check (role in ('participant', 'instructor')),
  primary key (event_id, member_id)
);

create index event_attendee_roles_member_idx
  on public.event_attendee_roles (member_id);

alter table public.event_attendee_roles enable row level security;
revoke all on public.event_attendee_roles from public, anon, authenticated;
grant select, insert, delete, update (role) on public.event_attendee_roles to authenticated;

create schema if not exists private;

create function private.can_manage_event_attendee_roles(p_event_id uuid)
returns boolean language sql stable security invoker set search_path = ''
as $$
  select exists (
    select 1 from public.profiles actor
    where actor.id = (select auth.uid()) and actor.membership_status = 'approved'
  ) and exists (
    select 1 from public.events event
    where event.id = p_event_id
      and event.event_type is distinct from 'alert'
      and (event.created_by = (select auth.uid()) or exists (
        select 1 from public.member_roles actor_role
        where actor_role.member_id = (select auth.uid()) and actor_role.role = 'admin'
      ))
  );
$$;

revoke all on function private.can_manage_event_attendee_roles(uuid)
  from public, anon, authenticated;
grant execute on function private.can_manage_event_attendee_roles(uuid)
  to authenticated;

create policy approved_members_read_event_attendee_roles on public.event_attendee_roles
for select to authenticated using (
  exists (select 1 from public.profiles actor
          where actor.id = (select auth.uid()) and actor.membership_status = 'approved')
  and exists (select 1 from public.events event where event.id = event_attendee_roles.event_id)
);

create policy organizers_manage_event_attendee_roles on public.event_attendee_roles
for all to authenticated
using (private.can_manage_event_attendee_roles(event_id))
with check (
  private.can_manage_event_attendee_roles(event_id)
  and exists (select 1 from public.profiles target
              where target.id = event_attendee_roles.member_id
                and target.membership_status = 'approved')
);

commit;
