# Nex30

A personal resolution guide: decide what to change, choose how to change it,
and keep the plan going through the year.

Understand me → Choose resolutions → Personalize my plans → Guide my day →
Review and adjust.

Flutter, Supabase, Brevo email OTP, RevenueCat (Google Play Billing) and Gemini.

## How it works

- **Onboarding** asks one skippable question per screen, then each chosen
  resolution asks its own few questions. Interests order the suggestions without
  hiding other areas; search and free text let people add any resolution. For a
  custom resolution, the person chooses its area, plan type, outcome and, for
  routines or projects, a first action. A final summary shows what starts now,
  what is saved for later, and a Free or Pro choice before optional registration.
- **Plans are chosen, not assigned:** a first step, optional actions with their
  own days or times, and a summary before anything starts. All editable
  without AI. Resolutions not started now are saved for later.
- **Three tabs about one resolution at a time**, switched from the top:
  **Today** (the next step, with one button), **Journey** (how it is going and
  one thing to improve) and **My plan** (their words, their reason, steps,
  times and notifications).
- **Praise after each step**, with milestones and "how did it feel?". A step
  that keeps feeling hard is offered smaller.
- **Notifications** the person sets: a morning plan, an evening "did you do
  it?", a time per step, and a good word the morning after a good day.
- Steps done are never treated as proof of a result.
- **Weekly review** shows current and suggested plans side by side and changes
  nothing until accepted.
- **No sign-in wall.** Everything works on the phone; signing in adds backup and
  sync. Onboarding answers stay on the phone.

### Drinking habits

Help with drinking is **off in release builds** until someone clinically
qualified has reviewed the questions and wording in
`lib/domain/catalog.dart`. It never uses AI, sets no targets or tapering, and
keeps its reminders off the lock screen. The AI functions refuse alcohol
topics on the server too. To enable it after review:

```powershell
flutter build appbundle --release --dart-define=DRINKING_SUPPORT=true
```

## Run it

The app reads `env.json` at startup, so with your keys in it a plain
`flutter run` connects to your server. The file must exist for a build to
succeed; copy it from `env.example.json`.

Without keys, debug and profile builds keep everything on the device; any
email and password sign you in (any 6 digits as the code), the AI is a stand-in,
and purchases are simulated.

```powershell
flutter run
```

Release builds without configuration refuse to start, so demo mode cannot ship.

## Project layout

```
lib/
  core/        config, theme, router, offline cache and sync queue, widgets
  domain/      resolution catalog, scheduling and review rules (pure Dart)
  features/    onboarding, today, resolutions, week, progress, review, auth,
               paywall, profile
  services/    plan builder, AI, supabase, revenuecat, notifications
  state/       AppController (single source of app state, Riverpod)
supabase/
  migrations/  tables, row-level security, server-side limits
  functions/   ai-plan, ai-adjust, ai-coach, rc-webhook-sync, delete-account
test/          rules, sync, and a walk through every screen
```

## Go live

### 1. Client keys

```powershell
Copy-Item env.example.json env.json
```

Fill in `env.json` (gitignored). It takes **public** values only: the Supabase
URL and anon/publishable key, and the RevenueCat public SDK keys.

```powershell
flutter run
```

`env.json` is packaged inside the app, so never put a secret in it. A test
checks this.

### 2. Gemini API key

1. Open <https://aistudio.google.com/apikey> and sign in with a Google account.
2. Accept the terms, then **Create API key** (pick or create a Google Cloud
   project).
3. Copy the key. It goes into Supabase only: not into `env.json`, git or a chat.

On the free tier Google may use what is sent to improve its products, and
people may review it. The app sends goals, step names and notes, so turn on
billing for that Cloud project before real users arrive, and read the current
[Gemini API terms](https://ai.google.dev/gemini/terms).

### 3. Supabase

The CLI runs through `npx` (Node 20 or later), from the project folder:

```powershell
npx supabase login
```

```powershell
npx supabase link --project-ref YOUR_PROJECT_REF
```

```powershell
npx supabase db push
```

```powershell
npx supabase functions deploy --use-api
```

Set the server secrets. The dashboard (**Edge Functions → Secrets**) keeps them
out of your terminal history; the command line works too:

```powershell
npx supabase secrets set GEMINI_API_KEY=your_key
```

```powershell
npx supabase secrets set REVENUECAT_WEBHOOK_AUTH=a_long_random_string
```

`npx supabase secrets list` shows which are set, never their values. To replace
a leaked key, delete it in AI Studio, create a new one and set it again. The AI
uses the `gemini-flash-latest` alias; to pin a version, also set
`GEMINI_MODEL`.

### 4. Check the AI before relying on it

The AI functions have not been run against Gemini. With a signed-in test
account, check each of these and read the answers:

1. "Suggest steps" on a plan, for a clear and a vague resolution (one question
   should come back and cost nothing).
2. "Make this easier", and "Review my progress" in the weekly review.
3. "Ask the AI coach" under Journey: the advice should match the records.
4. A wrong `GEMINI_API_KEY`: the app should show an error and the allowance
   should be unchanged.
5. The third free request: the paywall should open.
6. A resolution about alcohol: no suggestion, and the allowance unchanged.

Errors are in the dashboard under **Edge Functions → (function) → Logs**.

Also set a budget alert and a request quota on the Gemini key in Google Cloud.
The database has its own server-wide monthly cap (`app_limits`).

### 5. Brevo OTP email

In the Supabase dashboard:

1. **Authentication → SMTP**: host `smtp-relay.brevo.com`, port `587`, your
   Brevo SMTP login, and the SMTP key as password. Use a verified sender.
2. **Authentication → Email templates**: paste `supabase/templates/otp.html`
   into both **Confirm signup** and **Magic Link** (new users get the first,
   returning users the second), and `supabase/templates/reset.html` into
   **Reset Password**. Upload `nex30-icon.png` from the same folder to a public
   Storage bucket named `brand`; the emails load it from there.
3. **Authentication → Providers → Email**: OTP length **6**.
4. **Authentication → Rate limits**: raise the email limit before launch.

### 6. Google Play and RevenueCat

1. Play Console: one subscription `pro_membership` with base plans
   `monthly-pro` ($4.99), `annual-pro` ($29.99, add a 7-day free trial offer)
   and `new-year-90d` ($12.99 every 3 months). Turn on the 7-day grace period.
2. RevenueCat: entitlement `pro` with all three products. In the current
   offering use the **Monthly**, **Annual** and **Three Month** package types.
3. RevenueCat → Integrations → Webhooks:
   URL `https://YOUR_PROJECT_REF.supabase.co/functions/v1/rc-webhook-sync`,
   Authorization header = the `REVENUECAT_WEBHOOK_AUTH` value.

### 7. Release build

Create an upload keystore, then `android/key.properties` (gitignored):

```
storeFile=C:/path/to/upload-keystore.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

```powershell
flutter build appbundle --release
```

### Play Store checklist

- The application id is `com.fynux.nex30`. It is permanent after first upload.
- Publish a privacy policy and set `PRIVACY_URL` / `TERMS_URL`.
- Data safety form: email and user content are collected; goal text and notes are sent to
  Google's Gemini API. Account deletion is in Profile, and Play also asks for a
  web link where users can request it.
- New personal developer accounts must run a closed test (12 testers, 14 days)
  before production. Start it early.

## Plan limits

| | Free | Pro |
|---|---|---|
| Active resolutions | 3 | Unlimited |
| AI requests | 2 in total | 60 a month |
| Progress history | 4 weeks | 12 weeks |
| Reminders, offline use, pause, move, correct past days | Yes | Yes |

Goal and AI limits are enforced in the database. The AI numbers are
placeholders until real cost per request is measured. If you change a limit,
change `lib/core/config/env.dart` and the migration together.

## Checks

```powershell
flutter analyze
```

```powershell
flutter test
```
