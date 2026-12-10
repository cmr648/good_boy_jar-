-- Good Boy Jar: run this once in Supabase > SQL Editor > New query > Run.
-- Everything lives in one table. Nobody can read it directly; the app can only
-- reach a jar through the functions below, and only by knowing its code.

create table if not exists public.items (
  jar        text not null,
  id         text not null,
  kind       text not null,
  data       jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (jar, id)
);

alter table public.items enable row level security;
revoke all on public.items from anon, authenticated;

create or replace function public.jar_get(p_jar text)
returns table (id text, kind text, data jsonb)
language sql security definer set search_path = public as $$
  select i.id, i.kind, i.data from public.items i where i.jar = upper(p_jar);
$$;

create or replace function public.jar_put(p_jar text, p_id text, p_kind text, p_data jsonb)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if length(p_jar) < 6 or length(p_jar) > 12 or length(p_id) > 80
     or p_kind not in ('meta','members','tx','tasks','rewards')
     or pg_column_size(p_data) > 20000 then
    raise exception 'bad input';
  end if;
  if p_kind <> 'meta' and not exists (select 1 from public.items where jar = upper(p_jar) and id = 'meta') then
    raise exception 'no such jar';
  end if;
  insert into public.items (jar, id, kind, data)
  values (upper(p_jar), p_id, p_kind, p_data)
  on conflict (jar, id) do update set data = excluded.data, kind = excluded.kind, updated_at = now();
end $$;

create or replace function public.jar_del(p_jar text, p_id text)
returns void
language sql security definer set search_path = public as $$
  delete from public.items where jar = upper(p_jar) and id = p_id and id <> 'meta';
$$;

revoke all on function public.jar_get(text), public.jar_put(text, text, text, jsonb), public.jar_del(text, text) from public;
grant execute on function public.jar_get(text), public.jar_put(text, text, text, jsonb), public.jar_del(text, text) to anon, authenticated;
