# Anasi's Pot — `index.html` Changelog & Setup Notes

This README documents the updates made to `index.html` (and the matching SQL migrations in `schema.sql`) during this session.

## Summary of Changes to `index.html`

1. **Replaced Tailwind Play CDN & Added Social Preview / Favicon Metadata**
   - Removed `<script src="https://cdn.tailwindcss.com"></script>` to eliminate the browser Play CDN warning and per-load runtime CSS compilation.
   - Added a self-contained utility stylesheet inside `<style>` covering layout, spacing, color, border, hover/focus, file-input, and responsive (`sm:` / `md:` / `lg:`) classes.
   - Added `description`, `theme-color`, OpenGraph (`og:type`, `og:site_name`, `og:title`, `og:description`, `og:image`), and Twitter Card (`summary_large_image`) tags, plus an inline Orisha pot SVG favicon.
   - *Deployment note:* Stricter unfurlers (such as X/Twitter and some Discord/WhatsApp clients) may ignore `data:image/svg+xml` in `og:image`; swap it to a hosted `.png`/`.jpg` URL after deploying if previews omit the image.

2. **In-App Notification Bell (`🔔`)**
   - Added a navbar notification bell with an unread badge, popover list, **Mark all read**, and click-to-navigate routing (`#read=...`, `#series=...`, or `#profile=...`).
   - Added triggers for:
     - **New Chapter (`new_chapter`):** Notifies a creator's followers when a published chapter is uploaded.
     - **Comment Reply (`comment_reply`):** Notifies the parent comment author on replies.
     - **New Follower (`new_follower`):** Notifies users when someone follows them.
   - Persists to `public.notifications` in Supabase mode with a `localStorage` fallback in Demo Mode.

3. **Community Comment Reporting (`🚩 Report` + 3-Report Auto-Blur)**
   - Added a `🚩 Report` action on root comments and replies (hidden for the author) with live progress counts (`(n/3)`) and a `🚩 Reported (n/3)` state.
   - Prompts for a reason, enforces one report per user per comment, and auto-blurs (`is_spoiler = true` + default warning label if blank) once 3 unique users report a comment.

4. **Mobile Touch-Swipe Gestures & Reader Preloading**
   - Added `preloadReaderPages()` using `new Image()` (`decoding = 'async'`) to warm up the next 3 pages and pre-fetch page 1 of the next chapter near the end of a chapter.
   - Exposed directional left/right edge buttons on mobile viewports as well as desktop.
   - Added horizontal `touchstart` / `touchend` swipe navigation for Manga (`RTL`) and Comic (`LTR`) tracks.

5. **Age / Content Rating Badges & Mature 18+ Age Gate**
   - Added a **Content Rating** selector (`All Ages`, `Teen 13+`, `Mature 18+`) in Creator Studio (`#stRating`), persisted to `content_rating`.
   - Rendered rating badges on catalog cards, Series Detail headers, and Creator Profile series groups.
   - Added an **🔞 Mature 18+ Age Gate** confirmation modal before non-owners open Mature series details or start the reader.

6. **Forgot Password Flow**
   - Added a **Forgot password?** link in the Sign-In modal that opens a recovery prompt and calls `supabase.auth.resetPasswordForEmail(email, { redirectTo })` using `window.location.origin + window.location.pathname`.
   - Displays a clear error toast if triggered while in local Demo Mode.

## Required Supabase SQL Updates

If you are connecting to Supabase, ensure your project has the latest `schema.sql` applied (or run the incremental additions for `public.notifications`, `public.comment_reports` + `auto_blur_reported_comment()`, and `series.content_rating`).

## Auth URL Configuration Checklist

- **Before local testing:** Add your local origin/wildcard (e.g., `http://localhost:8080/**`) under **Authentication → URL Configuration → Redirect URLs**.
- **After pushing to GitHub / deploying:** Add your live URL wildcard to **Redirect URLs**, update **Site URL** to your live URL (no trailing slash, no wildcards), and click **Save changes**.
- **Before publishing:** Verify `BAKED_SUPABASE_CONFIG.anonKey` in `index.html` holds your real publishable anon key rather than the placeholder.