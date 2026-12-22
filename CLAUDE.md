# WorkingHours: personal work time tracker

A single-user PWA, used on an Android phone and a Windows PC. Setup instructions are in README.md.
Everything in this repo is published by GitHub Pages, including this file: keep private details out.

## Architecture

- `index.html`: the whole app (HTML, CSS, JS). No build step. Supabase JS v2 comes from the jsdelivr CDN.
- `sw.js`: service worker. Same-origin files are network first with cache fallback, the CDN library is cache first, Supabase calls are not cached. It registers only over https, so it is not active on `http://localhost`.
- `manifest.webmanifest`, `icons/`: make the app installable.
- `schema.sql`: the full current database schema.

How the script in `index.html` fits together:

- **Data layer:** `makeCloudDb` (Supabase) and `makeLocalDb` (demo mode, localStorage) expose the same data methods. Any new data method must be added to both. Supabase returns at most 1,000 rows per request by default, so read lists that can grow through `allRows()`.
- **State:** `S` holds tasks, blocks, the current tab and the open days. `S.blocks` contains only the last 42 days plus any running block; "Show older" adds 42 more. `S.oldBlocks` holds the finished blocks before that and is loaded only for the Tasks tab, so all-time figures need both. `S.sel` holds the blocks being added up in select mode and is never stored.
- **Changes:** go through `act(optimistic, persist)`, which updates `S`, renders, saves, then reloads.
- **Rendering:** `render()` rebuilds the view as HTML strings. Put user text through `esc()`. A one-second interval updates the `data-live` elements on the Times tab.
- **Sync:** Supabase realtime triggers a debounced `reload()`, as does returning to the app.
- **localStorage keys:** `hours.cfg` (connection or demo flag), `hours.demo` (demo data), `hours.open` (open days). Renaming them loses what is saved on each device.

## Data model

| Table | Contents |
|---|---|
| `tasks` | name, color, sort, archived |
| `blocks` | task_id (null = "No task"), description, details, start_at, end_at |
| `pauses` | block_id, start_at, end_at |

- A running block has `end_at = null`; an open pause has `end_at = null`.
- Net time = (end or now) − start − pauses. It is calculated in `netMs()` and in the `block_durations` view; keep the two consistent.
- The unique index `blocks_one_running` allows one running block per user.
- Deleting a task sets its blocks' `task_id` to null. Deleting a block deletes its pauses.
- Row level security limits every table to the user's own rows. The publishable key in `CONFIG` is meant to be public; a secret or `service_role` key must never be added.
- Days and weeks are not stored. A block counts toward the day it started, and weeks start on Monday. The app uses the device's time zone, the view uses Europe/Prague.

## Test locally

1. Run `py -m http.server` in this folder (plain `python` may open the Microsoft Store placeholder) and open http://localhost:8000.
2. `CONFIG` points to the real database, so choose **Settings → Use demo mode** before testing. Don't test against real data.
3. Check the phone layout at about 400px wide as well as the desktop layout. Dialogs are full screen below 600px.

## Deploy

1. Increase `CACHE` in `sw.js` (for example `hours-v2` to `hours-v3`).
2. If there is a new migration, the user runs it in the Supabase SQL Editor. Say whether it must run before the push.
3. Commit, then push to `main` only after the user approves.
4. GitHub Pages updates https://bb252471.github.io/WorkingHours/

## Rules

- Keep it buildless: no frameworks, bundlers or npm dependencies unless the user agrees first.
- Never run SQL against Supabase. Put each database change in a new `migrations/NNN_description.sql` that is safe to run again, tell the user to run it in the SQL Editor, and update `schema.sql` to match.
- Increase `CACHE` in `sw.js` on every release.
- Test in a local browser before calling a change done.
- Write clear commit messages. Push only after the user approves.
- Never change git user settings or credentials. The repo uses a personal GitHub account through its local git config.
- Build one feature at a time.
