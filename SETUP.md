# Level Up: setup guide (about 20 minutes, all free)

You'll set up two free services:
- **Supabase** stores your save, so your phone and PC stay in sync.
- **GitHub Pages** hosts the app at your own web address.

Do the steps in this order.

## 1. Set up Supabase (your save)
1. Go to https://supabase.com, sign up, then click **New project**. Name it `levelup`, pick the London region, and set any database password (you won't need it again).
2. When the project is ready, open **SQL Editor** → **New query**. Paste in everything from `supabase-setup.sql` and click **Run**. You should see "Success".
3. Go to **Authentication → Sign In / Providers → Email** and turn **Confirm email** off. It's your own app, so this saves you an email round-trip.
4. Click **Connect** at the top of the project (or go to **Project Settings → API Keys**). Copy two things:
   - the **Project URL** (looks like `https://abcd1234.supabase.co`)
   - the **publishable key** (starts `sb_publishable_`; older projects call it the "anon public" key)
5. Open `config.js` in Notepad and paste them between the quotes. Then save it.

## 2. Put the app online (GitHub Pages)
1. Go to https://github.com and sign up.
2. Click **+** → **New repository**. Name it `levelup`, set it to **Public**, and click **Create repository**. Public only means the app's code is visible. Your data stays private behind your sign-in.
3. On the new page, click **uploading an existing file**. Drag in all the files from this folder, including your edited `config.js`. Then click **Commit changes**.
4. Go to **Settings → Pages**. Under "Branch" choose **main** and **/ (root)**, then click **Save**.
5. After about a minute, your app is live at `https://YOUR-GITHUB-NAME.github.io/levelup/`.
6. Back in Supabase, go to **Authentication → URL Configuration** and set **Site URL** to that address.

## 3. Install it
- **PC:** open the address in Edge or Chrome. Click the install icon at the right of the address bar (or open the menu → Apps → Install). Then click **Create account** and choose an email and password.
- **iPhone:** open the address in **Safari** and sign in with the same email and password. Then tap **Share → Add to Home Screen**.
- **Lock it down:** in Supabase, go to **Authentication → Sign In / Providers** and turn off **Allow new users to sign up**. That way only you can ever have an account.

## 4. Bring your progress over from the Claude version
1. In the Claude version, go to **Goals → Copy backup**.
2. In the new app, go to **Goals**, paste the backup into the box, then click **Import backup**.

## Good to know
- The app works offline. Anything you log offline syncs the next time you open the app online.
- On Supabase's free plan, a project that nobody uses for a week gets paused. If the app says "Offline" for a while, log into Supabase and click **Restore project**.
- If you use the Apple Health Shortcut, change its **Open URL** step to your new address.
- To update the app later, upload the new files to the same GitHub repository, replacing the old ones. Keep your own `config.js`.
