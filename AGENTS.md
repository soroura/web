# soroura.org — Project Context

Personal website for Ahmed Sorour. Static HTML + CSS, no build step, no JS framework.

## Stack

- Plain HTML files (one per page)
- Single `style.css` with CSS custom properties for theming
- Light/dark themes: follows `prefers-color-scheme`, with a manual toggle in the nav (see Design system)
- Hosted on a VPS: Cloudflare -> Nginx Proxy Manager -> `sorour-web` nginx container

## File structure

```
index.html       — homepage
about.html       — bio / timeline / beliefs
builds.html      — public builds, newest first; released one at a time
writing.html     — index of every article, newest first
note-*.html      — one file per article (story-*.jpg/png are their images)
contact.html     — Say Hello (LinkedIn; no form)
style.css        — all styles
nginx.conf       — server block for the sorour-web container
deploy.sh        — server-side deploy (runs on the VPS)
.woodpecker.yml  — CI: check on every push/PR, deploy on push to main
scripts/         — release-manifest, build, link check, upload, install
my-bw.jpeg       — author photo
favicon.svg / favicon.ico / favicon-192.png / apple-touch-icon.png
brand-voice-guidelines.md, DEPLOY.md — reference, never served
```

Pages share a nav and footer copy-pasted into each HTML file. There's no template engine.

## Design system (in style.css) — "Steel Blue", October 2026

- Tokens are CSS variables: `--bg --surface --surface-2 --ink --ink-2 --ink-3 --rule --accent --accent-ink --accent-soft --signal --signal-soft --on-accent`
- **Themes:** light tokens on `:root`; dark tokens under `@media (prefers-color-scheme: dark) :root:not([data-theme="light"])` AND `:root[data-theme="dark"]`. Default follows the system; the nav button `.theme-toggle` sets `data-theme` on `<html>` and stores it in `localStorage` (`theme`). A tiny inline script in every `<head>` applies the stored choice before paint (no flash). Every page carries the same head script, toggle button and bottom script; copy them from `index.html` when adding a page.
- Accent: steel blue (`#356b93` light, `#8cb6d6` dark), chosen by Ahmed 2026-10-11 over a green first version. Amber `--signal` only for "current" timeline items and keyboard focus. Avoid WHO's own light blue so the site never reads as a WHO page.
- Type: `Newsreader` (headlines, article body) + `IBM Plex Sans` (UI and body), loaded by a `<link>` in each page head. Plex has an Arabic sibling for a future `/ar/`.
- Signature element: the "distance line" under the home headline (Training to Practice), drawn once on load. Keep boldness there; no hover lifts, no arrow glyphs, no all-caps labels.
- `prefers-reduced-motion` disables animation and transitions.
- Layout containers: `.container` (max 1080px) and `.container--narrow` (max 700px) for prose pages.

## Publishing rules (owner's standing rules, 2026-12-23)

**A page nobody can reach is not published.** Every new article or build goes on all the pages below, in the same commit.

New article (`note-<topic>.html`, copied from the latest note so the head, nav, footer and scripts match):

1. **Title says the topic.** A reader must know what it is from the card alone ("My Edinburgh graduation: ...", not only "The morning I had not imagined").
2. **Writing:** first card under "Current notebook".
3. **Home, "Latest writing":** first card.
4. **Home, "New:" line** under the hero buttons (`.hero-new`): newest first, two items at most.
5. **`sitemap.xml`:** new entry with today's date.
6. **Visible link on every card**, below the text ("Read the note", "Read the build story and watch the video"). A clickable heading alone is not enough.
7. Link it from a related page too (About, Builds or another note).

New build, in addition:

1. **Builds:** first entry, with an `id`, an honest status and the clearance line.
2. **Home, "What I have built so far":** first card, with the article heading and direct links: try the tool, watch the video, read the story.
3. Update the count in the Builds heading ("These are the first four").

Search and sharing (every page; `scripts/check-site.sh` fails the deploy if one is missing):

1. `<title>`: 25 to 65 characters, topic or tool name first, then `| Ahmed Sorour`. Unique.
2. Meta description: 70 to 165 characters, one plain sentence with the words people would search for. Unique.
3. Canonical link, and `og:title`, `og:description`, `og:type`, `og:url`, `og:image` (with width, height, alt), `twitter:card`.
4. Articles: the `BlogPosting` block with `headline`, `description`, `image`, `datePublished`, `dateModified` and the author (`https://soroura.org/#person`). Copy it from the latest note and change every value. Update `dateModified` and the sitemap `lastmod` only when the text really changes.
5. Every image: descriptive `alt`, real `width` and `height`, under 400 KB, no location data.
6. One `<h1>`. Links say where they go.
7. **Being found by name:** several people are called Ahmed Sorour, so say which one: name with "emergency care", "health systems", "WHO Egypt" or "Cairo". The `Person` and `WebSite` blocks on Home are the reference; keep them true. Do not link the GitHub profile as a public front door (owner's decision).
8. After a release with a new page: Google Search Console, URL inspection, request indexing (the owner's account). Share the article link from LinkedIn.

Housekeeping (each release):

- Only files the site or its deploy needs live here. Planning notes and drafts go to the private project folder outside this repository.
- Remove images no page uses. Never write server addresses, login names or keys here.

Content:

- Newest first, everywhere.
- Only what the owner said or what the project files show. Never invent feelings, expectations or scenes; ask for them.
- Independent builds are never described as WHO products. State what is unproven.
- Never use AI-generated or retouched images of credentials or ceremonies. Label AI illustrations in the caption.
- No visitor-identifying or third-party personal details. This repository is public, so keep private notes, approvals and drafts out of it.

Video: host on the owner's Vimeo, embed with `.video-frame` and `?dnt=1`, `loading="lazy"`. Downloads off. Upload as Private unless it is cleared to be public. `.mp4` files are not in the release list and would not be served.

Before and after the push:

- Bump `style.css?v=` on every page if the CSS changed.
- `sh scripts/build-release.sh && sh scripts/check-site.sh build/release/site`. The check fails if an article has no card on Home or Writing, is missing from the sitemap, or if the newest article differs between Home and Writing. CI runs the same check, so an unreachable article cannot deploy.
- Look at the page at desktop and phone width.
- After the push, confirm `version.txt` matches, then open Home and click through to the new page.

## Deployment

**Push to `main` deploys.** Woodpecker (`pipeline.agozo.xyz`, repo `soroura/web`) runs:

1. `check` — `scripts/build-release.sh` assembles `build/release/site/` (only files matching `SITE_FILES` in `scripts/release-manifest.sh`, plus `version.txt` = commit SHA), then `scripts/check-site.sh` fails on any broken local link, missing `<title>`, or pages disagreeing on `style.css?v=`.
2. `deploy` — `scripts/ci-upload.sh` streams the release over plain OpenSSH to a `/tmp` staging dir, `install-release.sh` replaces the CI-owned paths in `/opt/web/`, and `deploy.sh` mirrors `site/` into `/var/www/sorour/` (`rsync --delete`, so deleted files disappear), keeps the `sorour-web` container serving it, and health-checks `127.0.0.1:8090`. The step ends by confirming `https://soroura.org/version.txt` shows the pushed SHA.

New pages and images deploy automatically (globs in `release-manifest.sh`). `*.md`, scripts and `.git` are never served.

**Which commit is live:** `curl https://soroura.org/version.txt`

**Run locally:** `sh scripts/build-release.sh && sh scripts/check-site.sh build/release/site`

**Redeploy by hand on the VPS** (no CI needed): `cd /opt/web && sh ./deploy.sh`

**Serving layer on the VPS:** system nginx is *not* used (inactive). Nginx Proxy Manager (proxy host for `soroura.org`) forwards to `<vps>:8090` → container `sorour-web` (`nginx:1.29-alpine`), which mounts `/var/www/sorour` read-only and `/etc/sorour-web/default.conf` (installed from the repo's `nginx.conf`). `deploy.sh` recreates the container only if its spec (image, port, mounts) changes, rolling back to the previous container if the new one fails its health check; a config-only change just reloads nginx.

Don't push to `main` while a pipeline is running — the newer push cancels it.

## Cloudflare gotcha (critical)

Pages (HTML) are sent with `Cache-Control: no-cache` (set in `nginx.conf`), so a release shows on the next visit. The rest of this section is about CSS and images.

**The site is behind Cloudflare with `cache-control: max-age=14400` on static assets.** This means after deploying CSS or image changes, browsers and Cloudflare edges will serve the OLD version for up to 4 hours.

**Fix: bump the version query string in every HTML's CSS link** when editing `style.css`:

```html
<link rel="stylesheet" href="style.css?v=2">  <!-- bump to ?v=3, ?v=4, etc. -->
```

Use a single `sed` to bump all pages at once:
```bash
sed -i '' 's|style.css?v=N|style.css?v=N+1|g' *.html
```

If you forget and need an immediate fix: purge Cloudflare cache via dashboard → Caching → Purge Everything.

## Conventions

- Keep nav identical across all HTML files (current items: Builds, Writing, About, Say Hello, plus the theme toggle)
- The active page gets `class="active"` on its nav link
- Footer year is hardcoded — update once per year across all pages
- Voice and content tone is documented separately in `brand-voice-guidelines.md` — read it before writing copy
- Don't introduce a build step, framework, or JS bundler unless explicitly requested. The whole point is that this site is dead simple to edit and deploy.
