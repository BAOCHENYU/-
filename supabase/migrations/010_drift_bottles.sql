-- 010_drift_bottles.sql
-- 多人漂流瓶：信件 + 留言（需登录；匿名登录或邮箱登录均可）

create extension if not exists "uuid-ossp";

-- 信件（所有人可读，作者可删）
create table if not exists public.drift_bottles (
  id uuid primary key default uuid_generate_v4(),
  author_user_id uuid not null references auth.users(id) on delete cascade,
  author_display_name text not null default '' check (char_length(author_display_name) <= 32),
  title text not null default '' check (char_length(title) <= 40),
  content text not null check (char_length(content) between 1 and 2000),
  created_at timestamptz not null default now()
);

create index if not exists drift_bottles_created_at_idx on public.drift_bottles (created_at desc);
create index if not exists drift_bottles_author_idx on public.drift_bottles (author_user_id);

-- 留言（挂在某只瓶下）
create table if not exists public.drift_bottle_comments (
  id uuid primary key default uuid_generate_v4(),
  bottle_id uuid not null references public.drift_bottles(id) on delete cascade,
  author_user_id uuid not null references auth.users(id) on delete cascade,
  author_display_name text not null default '' check (char_length(author_display_name) <= 32),
  body text not null check (char_length(body) between 1 and 600),
  created_at timestamptz not null default now()
);

create index if not exists drift_bottle_comments_bottle_created_idx
  on public.drift_bottle_comments (bottle_id, created_at asc);

-- 列表用视图：附带留言条数（避免 N+1）
create or replace view public.drift_bottles_public as
select
  b.id,
  b.author_user_id,
  b.author_display_name,
  b.title,
  b.content,
  b.created_at,
  (
    select count(*)::int
    from public.drift_bottle_comments c
    where c.bottle_id = b.id
  ) as comment_count
from public.drift_bottles b;

-- RLS
alter table public.drift_bottles enable row level security;
alter table public.drift_bottle_comments enable row level security;

drop policy if exists drift_bottles_select_authenticated on public.drift_bottles;
create policy drift_bottles_select_authenticated on public.drift_bottles
for select to authenticated
using (true);

drop policy if exists drift_bottles_insert_self on public.drift_bottles;
create policy drift_bottles_insert_self on public.drift_bottles
for insert to authenticated
with check (auth.uid() = author_user_id);

drop policy if exists drift_bottles_delete_self on public.drift_bottles;
create policy drift_bottles_delete_self on public.drift_bottles
for delete to authenticated
using (auth.uid() = author_user_id);

drop policy if exists drift_bottle_comments_select_authenticated on public.drift_bottle_comments;
create policy drift_bottle_comments_select_authenticated on public.drift_bottle_comments
for select to authenticated
using (true);

drop policy if exists drift_bottle_comments_insert_self on public.drift_bottle_comments;
create policy drift_bottle_comments_insert_self on public.drift_bottle_comments
for insert to authenticated
with check (auth.uid() = author_user_id);

drop policy if exists drift_bottle_comments_delete_self on public.drift_bottle_comments;
create policy drift_bottle_comments_delete_self on public.drift_bottle_comments
for delete to authenticated
using (auth.uid() = author_user_id);

-- 随机捞一只「别人的」瓶子（若只有自己或没有数据则返回空）
create or replace function public.pick_random_drift_bottle()
returns setof public.drift_bottles
language sql
stable
security invoker
set search_path = public
as $$
  select *
  from public.drift_bottles
  where author_user_id <> auth.uid()
  order by random()
  limit 1;
$$;

grant execute on function public.pick_random_drift_bottle() to authenticated;

grant select, insert, delete on table public.drift_bottles to authenticated;
grant select, insert, delete on table public.drift_bottle_comments to authenticated;
grant select on table public.drift_bottles_public to authenticated;

-- Realtime：也可在 Supabase Dashboard → Database → Replication 里手动勾选表
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'drift_bottles'
  ) then
    alter publication supabase_realtime add table public.drift_bottles;
  end if;
end
$$;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'drift_bottle_comments'
  ) then
    alter publication supabase_realtime add table public.drift_bottle_comments;
  end if;
end
$$;

