# WorkingHours: personal work time tracker (PWA)

A plain HTML/JS app with no build step. Supabase stores the data and syncs it between devices.
If you haven't set up Supabase yet, the app runs in **demo mode**: data is kept only in that browser.

```
index.html            the whole app
manifest.webmanifest  makes it installable
sw.js                 service worker (offline start and fast loading)
icons/                app icons
schema.sql            database tables. Paste into Supabase once.
```

## 1. Create the database (about 5 min, free)

1. Sign up at https://supabase.com and create a new project (free plan, region near you).
2. Open **SQL Editor → New query**, paste all of `schema.sql`, and click **Run**.
3. Go to **Project Settings → API** (or **Connect**) and copy:
   - **Project URL** (`https://xxxx.supabase.co`)
   - **anon / publishable key**. Never use the `service_role` or secret key in the app.
4. Optional: to skip the confirmation email, open **Authentication → Sign In / Providers → Email** and turn off **Confirm email**.

## 2. Host the app (free)

**GitHub Pages**
1. Create a new GitHub repo, for example `WorkingHours`, and upload every file in this folder, keeping the `icons/` folder.
2. In the repo, go to **Settings → Pages → Source: Deploy from a branch → main / root**.
3. After about a minute the app is live at `https://<your-username>.github.io/WorkingHours/`.

(Cloudflare Pages or Netlify also work. Drag and drop the folder.)

## 3. Connect and install

1. Open the URL in Chrome on your phone.
2. Tap ⚙️ and paste the Supabase URL and key, then tap **Save & reload**.
3. Tap **Create account** and enter your email and a password. Then sign in.
4. In the Chrome menu, tap **Add to Home screen / Install app**.
5. On your PC, open the same URL and sign in with the same account. Blocks sync live, so you can start on one device and stop on the other.

When your account works, turn off new sign-ups in Supabase (**Authentication → Sign In / Providers → Allow new users to sign up: off**). That way nobody else can create an account in your project.

If you'd rather not type the URL and key on every device, put them in `CONFIG` at the top of the script in `index.html`. The anon key is safe to expose because row level security protects your data.

## 4. Connect Claude

Supabase provides an official MCP server, so Claude can query your data directly.

- **claude.ai or the Claude apps:** go to Settings → Connectors → Add custom connector, use the URL
  `https://mcp.supabase.com/mcp?read_only=true`, and sign in with your Supabase account when asked.
  (`read_only=true` means Claude can read but not change data. Leave it out if you want Claude to edit blocks.)
  If the URL has changed, see Supabase's "MCP server" docs.
- **Claude Desktop or Claude Code:** the same URL works as a remote MCP server.

Then ask things like "How much WNA time did I log this week?" or "Export December by task as a spreadsheet".
The `block_durations` view gives one row per block with the day, ISO week, task name and net seconds (pauses already subtracted), which is the easiest table to query.

There's also a no-setup option: **⚙️ → Export CSV**, then attach the file in a chat.

## How it works

- **Start** creates a block that has `start_at = now` and no `end_at`. The timer you see is calculated as `now − start − pauses`, so it stays correct if the app is closed, the phone restarts, or you stop the block from another device.
- **Pause** adds a row to `pauses`. **Resume** closes it. **Stop** sets `end_at`.
- The database allows only one running block at a time.
- Days and weeks aren't stored. They're grouped from the start time. A block that runs past midnight counts toward the day it started.
- ▶ on any row is "continue": it starts a new block with the same task, description and notes.

## Updating the app

Edit the files and push. Phones pick up the new version on the next launch (network first). To force a refresh, increase the version number of `CACHE` in `sw.js`.

## Known limits of v1

- It needs a connection to save changes. With no network it shows an error and keeps nothing.
- It has no analysis or charts yet, only totals per day, per week and per task (Tasks tab).
