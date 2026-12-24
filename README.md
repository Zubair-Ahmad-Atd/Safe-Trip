# Nigehban

**Safar mein aap ke apno ki nazar.** A personal-safety app for Karachi commuters: start a trip, and if something goes wrong a silent signal sends your family your live location, photos and audio, before a snatcher can switch the phone off.

Built for CodeStorm Hack Day Karachi (Mehfooz track). Prototype work started on 24 Dec 2026; the current version (2.x) was built and tested on 24–25 Dec 2026 with the help of an AI coding assistant (Claude).

- **Live website:** https://nigehban-kappa.vercel.app
- **Try it without an account:** https://nigehban-kappa.vercel.app/demo (simulated trip, no real alerts)
- **Android app download:** https://nigehban-kappa.vercel.app/download
- **Android app source:** [`mobile/`](mobile) (Flutter)
- **Family website source:** this folder's root (Next.js on Vercel: `app/`, `components/`, `lib/`)
- **Backend:** [`supabase/setup.sql`](supabase/setup.sql) (Supabase Postgres, Auth, Storage, Realtime, pg_cron)

## The problem

Mobile snatching is common in Karachi. Existing panic apps need you to unlock the phone and press a button, and once the phone is snatched and switched off, nothing reaches the family. Nigehban sends evidence to the cloud *during* the incident and raises an alert by itself if the phone goes silent.

## How it works

1. **Add your nigehban (guardians).** In the app you add Ammi, Abbu or a brother. Each gets an 8-character code (shared via WhatsApp or emailed). When they enter the code on the website or in the app, they are linked. Typing an email alone gives no one access.
2. **Start a trip.** Pick how long it should take. The phone shows a black screen and sends location and battery every 10 seconds.
3. **End with your PIN** when you arrive.

An alert is raised when any of these happen:

| Trigger | How |
|---|---|
| Silent signal | 3 quick taps on the black screen |
| SOS | SOS button in the app (no trip needed) |
| Duress PIN | A second PIN: the trip looks "ended" to the attacker, but an alert goes out |
| Wrong PIN | 5 wrong PINs |
| Power menu | Someone holds the power button to switch the phone off (Android) |
| Timer | Trip time runs out without the PIN |
| Phone goes silent | No signal from the phone for 90 seconds (checked in the cloud every 30 s) |
| Family reports theft | "Phone chhin gaya" button on the website |

On an alert, the app uploads photos from the back and front camera and 10-second audio clips. Family members get an app notification, a red alert with a siren on the website, and (if configured) an email.

## How AI is used

On the website, a family member can press **AI report** on an alert. The server (never the browser) sends the alert's photos, audio clips, time and locations to **Google Gemini** and gets back a structured report in Roman Urdu: summary, time, place, what was heard, number of people, clothing, vehicle, weapon mentioned, and how clear the evidence is. The prompt forbids identifying anyone and tells the model to write "maloom nahi" (unknown) when unsure. The report can be printed, saved as PDF or shared on WhatsApp. If Gemini is unavailable, the trip's plain facts are shown instead. The original photos and audio stay one tab away.

## First-time guide

The website, the demo and the app each open a short step-by-step tour for new users, and it can be replayed from the **Guide** button. The app also has a practice screen for the 3-tap signal that alerts nobody.

## Privacy and security

- Row Level Security on every table: a user sees only their own data and the data of people who linked them by code.
- Evidence recorded "before an alert" is hidden from family until an alert happens, and deleted automatically after a safe trip. Evidence from an alert cannot be deleted, even by the phone's owner (so a thief can't wipe it).
- PINs are stored only as hashes. The Gemini key lives only on the server.
- Users can delete their account and all data from the app or website.

## Tech stack

Flutter (Android), Next.js 16 + React 19, Supabase (Postgres, Auth, Storage, Realtime, pg_cron, pg_net), Google Gemini API, Brevo (alert email), Leaflet + OpenStreetMap.

## Screenshots

| | | |
|---|---|---|
| ![Intro](docs/screenshots/app-1-intro.png) | ![Home](docs/screenshots/app-3-home.png) | ![Add guardian](docs/screenshots/app-4-add-nigehban.png) |
| ![Landing](docs/screenshots/web-1-landing.png) | ![Family dashboard during an alert](docs/screenshots/web-3-family-dashboard-alert.png) | ![AI report](docs/screenshots/web-4-ai-report.png) |

## Run it yourself

1. **Supabase:** create a free project, open SQL Editor, paste [`supabase/setup.sql`](supabase/setup.sql) and Run. It is safe to run again.
2. **Website:** deploy the repository root on Vercel with these environment variables (see [`.env.example`](.env.example)): `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_KEY` (publishable key), `GEMINI_API_KEY`. Optional `DATABASE_URL` runs `setup.sql` on every deploy.
3. **App:** in `mobile/`, copy `env.example.json` to `env.json`, fill in the same URL and key and the website address, then
   `flutter build apk --release --dart-define-from-file=env.json`
   To publish it on the website, build with `--split-per-abi` and copy the arm64 file to `public/nigehban.apk` and the armeabi-v7a file to `public/nigehban-arm32.apk`.
4. **Email alerts (optional):** add a Brevo API key, sender email and site URL to the `app_config` table (see the comment in `setup.sql`).

## Honest status

Tested: 54 automated database checks; the full flow on an Android emulator (sign up, link a guardian by code, trip, 3-tap alert, photos and audio uploaded, alert notification on the guardian's phone, cloud alert when the phone goes silent); the website in Chrome (linking by code, live alert, evidence, report with a mocked Gemini). The earlier version ran on a real phone against hosted Supabase.

The 2.2 redesign (website and app) was checked in Chrome against a mock backend and by the GitHub Actions build; the app changes have not yet been run on a real phone.

Not yet proven: the power-menu alert on real phones (some brands may block it), photos are taken only while the app's trip screen is open, email alerts and Gemini were not tested end-to-end with live keys, and the app is distributed as an APK, not through the Play Store. Nigehban does not replace the police: in danger, call 15.

## License

MIT
