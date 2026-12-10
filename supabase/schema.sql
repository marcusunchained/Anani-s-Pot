-- ============================================================================
-- ANASI'S POT — COMPLETE PRODUCTION SUPABASE SCHEMA (IDEMPOTENT MIGRATION)
-- Run this script in the Supabase SQL Editor.
-- ============================================================================

create extension if not exists pgcrypto;

-- 1. Custom Enums
do $$ begin
  create type public.user_role as enum ('reader', 'creator', 'admin');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.series_format as enum ('manga', 'comic', 'webtoon');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.reading_direction as enum ('rtl', 'ltr', 'vertical');
exception when duplicate_object then null; end $$;

-- 2. User Profiles (1-to-1 with auth.users)
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique not null check (char_length(username) >= 3),
  display_name text,
  avatar_url text,
  role public.user_role not null default 'reader',
  taste_preferences jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

alter table public.profiles
  add column if not exists taste_preferences jsonb not null default '{}'::jsonb;

-- 3. Comic, Manga & Webtoon Series
create table if not exists public.series (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  slug text unique not null,
  synopsis text,
  format public.series_format not null default 'manga',
  reading_direction public.reading_direction not null default 'rtl',
  genres text[] not null default '{}',
  cover_path text,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 4. Chapters
create table if not exists public.chapters (
  id uuid primary key default gen_random_uuid(),
  series_id uuid not null references public.series(id) on delete cascade,
  chapter_number numeric(6,2) not null,
  title text,
  is_published boolean not null default true,
  published_at timestamptz not null default now(),
  unique (series_id, chapter_number)
);

-- 5. Individual Chapter Pages
create table if not exists public.pages (
  id uuid primary key default gen_random_uuid(),
  chapter_id uuid not null references public.chapters(id) on delete cascade,
  page_number int not null check (page_number > 0),
  image_path text not null,
  width int,
  height int,
  unique (chapter_id, page_number)
);

-- 6. Reader Bookmarks
create table if not exists public.bookmarks (
  user_id uuid not null references public.profiles(id) on delete cascade,
  series_id uuid not null references public.series(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, series_id)
);

-- 7. Per-User Reading Progress
create table if not exists public.reading_progress (
  user_id uuid not null references public.profiles(id) on delete cascade,
  chapter_id uuid not null references public.chapters(id) on delete cascade,
  last_page_read int not null default 1,
  is_completed boolean not null default false,
  updated_at timestamptz not null default now(),
  primary key (user_id, chapter_id)
);

-- 8. 5-Star Series Ratings
create table if not exists public.series_ratings (
  series_id uuid not null references public.series(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  rating smallint not null check (rating >= 1 and rating <= 5),
  updated_at timestamptz not null default now(),
  primary key (series_id, user_id)
);

-- 9. Collapsible Series & Chapter Comments (Spoiler-Safe + Nested Replies)
create table if not exists public.comments (
  id uuid primary key default gen_random_uuid(),
  series_id uuid not null references public.series(id) on delete cascade,
  chapter_id uuid references public.chapters(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  parent_id uuid references public.comments(id) on delete cascade,
  body text not null check (char_length(trim(body)) > 0),
  is_spoiler boolean not null default false,
  created_at timestamptz not null default now()
);

-- 10. Comment Likes
create table if not exists public.comment_likes (
  comment_id uuid not null references public.comments(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (comment_id, user_id)
);

-- 11. Custom Genres Table (Optional shared registry for Creator-added genres)
create table if not exists public.custom_genres (
  name text primary key check (char_length(trim(name)) >= 2),
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

-- Performance Indexes
create index if not exists idx_series_creator_id on public.series(creator_id);
create index if not exists idx_series_genres on public.series using gin(genres);
create index if not exists idx_chapters_series_id on public.chapters(series_id);
create index if not exists idx_pages_chapter_id on public.pages(chapter_id);
create index if not exists idx_progress_user_id on public.reading_progress(user_id);
create index if not exists idx_ratings_series_id on public.series_ratings(series_id);
create index if not exists idx_comments_series_id on public.comments(series_id);
create index if not exists idx_comments_chapter_id on public.comments(chapter_id);

-- Auto-create profile trigger on auth.users sign-up
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
begin
  insert into public.profiles (id, username, display_name, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'username', 'griot_' || substr(new.id::text, 1, 8)),
    coalesce(new.raw_user_meta_data->>'display_name', new.raw_user_meta_data->>'username', 'Story Lover'),
    case
      when new.raw_user_meta_data->>'want_creator' = 'true' then 'creator'::public.user_role
      else 'reader'::public.user_role
    end
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- Controlled RPC for upgrading a Reader account to Creator
create or replace function public.upgrade_to_creator()
returns void
language plpgsql
security definer set search_path = ''
as $$
begin
  update public.profiles
  set role = 'creator'::public.user_role
  where id = auth.uid() and role = 'reader'::public.user_role;
end;
$$;

-- ============================================================================
-- ROW-LEVEL SECURITY (RLS) POLICIES
-- ============================================================================
alter table public.profiles enable row level security;
alter table public.series enable row level security;
alter table public.chapters enable row level security;
alter table public.pages enable row level security;
alter table public.bookmarks enable row level security;
alter table public.reading_progress enable row level security;
alter table public.series_ratings enable row level security;
alter table public.comments enable row level security;
alter table public.comment_likes enable row level security;
alter table public.custom_genres enable row level security;

-- Profiles
drop policy if exists "Profiles viewable by everyone" on public.profiles;
create policy "Profiles viewable by everyone"
  on public.profiles for select to anon, authenticated using (true);

drop policy if exists "Users update own profile" on public.profiles;
create policy "Users update own profile"
  on public.profiles for update to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- Series
drop policy if exists "Public view published series" on public.series;
create policy "Public view published series"
  on public.series for select to anon, authenticated
  using (is_published = true or creator_id = (select auth.uid()));

drop policy if exists "Creators insert own series" on public.series;
create policy "Creators insert own series"
  on public.series for insert to authenticated
  with check (
    creator_id = (select auth.uid())
    and exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and role in ('creator', 'admin')
    )
  );

drop policy if exists "Creators update own series" on public.series;
create policy "Creators update own series"
  on public.series for update to authenticated
  using (creator_id = (select auth.uid()))
  with check (creator_id = (select auth.uid()));

drop policy if exists "Creators delete own series" on public.series;
create policy "Creators delete own series"
  on public.series for delete to authenticated
  using (creator_id = (select auth.uid()));

-- Chapters
drop policy if exists "View published chapters or own drafts" on public.chapters;
create policy "View published chapters or own drafts"
  on public.chapters for select to anon, authenticated
  using (
    exists (
      select 1 from public.series s
      where s.id = chapters.series_id
        and ((s.is_published = true and chapters.is_published = true)
             or s.creator_id = (select auth.uid()))
    )
  );

drop policy if exists "Creators manage chapters of own series" on public.chapters;
create policy "Creators manage chapters of own series"
  on public.chapters for all to authenticated
  using (
    exists (select 1 from public.series s where s.id = chapters.series_id and s.creator_id = (select auth.uid()))
  )
  with check (
    exists (select 1 from public.series s where s.id = chapters.series_id and s.creator_id = (select auth.uid()))
  );

-- Pages
drop policy if exists "View pages of accessible chapters" on public.pages;
create policy "View pages of accessible chapters"
  on public.pages for select to anon, authenticated
  using (
    exists (
      select 1 from public.chapters c
      join public.series s on s.id = c.series_id
      where c.id = pages.chapter_id
        and ((s.is_published = true and c.is_published = true)
             or s.creator_id = (select auth.uid()))
    )
  );

drop policy if exists "Creators manage pages of own series" on public.pages;
create policy "Creators manage pages of own series"
  on public.pages for all to authenticated
  using (
    exists (
      select 1 from public.chapters c
      join public.series s on s.id = c.series_id
      where c.id = pages.chapter_id and s.creator_id = (select auth.uid())
    )
  )
  with check (
    exists (
      select 1 from public.chapters c
      join public.series s on s.id = c.series_id
      where c.id = pages.chapter_id and s.creator_id = (select auth.uid())
    )
  );

-- Bookmarks & Progress
drop policy if exists "Users manage own bookmarks" on public.bookmarks;
create policy "Users manage own bookmarks"
  on public.bookmarks for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users manage own reading progress" on public.reading_progress;
create policy "Users manage own reading progress"
  on public.reading_progress for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Ratings
drop policy if exists "Ratings viewable by everyone" on public.series_ratings;
create policy "Ratings viewable by everyone"
  on public.series_ratings for select to anon, authenticated using (true);

drop policy if exists "Users manage own ratings" on public.series_ratings;
create policy "Users manage own ratings"
  on public.series_ratings for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Comments & Likes
drop policy if exists "Comments viewable by everyone" on public.comments;
create policy "Comments viewable by everyone"
  on public.comments for select to anon, authenticated using (true);

drop policy if exists "Authenticated users post comments" on public.comments;
create policy "Authenticated users post comments"
  on public.comments for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users delete own comments" on public.comments;
create policy "Users delete own comments"
  on public.comments for delete to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Comment likes viewable by everyone" on public.comment_likes;
create policy "Comment likes viewable by everyone"
  on public.comment_likes for select to anon, authenticated using (true);

drop policy if exists "Users manage own comment likes" on public.comment_likes;
create policy "Users manage own comment likes"
  on public.comment_likes for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Custom Genres
drop policy if exists "Custom genres viewable by everyone" on public.custom_genres;
create policy "Custom genres viewable by everyone"
  on public.custom_genres for select to anon, authenticated using (true);

drop policy if exists "Creators insert custom genres" on public.custom_genres;
create policy "Creators insert custom genres"
  on public.custom_genres for insert to authenticated
  with check (
    exists (
      select 1 from public.profiles
      where id = (select auth.uid()) and role in ('creator', 'admin')
    )
  );

-- ============================================================================
-- STORAGE BUCKETS & FOLDER-SCOPED POLICIES
-- ============================================================================
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('avatars', 'avatars', true, 2097152, array['image/jpeg', 'image/png', 'image/webp']),
  ('comic-media', 'comic-media', true, 10485760, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do nothing;

drop policy if exists "Public read access for comic media and avatars" on storage.objects;
create policy "Public read access for comic media and avatars"
  on storage.objects for select to anon, authenticated
  using (bucket_id in ('comic-media', 'avatars'));

drop policy if exists "Users upload to own folder" on storage.objects;
create policy "Users upload to own folder"
  on storage.objects for insert to authenticated
  with check (
    bucket_id in ('comic-media', 'avatars')
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "Users update own files" on storage.objects;
create policy "Users update own files"
  on storage.objects for update to authenticated
  using (
    bucket_id in ('comic-media', 'avatars')
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "Users delete own files" on storage.objects;
create policy "Users delete own files"
  on storage.objects for delete to authenticated
  using (
    bucket_id in ('comic-media', 'avatars')
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
