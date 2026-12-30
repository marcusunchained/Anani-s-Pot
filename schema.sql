-- ============================================================================
-- ANASI'S POT — COMPLETE PRODUCTION SUPABASE SCHEMA (UPDATED 2026-12-30)
-- Upgraded from 2026-12-10 baseline. Idempotent: safe to run in Supabase SQL Editor.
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

-- 2. User Profiles (1-to-1 with auth.users, including Creator/Reader shelves & Stripe Connect)
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique not null check (char_length(username) >= 3),
  display_name text,
  avatar_url text,
  role public.user_role not null default 'reader',
  bio text not null default '',
  social_links jsonb not null default '{}'::jsonb,
  top_recommended_reads jsonb not null default '[]'::jsonb,
  favourite_series_ids jsonb not null default '[]'::jsonb,
  read_later_series_ids jsonb not null default '[]'::jsonb,
  reading_history_snapshot jsonb not null default '[]'::jsonb,
  show_reading_history boolean not null default true,
  taste_preferences jsonb not null default '{}'::jsonb,
  stripe_account_id text,
  stripe_charges_enabled boolean not null default false,
  stripe_payouts_enabled boolean not null default false,
  tax_country_code text,
  created_at timestamptz not null default now()
);

alter table public.profiles
  add column if not exists bio text not null default '',
  add column if not exists social_links jsonb not null default '{}'::jsonb,
  add column if not exists top_recommended_reads jsonb not null default '[]'::jsonb,
  add column if not exists favourite_series_ids jsonb not null default '[]'::jsonb,
  add column if not exists read_later_series_ids jsonb not null default '[]'::jsonb,
  add column if not exists reading_history_snapshot jsonb not null default '[]'::jsonb,
  add column if not exists show_reading_history boolean not null default true,
  add column if not exists taste_preferences jsonb not null default '{}'::jsonb,
  add column if not exists stripe_account_id text,
  add column if not exists stripe_charges_enabled boolean not null default false,
  add column if not exists stripe_payouts_enabled boolean not null default false,
  add column if not exists tax_country_code text;

-- 3. Comic, Manga & Webtoon Series (with Age / Content Rating)
create table if not exists public.series (
  id uuid primary key default gen_random_uuid(),
  creator_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  slug text unique not null,
  synopsis text,
  format public.series_format not null default 'manga',
  reading_direction public.reading_direction not null default 'rtl',
  content_rating text not null default 'all_ages' check (content_rating in ('all_ages', 'teen_13', 'mature_18')),
  genres text[] not null default '{}',
  cover_path text,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.series
  add column if not exists content_rating text not null default 'all_ages';

do $$ begin
  alter table public.series
    add constraint series_content_rating_check
    check (content_rating in ('all_ages', 'teen_13', 'mature_18'));
exception when duplicate_object then null; end $$;

-- 4. Chapters (with creator-set pricing fields, free by default)
create table if not exists public.chapters (
  id uuid primary key default gen_random_uuid(),
  series_id uuid not null references public.series(id) on delete cascade,
  chapter_number numeric(6,2) not null,
  title text,
  is_paid boolean not null default false,
  price_cents int not null default 0 check (price_cents >= 0),
  currency text not null default 'gbp' check (char_length(currency) = 3),
  is_published boolean not null default true,
  published_at timestamptz not null default now(),
  unique (series_id, chapter_number)
);

alter table public.chapters
  add column if not exists is_paid boolean not null default false,
  add column if not exists price_cents int not null default 0,
  add column if not exists currency text not null default 'gbp';

do $$ begin
  alter table public.chapters
    add constraint chapters_price_cents_nonneg check (price_cents >= 0);
exception when duplicate_object then null; end $$;

do $$ begin
  alter table public.chapters
    add constraint chapters_currency_len check (char_length(currency) = 3);
exception when duplicate_object then null; end $$;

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

-- 9. Collapsible Series & Chapter Comments (Spoiler-Safe + Content Warnings + Nested Replies)
create table if not exists public.comments (
  id uuid primary key default gen_random_uuid(),
  series_id uuid not null references public.series(id) on delete cascade,
  chapter_id uuid references public.chapters(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  parent_id uuid references public.comments(id) on delete cascade,
  body text not null check (char_length(trim(body)) > 0),
  is_spoiler boolean not null default false,
  content_warning text not null default '',
  created_at timestamptz not null default now()
);

alter table public.comments
  add column if not exists content_warning text not null default '';

-- 10. Comment Likes
create table if not exists public.comment_likes (
  comment_id uuid not null references public.comments(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (comment_id, user_id)
);

-- 10b. Community Comment Reports (Auto-blur at 3 unique user reports)
create table if not exists public.comment_reports (
  comment_id uuid not null references public.comments(id) on delete cascade,
  reporter_id uuid not null references public.profiles(id) on delete cascade,
  reason text not null default 'spam_or_spoiler',
  created_at timestamptz not null default now(),
  primary key (comment_id, reporter_id)
);

-- 11. Custom Genres Table (Optional shared registry for Creator-added genres)
create table if not exists public.custom_genres (
  name text primary key check (char_length(trim(name)) >= 2),
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

-- 12. User Follows (Readers & Creators following both Readers and Creators)
create table if not exists public.user_follows (
  follower_id uuid not null references public.profiles(id) on delete cascade,
  following_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (follower_id, following_id),
  constraint user_follows_no_self check (follower_id <> following_id)
);

-- 13. In-App Notifications (New Chapters, Comment Replies, New Followers)
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  actor_id uuid references public.profiles(id) on delete set null,
  type text not null check (type in ('new_chapter', 'comment_reply', 'new_follower')),
  title text not null,
  message text not null default '',
  target_hash text not null default '',
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

-- 14. Paid Chapter Unlocks (Server / Webhook-Managed Entitlements)
create table if not exists public.chapter_unlocks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  chapter_id uuid not null references public.chapters(id) on delete cascade,
  status text not null default 'active' check (status in ('active', 'refunded', 'disputed')),
  stripe_checkout_session_id text unique,
  stripe_payment_intent_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, chapter_id)
);

-- 15. Idempotent 80/20 Audit Ledger (Platform Fee & HMRC/Reporting Trail)
create table if not exists public.creator_ledger (
  id uuid primary key default gen_random_uuid(),
  stripe_event_id text unique not null,
  stripe_checkout_session_id text,
  stripe_charge_id text,
  creator_id uuid not null references public.profiles(id) on delete restrict,
  buyer_id uuid references public.profiles(id) on delete set null,
  chapter_id uuid references public.chapters(id) on delete set null,
  entry_type text not null check (entry_type in ('sale', 'refund', 'dispute_reversal')),
  currency text not null default 'gbp',
  gross_cents int not null,
  processor_fee_cents int not null default 0,
  platform_fee_20pct_cents int not null default 0,
  creator_net_cents int not null default 0,
  occurred_at timestamptz not null default now()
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
create index if not exists idx_comment_reports_comment_id on public.comment_reports(comment_id);
create index if not exists idx_user_follows_follower_id on public.user_follows(follower_id);
create index if not exists idx_user_follows_following_id on public.user_follows(following_id);
create index if not exists idx_notifications_recipient_created on public.notifications(recipient_id, created_at desc);
create index if not exists idx_chapter_unlocks_user_chapter on public.chapter_unlocks(user_id, chapter_id) where status = 'active';
create index if not exists idx_creator_ledger_creator_occurred on public.creator_ledger(creator_id, occurred_at desc);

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

-- Automatic Comment Profanity Masking (** Replacement) at Database Layer
create or replace function public.mask_comment_profanity()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
declare
  pattern text := '\m(fuck(ing|er|ed|s)?|motherfuck(er|ing|s)?|shit(ty|s|ted)?|bitch(es|ing)?|asshole(s)?|bastard(s)?|dickhead(s)?|cunt(s)?|slut(s)?|whore(s)?|faggot(s)?|fag(s)?|nigger(s)?|nigga(s)?|retard(ed|s)?|kys)\M';
begin
  if new.body is not null then
    new.body := regexp_replace(new.body, pattern, '**', 'gi');
  end if;
  if new.content_warning is not null then
    new.content_warning := regexp_replace(new.content_warning, pattern, '**', 'gi');
  end if;
  return new;
end;
$$;

drop trigger if exists trg_mask_comment_profanity on public.comments;
create trigger trg_mask_comment_profanity
  before insert or update on public.comments
  for each row execute procedure public.mask_comment_profanity();

-- Auto-blur reported comments after 3 unique reports
create or replace function public.auto_blur_reported_comment()
returns trigger
language plpgsql
security definer set search_path = ''
as $$
declare
  report_count int;
begin
  select count(*) into report_count
  from public.comment_reports
  where comment_id = new.comment_id;

  if report_count >= 3 then
    update public.comments
    set is_spoiler = true,
        content_warning = case
          when coalesce(trim(content_warning), '') = '' then 'Auto-blurred: Community Reported'
          else content_warning
        end
    where id = new.comment_id;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_auto_blur_reported_comment on public.comment_reports;
create trigger trg_auto_blur_reported_comment
  after insert on public.comment_reports
  for each row execute procedure public.auto_blur_reported_comment();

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
alter table public.comment_reports enable row level security;
alter table public.custom_genres enable row level security;
alter table public.user_follows enable row level security;
alter table public.notifications enable row level security;
alter table public.chapter_unlocks enable row level security;
alter table public.creator_ledger enable row level security;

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

-- Pages (gated for paid chapters unless creator owner or active unlock exists)
drop policy if exists "View pages of accessible chapters" on public.pages;
create policy "View pages of accessible chapters"
  on public.pages for select to anon, authenticated
  using (
    exists (
      select 1
      from public.chapters c
      join public.series s on s.id = c.series_id
      where c.id = pages.chapter_id
        and (
          s.creator_id = (select auth.uid())
          or (
            s.is_published = true
            and c.is_published = true
            and (
              c.is_paid = false
              or exists (
                select 1 from public.chapter_unlocks u
                where u.chapter_id = c.id
                  and u.user_id = (select auth.uid())
                  and u.status = 'active'
              )
            )
          )
        )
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

drop policy if exists "Users update own comments" on public.comments;
create policy "Users update own comments"
  on public.comments for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "Users delete own comments" on public.comments;
drop policy if exists "Authors creators and admins delete comments" on public.comments;
create policy "Authors creators and admins delete comments"
  on public.comments for delete to authenticated
  using (
    (select auth.uid()) = user_id
    or exists (
      select 1 from public.series s
      where s.id = comments.series_id and s.creator_id = (select auth.uid())
    )
    or exists (
      select 1 from public.profiles p
      where p.id = (select auth.uid()) and p.role = 'admin'
    )
  );

drop policy if exists "Comment likes viewable by everyone" on public.comment_likes;
create policy "Comment likes viewable by everyone"
  on public.comment_likes for select to anon, authenticated using (true);

drop policy if exists "Users manage own comment likes" on public.comment_likes;
create policy "Users manage own comment likes"
  on public.comment_likes for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Comment Reports
drop policy if exists "Users view own comment reports" on public.comment_reports;
create policy "Users view own comment reports"
  on public.comment_reports for select to authenticated
  using ((select auth.uid()) = reporter_id);

drop policy if exists "Authenticated users report comments" on public.comment_reports;
create policy "Authenticated users report comments"
  on public.comment_reports for insert to authenticated
  with check ((select auth.uid()) = reporter_id);

drop policy if exists "Users retract own comment reports" on public.comment_reports;
create policy "Users retract own comment reports"
  on public.comment_reports for delete to authenticated
  using ((select auth.uid()) = reporter_id);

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

-- User Follows
drop policy if exists "User follows viewable by everyone" on public.user_follows;
create policy "User follows viewable by everyone"
  on public.user_follows for select to anon, authenticated using (true);

drop policy if exists "Authenticated users follow others" on public.user_follows;
create policy "Authenticated users follow others"
  on public.user_follows for insert to authenticated
  with check (
    (select auth.uid()) = follower_id
    and follower_id <> following_id
  );

drop policy if exists "Authenticated users unfollow" on public.user_follows;
create policy "Authenticated users unfollow"
  on public.user_follows for delete to authenticated
  using ((select auth.uid()) = follower_id);

-- Notifications
drop policy if exists "Users view own notifications" on public.notifications;
create policy "Users view own notifications"
  on public.notifications for select to authenticated
  using ((select auth.uid()) = recipient_id);

drop policy if exists "Authenticated users create notifications" on public.notifications;
create policy "Authenticated users create notifications"
  on public.notifications for insert to authenticated
  with check ((select auth.uid()) = actor_id or actor_id is null);

drop policy if exists "Users update own notifications" on public.notifications;
create policy "Users update own notifications"
  on public.notifications for update to authenticated
  using ((select auth.uid()) = recipient_id)
  with check ((select auth.uid()) = recipient_id);

drop policy if exists "Users delete own notifications" on public.notifications;
create policy "Users delete own notifications"
  on public.notifications for delete to authenticated
  using ((select auth.uid()) = recipient_id);

-- Chapter Unlocks & Creator Ledger (read-only for owners; writes via service-role webhook/Edge Function)
drop policy if exists "Users view own chapter unlocks" on public.chapter_unlocks;
create policy "Users view own chapter unlocks"
  on public.chapter_unlocks for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "Creators view own ledger" on public.creator_ledger;
create policy "Creators view own ledger"
  on public.creator_ledger for select to authenticated
  using ((select auth.uid()) = creator_id);

-- ============================================================================
-- STORAGE BUCKETS & FOLDER-SCOPED POLICIES
-- ============================================================================
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values
  ('avatars', 'avatars', true, 2097152, array['image/jpeg', 'image/png', 'image/webp']),
  ('comic-media', 'comic-media', true, 10485760, array['image/jpeg', 'image/png', 'image/webp']),
  ('paid-comic-media', 'paid-comic-media', false, 10485760, array['image/jpeg', 'image/png', 'image/webp'])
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

drop policy if exists "Creators upload own paid pages" on storage.objects;
create policy "Creators upload own paid pages"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'paid-comic-media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "Creators update own paid pages" on storage.objects;
create policy "Creators update own paid pages"
  on storage.objects for update to authenticated
  using (
    bucket_id = 'paid-comic-media'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );

drop policy if exists "Creators delete own paid pages" on storage.objects;
create policy "Creators delete own paid pages"
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'paid-comic-media'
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

-- ============================================================================
-- API ROLE GRANTS, WRITE LOCKS & SCHEMA CACHE RELOAD
-- ============================================================================
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on all tables in schema public to anon, authenticated;
grant usage, select on all sequences in schema public to anon, authenticated;
grant execute on all functions in schema public to anon, authenticated;

revoke insert, update, delete on public.chapter_unlocks from anon, authenticated;
revoke insert, update, delete on public.creator_ledger from anon, authenticated;

alter default privileges in schema public
  grant select, insert, update, delete on tables to anon, authenticated;

notify pgrst, 'reload schema';
