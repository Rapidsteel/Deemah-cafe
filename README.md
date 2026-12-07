# Deemah's Café 2.0 — review build

This static, mobile-first implementation preserves all ten items from the existing GitHub menu (no prices/payment assumed). It uses native HTML/CSS/JavaScript rather than a framework to retain simple GitHub Pages hosting and eliminate a build step. Existing stock-photo URLs are preserved with original vector fallbacks. Product photos should be verified/replaced before launch.

## Preview
Open `index.html` directly for the local demo, or run `python3 -m http.server 8080` in this folder and visit `http://localhost:8080`. Use the staff demo link at the bottom to manage the demo menu and update demo order status. Data is stored in this browser only. No real orders are sent. The staff demo has no login and must not be mistaken for secure staff access. No demo data is transferred to the live backend.

## Enable real ordering (fresh Supabase project)
1. Create a Supabase project in your own account. In SQL Editor run `schema.sql` once on a fresh project. It creates the categories, products, staff and orders tables, policies and RPCs, and seeds all ten existing products.
2. In Authentication > Users, create a staff user. Copy its UUID. In SQL Editor, execute `insert into public.staff(user_id) values ('YOUR-STAFF-USER-UUID');` with the actual UUID. Disable public signups if not required. Use a strong unique password. Never put it in source code.
3. In `config.js`, set `url` to your Supabase project URL and `key` to your public publishable or legacy anon key. **Never use a service-role/secret key.** The REST client expects a legacy anon JWT or a publishable key supported by your project gateway; test before enabling public access. Set `publicUrl` to the actual deployment URL for QR sharing. The app uses password auth and server-side staff membership, not client-side passwords. Sessions are held in memory; log in again after reload or expiry.
4. Serve over HTTPS for PWA installation. The app caches the shell and saves the last successful menu locally. Offline checkout is not queued; it fails without clearing the cart. External photos and QR require internet, with fallback artwork for photos. Admin orders and customer statuses refresh every six seconds while their respective screens are open; notifications are in-app/vibration only, not background push.
5. Before public launch, test staff/nonstaff/anonymous access against the deployed database, run end-to-end ordering from two devices, verify stock/option policies, test refresh and iOS installation, and add server-side abuse protection (rate limiting or CAPTCHA) for anonymous order submission. The SQL is provided but has not been executed against a real Supabase instance. No server configuration or credentials are included. Avoid public live deployment until these checks pass.

## Safe GitHub upload
The original repository rejected branch creation (HTTP 403) via the GitHub integration. Do not overwrite main. With write access, run:

```sh
git clone https://github.com/Rapidsteel/Deemah-cafe.git
cd Deemah-cafe
git switch -c v2-development
# Copy the contents of this review folder into the repository root.
git add index.html config.js manifest.webmanifest sw.js icon-192.png icon-512.png schema.sql README.md
git commit -m "Build Deemah Cafe 2.0 review version"
git push -u origin v2-development
```

Open a draft pull request against main. Do not merge until the preview is approved and backend launch checks pass. Use a separate preview host or local server; no change to existing GitHub Pages source is necessary. Updating a service worker requires changing its cache version when the shell changes.

## Review tests
JavaScript syntax checked with Node. In Chromium using injected HTML and an in-memory storage substitute: all ten menu items, search, drink customization, cart quantity, local demo checkout, staff status updates, category creation, sold-out toggle, RTL and dark mode passed without browser JavaScript errors. The sandbox blocks direct browser navigation, so real localStorage reload persistence, service-worker offline reload, actual external images and real Supabase integration were not verified.
