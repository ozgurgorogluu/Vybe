-- VYBE AI Creator Studio schema
-- Applied to project vbakndamroxsuwdiguxz on 2026-12-20.
-- Admin authorization is restricted to the VYBE owner auth.uid().

alter table public.profiles
  add column if not exists is_ai_creator boolean not null default false,
  add column if not exists ai_creator_category text,
  add column if not exists ai_disclosure text not null default 'AI ile oluşturulmuş sanal içerik üreticisi';

create table if not exists public.ai_creators (
  id uuid primary key default gen_random_uuid(),
  display_name text not null check (char_length(display_name) between 2 and 60),
  username text not null unique check (username ~ '^[a-zA-Z0-9_.]{3,24}$'),
  bio text not null default '' check (char_length(bio) <= 240),
  category text not null,
  avatar_url text,
  avatar_path text,
  profile_id uuid unique references public.profiles(id) on delete set null,
  status text not null default 'draft' check (status in ('draft','active','paused')),
  created_by uuid not null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.ai_creator_content (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid not null references public.ai_creators(id) on delete cascade,
  caption text not null default '' check (char_length(caption) <= 2200),
  media_url text,
  media_path text,
  media_type text not null default 'video' check (media_type in ('video','image')),
  status text not null default 'draft' check (status in ('draft','published','archived')),
  published_post_id uuid references public.posts(id) on delete set null,
  created_by uuid not null default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  published_at timestamptz
);

create index if not exists ai_creators_status_created_idx on public.ai_creators(status, created_at desc);
create index if not exists ai_creator_content_queue_idx on public.ai_creator_content(status, created_at desc);
create index if not exists ai_creator_content_creator_idx on public.ai_creator_content(creator_id, created_at desc);

alter table public.ai_creators enable row level security;
alter table public.ai_creator_content enable row level security;
grant select, insert, update, delete on public.ai_creators to authenticated;
grant select, insert, update, delete on public.ai_creator_content to authenticated;

drop policy if exists "VYBE owner manages AI creators" on public.ai_creators;
create policy "VYBE owner manages AI creators" on public.ai_creators for all to authenticated
using ((select auth.uid()) = '15965456-2faa-48b6-99e5-d4f395400368'::uuid)
with check ((select auth.uid()) = '15965456-2faa-48b6-99e5-d4f395400368'::uuid);

drop policy if exists "VYBE owner manages AI creator content" on public.ai_creator_content;
create policy "VYBE owner manages AI creator content" on public.ai_creator_content for all to authenticated
using ((select auth.uid()) = '15965456-2faa-48b6-99e5-d4f395400368'::uuid)
with check ((select auth.uid()) = '15965456-2faa-48b6-99e5-d4f395400368'::uuid);

drop policy if exists "VYBE owner manages AI creator profiles" on public.profiles;
create policy "VYBE owner manages AI creator profiles" on public.profiles for all to authenticated
using ((select auth.uid()) = '15965456-2faa-48b6-99e5-d4f395400368'::uuid and is_ai_creator = true)
with check ((select auth.uid()) = '15965456-2faa-48b6-99e5-d4f395400368'::uuid and is_ai_creator = true);

drop policy if exists "VYBE owner publishes AI creator reels" on public.posts;
create policy "VYBE owner publishes AI creator reels" on public.posts for insert to authenticated
with check ((select auth.uid()) = '15965456-2faa-48b6-99e5-d4f395400368'::uuid
  and exists (select 1 from public.profiles p where p.id = author_id and p.is_ai_creator = true));

drop policy if exists "VYBE owner updates AI creator reels" on public.posts;
create policy "VYBE owner updates AI creator reels" on public.posts for update to authenticated
using ((select auth.uid()) = '15965456-2faa-48b6-99e5-d4f395400368'::uuid
  and exists (select 1 from public.profiles p where p.id = author_id and p.is_ai_creator = true))
with check ((select auth.uid()) = '15965456-2faa-48b6-99e5-d4f395400368'::uuid
  and exists (select 1 from public.profiles p where p.id = author_id and p.is_ai_creator = true));

drop policy if exists "VYBE owner deletes AI creator reels" on public.posts;
create policy "VYBE owner deletes AI creator reels" on public.posts for delete to authenticated
using ((select auth.uid()) = '15965456-2faa-48b6-99e5-d4f395400368'::uuid
  and exists (select 1 from public.profiles p where p.id = author_id and p.is_ai_creator = true));
