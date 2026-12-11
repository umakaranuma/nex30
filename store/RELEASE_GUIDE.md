# Nex30: release and subscription setup, in order

Checked on 11 December 2026. Tick each box as you go. Store listing text,
graphics and the App content answers are in [PLAY_STORE.md](PLAY_STORE.md).

| Name | Value |
|------|-------|
| Package name | `com.fynux.nex30` |
| Supabase project | `epqouxcywwltwtpvnczq` |
| Subscription product ID | `nex30_pro` |
| Base plan IDs | `monthly`, `annual` |
| RevenueCat entitlement | `pro` (must be exactly this) |
| Webhook URL | `https://epqouxcywwltwtpvnczq.supabase.co/functions/v1/revenuecat-webhook` |

## Where things stand

| Part | State |
|------|-------|
| Purchase code in the app (RevenueCat SDK, Pro sheet, restore, manage) | Done |
| Webhook code that switches Pro on | Written, **not deployed** |
| Sign-up and password reset emails | Sent by Supabase Auth through your Brevo SMTP |
| `delete-account` | **Not deployed**, so deleting an account fails |
| Quotes in Supabase | Loaded |
| Privacy, terms and deletion web pages | Live |
| Signed bundle (version 1.0.0+1) | Built |
| RevenueCat key in `env.json` | Empty |

**Timing.** A personal developer account needs 12 testers for 14 days in a row
before production. Start Part 3 as early as you can and do Parts 4 to 7 while
those days pass. Uploading new builds does not restart the count.

---

## Part 1. Backend (do this first)

- [ ] **1.1 Email codes.** Supabase Dashboard › Authentication › Emails: custom
  SMTP with Brevo (done). In **Templates**, paste
  `supabase/templates/otp.html` into both **Confirm signup** and **Magic Link**,
  and `supabase/templates/reset.html` into **Reset password**. The app asks for a
  6 digit code, so each template must show `{{ .Token }}`.
- [ ] **1.2 Widget migrations.** In the SQL Editor, run
  `20261212000000_widget_designs.sql` and `20261213000000_widget_moods.sql`
  from `supabase/migrations/`. Running them again does no harm.
- [ ] **1.3 Test on your phone:** `flutter run --release`, create an account,
  receive the code, sign in. Then reset the password once.
- [ ] **1.4 Deploy the two functions** from `E:\fynux\nex30`. Sign in with the
  Supabase account that owns the Nex30 project (this replaces the account the
  CLI is signed in to now):

```powershell
npx supabase login
```

```powershell
npx supabase functions deploy --project-ref epqouxcywwltwtpvnczq
```

- [ ] **1.5 Webhook secret.** Make a random string, then add it in Dashboard ›
  Edge Functions › Secrets as `REVENUECAT_WEBHOOK_AUTH` (used again in 6.7):

```powershell
[guid]::NewGuid().ToString('N') + [guid]::NewGuid().ToString('N')
```

## Part 2. Play Console account

- [ ] **2.1** https://play.google.com/console: pay the US$25 fee and finish
  identity verification.
- [ ] **2.2** Setup › Payments profile: create it. Subscriptions need it. If your
  country is not offered, stop and sort that out first.

## Part 3. Create the app and upload the bundle

- [ ] **3.1** All apps › Create app (values in PLAY_STORE.md, Step 2).
- [ ] **3.2** Fill the store listing, store settings and App content
  (PLAY_STORE.md, Steps 3 to 5).
- [ ] **3.3** Testing › Internal testing › Create new release. Keep **Play App
  Signing** on. Upload
  `build\app\outputs\bundle\release\app-release.aab`, save and roll out.
- [ ] **3.4** Testers tab: add your Gmail addresses, open the opt-in link on your
  phone and install from Play.
- [ ] **3.5** Testing › Closed testing: release the same bundle, add at least 12
  testers and send them the opt-in link. This starts the 14 days.

To rebuild the bundle at any time:

```powershell
flutter build appbundle --release
```

## Part 4. Create the subscription in Play Console

The upload in 3.3 must be done first.

- [ ] **4.1** Monetise with Play › Products › Subscriptions › Create
  subscription. Product ID `nex30_pro`, name `Nex30 Pro`. An ID can never be
  reused, so type it carefully.
- [ ] **4.2** Add base plan `monthly`: auto-renewing, billed every month. Set the
  price and **Activate**.
- [ ] **4.3** Add base plan `annual`: auto-renewing, billed every year. Set the
  price and **Activate**.
- [ ] **4.4** Optional free trial: Add offer on a base plan, with a free phase.
  The app shows "Start N days free" by itself.

## Part 5. Google Cloud key

This lets RevenueCat check purchases with Google. It can take **up to 36 hours**
to start working, so do it early.

- [ ] **5.1** https://console.cloud.google.com: create a project, for example
  `nex30`, and select it.
- [ ] **5.2** APIs & Services › Library: enable **Google Play Android Developer
  API**, **Google Play Developer Reporting API** and **Cloud Pub/Sub API**.
- [ ] **5.3** IAM & Admin › Service Accounts › Create service account, name
  `revenuecat`. Give it the roles **Pub/Sub Editor** and **Monitoring Viewer**,
  then Done. (If step 6.4 later reports a permission error, use Pub/Sub Admin.)
- [ ] **5.4** Open that account › Keys › Add key › Create new key › **JSON**. A
  file downloads. It is a password: do not put it in the project, email or chat.
  If Google blocks key creation, turn off the policy
  `iam.disableServiceAccountKeyCreation` under IAM & Admin › Organization
  policies.
- [ ] **5.5** Play Console › Users and permissions › Invite new users. Email: the
  `client_email` from the JSON file. App permissions: add Nex30. Account
  permissions:
  - View app information and download bulk reports
  - View financial data, orders and cancellation survey responses
  - Manage orders and subscriptions
  - Manage store presence

## Part 6. RevenueCat

- [ ] **6.1** https://app.revenuecat.com: create project `Nex30`, add a **Play
  Store** app with package `com.fynux.nex30`.
- [ ] **6.2** In that app's settings, upload the JSON from 5.4 under **Service
  Account Credentials JSON** and save. Then delete the downloaded file.
- [ ] **6.3** Wait until it shows **Valid credentials**. To nudge it, edit a
  subscription's description in Play Console and save.
- [ ] **6.4** Same page: **Connect to Google** and copy the Topic ID. In Play
  Console › Monetise with Play › Monetisation setup, paste it under **Real-time
  developer notifications**, choose **Subscriptions, voided purchases, and all
  one-time products**, save, then **Send test notification**. RevenueCat should
  show a recent **Last received** time.
- [ ] **6.5** Product catalog › Products: import `nex30_pro:monthly` and
  `nex30_pro:annual`.
- [ ] **6.6** Entitlements: create `pro` and attach both products. Offerings:
  create `default`, make it **current**, add a **Monthly** package
  (`$rc_monthly`) and an **Annual** package (`$rc_annual`) with the matching
  products.
- [ ] **6.7** Integrations › Webhooks › Add: the webhook URL above,
  **Authorization header value** = `REVENUECAT_WEBHOOK_AUTH` from 1.5, for both
  production and sandbox. Send a test event: it should answer 200.
- [ ] **6.8** Project settings › API keys: copy the Play Store **public** key,
  which starts with `goog_`.

## Part 7. Put the key in the app and test a purchase

- [ ] **7.1** In `env.json`, set `REVENUECAT_PUBLIC_GOOGLE_KEY` to the `goog_`
  key. Never an `sk_` (secret) or `test_` key.
- [ ] **7.2** In `pubspec.yaml`, raise `version: 1.0.0+1` to `1.0.0+2` (every
  upload needs a higher number), build the bundle, and upload it to Internal and
  Closed testing.
- [ ] **7.3** Play Console (account level) › Settings › License testing: add your
  Gmail, so test purchases are not charged.
- [ ] **7.4** On a phone that installed from Play: sign in, open the Pro sheet,
  buy Monthly with the test card. Pro should switch on within seconds.
- [ ] **7.5** Check the server agrees, in the SQL Editor:

```sql
select email, is_pro, pro_expires_at from public.profiles where is_pro;
```

- [ ] **7.6** Also try: Restore purchases, Manage subscription, cancel, sign out
  and in again. Test subscriptions renew every few minutes and then end; that is
  expected.

## Part 8. Production

- [ ] **8.1** Create the reviewer's account in the app, switch Pro on, and put its
  email and password into App content › App access:

```sql
update public.profiles set is_pro = true, pro_expires_at = null
where email = 'REVIEW_EMAIL';
```

- [ ] **8.2** After 14 days: Dashboard › Apply for production.
- [ ] **8.3** After approval: Production › Create release › choose countries ›
  roll out.
- [ ] **8.4** Before launch, settle the content rights note in PLAY_STORE.md.

## If something goes wrong

| What you see | Cause |
|--------------|-------|
| "Plans are not available on this device yet" | Empty key in this build, offering not current, base plans not active, or app not installed from Play |
| Paid, but Pro stays off | Webhook: check RevenueCat › Webhooks for the response code. 401 means the two values differ; 404 means not deployed |
| RevenueCat "Invalid Play Store credentials" | Wait up to 36 hours; check the permissions in 5.5 |
| "This service is not available yet" on Delete account | Functions not deployed (1.4) |
| No sign-up code email | Check the SMTP password and sender (1.1), then Authentication › Logs and › Rate Limits |
| Email has a link but no code | The template is missing `{{ .Token }}` (1.1) |
