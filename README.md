# Anani-s-Pot
AfroCentric Comic/Manga Reader
# Anasi's Pot — Afrocentric Manga, Comic & Webtoon Platform

**Anasi's Pot** is a zero-build, Afrocentric digital storytelling platform designed for African, African American, and POC creators and readers to share, discover, rate, discuss, and read **Manga**, **Comics**, and **Webtoons**.

Inspired by West African oral storytelling traditions (*Griots*, *Anansi's pot of wisdom*) and styled with a warm **Modern Griot & Orisha Tapestry** aesthetic, the app runs immediately out of the box in **Local Demo Mode** (`localStorage` + procedural SVG cover & page art) and connects seamlessly to **Supabase** (PostgreSQL, Auth, Row-Level Security, and Storage) for full cloud production deployment.

---

## Key Features

### 1. Reader Taste Onboarding & Personalized Recommendations
- **3-Step Reading Taste Quiz**: New Reader accounts are greeted with an interactive onboarding quiz asking about their preferred formats (*Manga*, *Webtoon*, *Comic*), favorite genres, and story vibes (*High-Octane Action*, *Suspense & Chills*, *Heart & Humour*, or *Immersive Worlds*). Visitors and logged-in users can take or retake the quiz anytime from the navbar or homepage.
- **Dynamic `#1 Recommended For You` Spotlight**: Scores every series using a hybrid recommendation engine combining Taste Quiz answers, active chapter reading progress, bookmarks, and 5-star ratings—displaying a live `% Match` badge and a clear explanation (e.g., *"Because you read Children of Sango"* or *"Tailored to your Taste Quiz"*).
- **Continue Reading Strip**: Automatically surfaces in-progress series with live per-chapter page progress bars.

### 2. Interactive 5-Star Rating System
- **One-Click Star Ratings (`1★` – `5★`)**: Readers can rate series directly from the Homepage Hero, Top Recommended cards, Series Detail page, or the End-of-Chapter Reader card (clicking your current star rating again clears your vote).
- **Bayesian Quality + Personal Affinity**: Ratings immediately update community averages and sharpen personalized homepage rankings.

### 3. Authentic Multi-Mode Directional Reader
- **Manga Mode (`Manga RTL ←`)**: Native `dir="rtl"` horizontal scroll track where Page 1 begins on the far right and scrolling advances **Right to Left**. Includes vertical mouse-wheel-to-horizontal translation, authentic right-to-left double-page spreads, click zones, and a mirrored progress scrubber.
- **Webtoon Mode (`Webtoon ↓`)**: Continuous **Top to Bottom** vertical strip scrolling with a **Seamless `0px` / Spaced Gap** toggle.
- **Comic Mode (`Comic LTR →`)**: Horizontal **Left to Right** scrolling with snap/free-scroll toggles and single/double-page spread support.
- **Zoom & Synced Progress**: `50%`–`200%` zoom controls, real-time centered-page tracking, debounced cloud/local progress syncing, and an **End-of-Chapter** celebration card to jump straight to the next chapter.

### 4. Rich Genre System + Creator Custom Genres
- **20+ Built-In Standard Genres**: *Superhero, Sci-Fi, Fantasy, Horror, Crime/Noir, Mystery, Thriller, Western, Romance, Comedy, War, Historical, Slice of Life, Autobiographical/Nonfiction, Action/Adventure, Isekai, Sports, Mystery/Thriller, Psychological,* and *Mecha* (plus *Drama* and *Supernatural*).
- **Creator Custom Genre Perk**: When publishing or editing a series, signed-in Creators have a dedicated **`+ Add Genre`** field to introduce custom genres if their story's genre isn't already in the list. Custom genres immediately become selectable chips and appear in the catalog filter bar.

### 5. Collapsible Community Comments & Spoiler Protection
- **Series Detail Accordion**: Collapsible discussion & review section at the bottom of every series page with persistent expand/collapse state.
- **In-Reader Bottom Drawer & Webtoon Inline Comments**: Open or collapse chapter-specific discussions directly inside the reader without losing your reading scroll position.
- **Community Tools**: Includes **Spoiler Blur Tags** (blurred until clicked to reveal), **1-level nested replies**, **likes/upvotes**, **Top / Newest** sorting, and automatic **CREATOR** badges when the series author comments.

### 6. Role-Based Creator Studio (`reader` vs `creator`)
- **Creator Publishing Workflow**: Create or edit series metadata, auto-generate URL slugs, toggle **Published vs. Private Draft** visibility, upload cover art, and batch-upload integer or decimal chapters (`1`, `2`, `2.5`) with an interactive **page reorder preview queue**.
- **Controlled Creator Upgrade**: Reader accounts can upgrade to the `creator` role in one click via a secure PostgreSQL `SECURITY DEFINER` RPC (`public.upgrade_to_creator()`).

---

## How Everything Works Under the Hood

| System | Local Demo Mode (Default) | Production Mode (Supabase Connected) |
| :--- | :--- | :--- |
| **Authentication** | Instant one-click Demo Personas (*Chidi Okonkwo — Creator* & *Amara Adeyemi — Reader*) or local Email/Password accounts in `localStorage`. | **Supabase Auth** supporting Email/Password + Google & Discord OAuth, with a Postgres trigger provisioning `public.profiles`. |
| **Uploads & Media** | Cover art and chapter pages convert to Data URLs in-browser (with procedural Orisha SVG fallback pages if none are selected). | Files upload to the **`comic-media`** Supabase Storage bucket inside user-isolated folders: `{user_id}/{series_id}/{chapter_id}/{page}.ext`. |
| **Permissions** | UI ownership checks (`canManageSeries`) restrict editing/deleting to the series creator. | Enforced at the database & storage layer via **PostgreSQL Row-Level Security (RLS)** on all tables and `storage.objects`. |
| **Progress & Taste** | Stored per user ID in `localStorage` (`anasis_pot_taste_v1_*`, bookmarks, ratings, comments, and page progress). | Synced live to `profiles.taste_preferences`, `bookmarks`, `reading_progress`, `series_ratings`, `comments`, and `comment_likes`. |

---

## Repository Structure

```text
anasis-pot/
├── index.html             # Complete Anasi's Pot web application (Tailwind CSS + Supabase JS v2)
├── style-showcase.html    # Interactive Afrocentric visual theme & Orisha Tapestry showcase
├── supabase/
│   └── schema.sql         # Idempotent PostgreSQL schema, RLS policies, RPCs & Storage buckets
├── DESIGN_CONCEPTS.md     # Afrocentric visual identity, palette & typography notes
├── .gitignore             # Git ignore rules for secrets, OS & editor files
├── LICENSE                # MIT License
└── README.md              # Project documentation & setup guide
```

---

## Quick Start (Local Demo Mode)

Because **Anasi's Pot** requires zero build tools or Node bundlers, you can run it immediately on your machine:

1. **Clone the repository:**
   ```bash
   git clone https://github.com/your-username/anasis-pot.git
   cd anasis-pot
   ```
2. **Start any local static file server** (recommended so browser `localStorage` and OAuth redirects work cleanly):
   ```bash
   # Option A: Python 3
   python3 -m http.server 8080

   # Option B: Node.js / npx
   npx serve .
   ```
3. Open `http://localhost:8080` in your browser.
4. Click **Sign In** in the top-right navigation bar to try the instant demo accounts or register a new Reader/Creator account to experience the **3-Step Reading Taste Quiz** and **Creator Studio**.

---

## Connecting to Supabase for Production

1. Create a free project at [supabase.com](https://supabase.com).
2. In your Supabase dashboard, open **SQL Editor → New Query**, paste the contents of [`supabase/schema.sql`](./supabase/schema.sql) (or click the **`Demo Mode (Local)`** pill inside the app's top navbar → **2. Database Setup SQL** → **Copy SQL**), and click **Run**.
3. Go to **Project Settings → API** and copy:
   - **Project URL** (`https://your-project-id.supabase.co`)
   - **Publishable / `anon` public key** *(Never expose your `service_role` secret key in browser code!)*
4. In **Anasi's Pot**, click the **`Demo Mode (Local)`** status pill in the top navbar, paste your **Project URL** and **Anon Key**, and click **Test & Connect Supabase**.
5. *(Optional)* Enable **Google** and **Discord** under **Authentication → Providers** in Supabase for one-click social sign-ins.

---

## Keyboard Shortcuts (Reader View)

| Mode | Next Page / Scroll Forward | Previous Page / Scroll Back | Exit Drawer / Reader |
| :--- | :--- | :--- | :--- |
| **Manga (`RTL ←`)** | `←` (Left Arrow) or Mouse Wheel Down | `→` (Right Arrow) or Mouse Wheel Up | `Esc` |
| **Comic (`LTR →`)** | `→` (Right Arrow) or Mouse Wheel Down | `←` (Left Arrow) or Mouse Wheel Up | `Esc` |
| **Webtoon (`Scroll ↓`)** | `↓` (Down Arrow) or `Space` | `↑` (Up Arrow) or `Shift + Space` | `Esc` |

---

## Deployment

Because the frontend is 100% static HTML/CSS/JS, you can deploy it in seconds to:
- **GitHub Pages**: Push to GitHub → **Settings → Pages → Deploy from `main` branch (`/root`)**.
- **Netlify / Vercel / Cloudflare Pages**: Import your GitHub repository with **Build Command:** *(none)* and **Output Directory:** `.`.

---

## License

Distributed under the [MIT License](./LICENSE).
