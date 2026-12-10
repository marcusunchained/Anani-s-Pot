# 🏺 Anasi's Pot

**Anasi's Pot** is an Afrocentric comic, manga, and webtoon hosting and reading platform built for African, African American, and POC creators and readers to share and discover their stories.

Styled with a **Modern Griot & Orisha Tapestry** aesthetic—combining warm ochre parchment panels, Yoruba geometric zig-zag and beaded indigo borders, West African drummer and dancer tapestry motifs, and carved serif display typography—the app works **instantly out of the box in Local Demo Mode** and connects seamlessly to **Supabase** (Auth, PostgreSQL, Row-Level Security, and Storage) for production deployment.

---

## ✨ Key Features

### 1. Personalized Homepage & 3-Step Reader Taste Onboarding
* **3-Step Reader Onboarding Quiz**: New reader sign-ups automatically launch an interactive quiz asking for preferred formats (**Manga**, **Webtoon**, **Comic**), favorite genres, and story vibes/pacing. Readers can retake the quiz anytime via the **✦ Taste Quiz** button.
* **Dynamic `#1 Recommended` Tapestry Spotlight**: Ranks and promotes the top matching series for the signed-in reader with a `% Match` badge and an explanation (e.g., *"Because you rated Children of Sango 5★"* or *"Tailored to your Taste Quiz"*).
* **Continue Reading & Personalized Shelves**: Tracks active chapter/page progress (`reading_progress`), bookmarks, and 5-star ratings to continuously refine homepage rankings.

### 2. Interactive 5-Star Rating System
* Rate any series from **1 to 5 stars** directly from the Hero Spotlight, Series Cards, Series Detail header, or End-of-Chapter Reader card (click your active star again to clear).
* Displays live community average (`★ 4.9`), vote counts, and your personal rating badge.

### 3. Authentic Directional Multi-Mode Reader
* **Manga Mode (`RTL ←`)**: Native `dir="rtl"` horizontal scroll track where Page 1 begins on the far right and scrolling advances **Right-to-Left**. Translates vertical mouse-wheel scrolling into leftward horizontal movement, supports Snap vs. Free Scroll, authentic RTL Double-Page Spreads, mirrored progress scrubber, and keyboard `ArrowLeft` (Next) / `ArrowRight` (Prev).
* **Webtoon Mode (`Scroll ↓`)**: Continuous **Top-to-Bottom** vertical strip reader with a **Seamless (`0px`) / Spaced Gap** toggle and smooth keyboard scrolling (`ArrowDown` / `Space` / `ArrowUp`).
* **Comic Mode (`LTR →`)**: Horizontal **Left-to-Right** scroll track with vertical mouse-wheel translation, Snap/Free toggle, and Double-Page Spreads.
* **Zoom & Live Progress Sync**: Zoom from `50%` to `200%`, switch chapters inline, and automatically sync `last_page_read` and `is_completed`.

### 4. Collapsible Spoiler-Safe Comment Sections
* **Series Detail Accordion**: Collapsible community discussion section below the chapter list with comment counts and persistent open/collapsed state.
* **Reader Bottom Comment Drawer & Webtoon Stream Card**: Toggleable **Comments (N)** drawer inside the reader across all formats without losing your reading scroll position, plus an inline collapsible discussion card at the end of Webtoon chapters.
* **Community Controls**: Supports blurred **Spoiler Tags** (click to reveal), **1-level nested Replies**, **Likes/Upvotes**, **Top / Newest** sorting, **CREATOR** author badges, and comment deletion.

### 5. Creator Studio, Expanded Genres & Custom Genre Creation
* **23 Built-In Genres**: *Action, Action/Adventure, Autobiographical/Nonfiction, Comedy, Crime/Noir, Drama, Fantasy, Historical, Horror, Isekai, Mecha, Mystery, Mystery/Thriller, Psychological, Romance, Sci-Fi, Slice of Life, Sports, Superhero, Supernatural, Thriller, War,* and *Western*.
* **Custom Genre Adder for Creators**: Signed-in creators can add new custom genres on the fly inside Creator Studio whenever their story's genre isn't already in the list.
* **Series & Chapter Publishing**: Create or edit series (Published or Private Draft), upload cover art, publish decimal or integer chapters (e.g., `1`, `2`, `2.5`), and batch-upload & reorder chapter pages.

---

## 📂 Repository Structure

```text
anasis-pot/
├── index.html             # Complete single-file production web application
├── style-showcase.html    # Interactive Afrocentric visual theme & brand showcase
├── DESIGN_CONCEPTS.md     # Visual style guide, color palettes & cultural motifs
├── supabase/
│   └── schema.sql         # Idempotent PostgreSQL schema, RLS policies & Storage setup
├── README.md              # Project documentation & setup guide
├── .gitignore             # Standard Git ignore rules
└── LICENSE                # MIT License
```

---

## 🚀 Quick Start (Local Demo Mode)

No build tools or `npm install` step required!

1. Clone or unzip this repository:
   ```bash
   cd anasis-pot
   ```
2. Serve with any static file server (or open `index.html` directly in your browser):
   ```bash
   # Python 3
   python3 -m http.server 8080
   ```
3. Visit `http://localhost:8080`:
   * Click **Sign In** in the top-right navbar to switch instantly between demo accounts (**Chidi — Creator** and **Amara — Reader**) or register a new account to test the **3-Step Reader Taste Quiz**.

---

## ☁️ Connecting to Supabase (Production Backend)

### Where Uploads Go
* **In Demo Mode (Local)**: Cover art and comic pages are converted to Data URLs in the browser and persisted in `localStorage` (falling back to session memory for large uploads).
* **In Supabase Mode (Production)**: Cover images and chapter pages upload directly to your **`comic-media`** Supabase Storage bucket inside user-isolated folders:
  * Covers: `comic-media/{user_id}/{series_id}/cover.{ext}`
  * Pages: `comic-media/{user_id}/{series_id}/{chapter_id}/001.{ext}`

### Step-by-Step Supabase Setup
1. Create a new project at [supabase.com](https://supabase.com).
2. Open **SQL Editor → New Query**, paste the entire contents of [`supabase/schema.sql`](supabase/schema.sql), and click **Run**.
   * Creates all tables (`profiles`, `series`, `chapters`, `pages`, `bookmarks`, `reading_progress`, `series_ratings`, `comments`, `comment_likes`), performance indexes, Row-Level Security (RLS) policies, `avatars` & `comic-media` storage buckets, and the `upgrade_to_creator()` RPC function.
3. Copy your **Project URL** and **Anon / Publishable Key** from **Project Settings → API**.
4. In **Anasi's Pot**, click the **Demo Mode (Local)** status pill in the top navigation bar, paste your URL and Anon Key, and click **Save & Connect**.

---

## ⌨️ Reader Keyboard Shortcuts

| Mode | Key | Action |
| :--- | :--- | :--- |
| **Manga (`RTL ←`)** | `ArrowLeft` | Next Page (scrolls right-to-left) |
| **Manga (`RTL ←`)** | `ArrowRight` | Previous Page |
| **Comic (`LTR →`)** | `ArrowRight` | Next Page (scrolls left-to-right) |
| **Comic (`LTR →`)** | `ArrowLeft` | Previous Page |
| **Webtoon (`Scroll ↓`)** | `ArrowDown` / `Space` | Scroll Down |
| **Webtoon (`Scroll ↓`)** | `ArrowUp` | Scroll Up |
| **All Modes** | `Escape` | Close comment drawer, modal, or exit reader |

---

## 📄 License

Distributed under the [MIT License](LICENSE).
