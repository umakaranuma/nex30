# Nex30: release and subscription setup, in order

Updated 11 December 2026. Tick each box as you go. Store listing text, graphics
and the App content answers are in [PLAY_STORE.md](PLAY_STORE.md). Console menu
names change now and then; if one differs, search for it in the console.

## Names to type exactly

| What | Value |
|------|-------|
| Package name | `com.fynux.nex30` |
| Subscription product ID | `nex30_pro` |
| Subscription name | `Nex30 Pro` |
| RevenueCat entitlement | `pro` |
| RevenueCat offering | `default` |
| Webhook URL | `https://epqouxcywwltwtpvnczq.supabase.co/functions/v1/revenuecat-webhook` |

One subscription, three base plans:

| Plan in the app | Price (US$) | Base plan ID | Billing period | RevenueCat product | RevenueCat package |
|-----------------|-------------|--------------|----------------|--------------------|--------------------|
| Monthly | 4.99 | `monthly` | Monthly | `nex30_pro:monthly` | Monthly (`$rc_monthly`) |
| Quarterly | 12.99 | `quarterly` | Every 3 months | `nex30_pro:quarterly` | Three Month (`$rc_three_month`) |
| Yearly | 29.99 | `yearly` | Yearly | `nex30_pro:yearly` | Annual (`$rc_annual`) |

IDs can never be changed or reused, so type them carefully. The app lists these
prices until the store answers (`_listPrices` in `lib/kural/pro_sheet.dart`); if
you change a price in Play Console, change it there too.

## Where things stand

| Part | State |
|------|-------|
| Sign-up and password reset emails | Working |
| Purchase code, three plans, restore, manage | Done |
| `revenuecat-webhook` and `delete-account` | **Not deployed** |
| Privacy, terms and deletion web pages | Live |
| Signed bundle, version 1.0.0+1 | Built |
| RevenueCat key in `env.json` | Empty |

**Order matters.** Upload the bundle (Part 3) before the subscription can be
created. Start the closed test early: a personal account needs 12 testers opted
in for 14 days in a row. Do Parts 4 to 7 while those days pass.

---

## Part 1. Server

- [ ] **1.1 Deploy the two functions.** Sign in with the Supabase account that
  owns the Nex30 project (this replaces the account the CLI uses now):

```powershell
npx supabase login
```

```powershell
npx supabase functions deploy --project-ref epqouxcywwltwtpvnczq
```

- [ ] **1.2 Webhook secret.** Make a random string and keep it for step 6.8:

```powershell
[guid]::NewGuid().ToString('N') + [guid]::NewGuid().ToString('N')
```

  Add it in Supabase Dashboard › Edge Functions › Secrets, name
  `REVENUECAT_WEBHOOK_AUTH`.
- [ ] **1.3 Widget migrations.** In the SQL Editor, run
  `20261212000000_widget_designs.sql` and `20261213000000_widget_moods.sql`
  from `supabase/migrations/`. Running them again does no harm.

## Part 2. Play Console account

- [ ] **2.1** https://play.google.com/console: pay the US$25 fee and finish
  identity verification. This can take a few days.
- [ ] **2.2** Create the payments profile (needed to sell subscriptions). If your
  country is not offered, sort that out before going further.

## Part 3. Upload the bundle

- [ ] **3.1** Build it (already built if you have not changed anything):

```powershell
flutter build appbundle --release
```

  File: `build\app\outputs\bundle\release\app-release.aab`
- [ ] **3.2** All apps › **Create app**: values in PLAY_STORE.md, Step 2.
- [ ] **3.3** Dashboard › finish **Set up your app**: store listing, store
  settings and App content (PLAY_STORE.md, Steps 3 to 5).
- [ ] **3.4** Test and release › Testing › **Internal testing** › Create new
  release. Keep **Play App Signing** on. Upload the `.aab`. Release name
  `1.0.0 (1)`, paste the release notes, Next, then **Save and publish**.
- [ ] **3.5** Same page › **Testers** tab › Create email list, add your Gmail,
  tick the list, Save. Copy the link, open it on your phone, accept, install from
  Play. The link can take a few hours to work the first time.
- [ ] **3.6** Testing › **Closed testing** › Manage track › Create new release ›
  add the same bundle from the library. Under **Testers**, add at least 12 Gmail
  addresses, choose countries, send them the opt-in link. Google reviews this
  release first. The 14 days count from when they opt in.
  Someone on the internal list cannot also be in the closed test, so keep your
  testing account in only one.

## Part 4. Create the subscription

- [ ] **4.1** Monetise with Play › Products › **Subscriptions** › Create
  subscription. Product ID `nex30_pro`, name `Nex30 Pro`.
- [ ] **4.2** Edit subscription details › add these benefits, then save:
  - `All nine books, every line`
  - `Moods: sad, focus, calm and more`
  - `A new thought whenever you want`
  - `Extra widget designs and Tamil fonts`
- [ ] **4.3** **Add base plan**: ID `monthly`, **Auto-renewing**, billing period
  Monthly. Set countries and price US$4.99, Save, **Activate**.
- [ ] **4.4** Add base plan `quarterly`, Auto-renewing, **Every 3 months**.
  Price US$12.99, Save, Activate.
- [ ] **4.5** Add base plan `yearly`, Auto-renewing, **Yearly**. Price US$29.99,
  Save, Activate.

  Play converts the US price into other currencies; check the ones that matter to
  you. Leave grace period and account hold as they are.
- [ ] **4.6** The 7 day free trial, on **both** `quarterly` and `yearly` (not
  `monthly`). For each: **Add offer**, pick the base plan, offer ID `trial-7d`,
  eligibility **New customer acquisition** › **Never had this subscription** (one
  trial per person, whichever plan), **Add phase** › **Free trial** 7 days, Save,
  **Activate**. The app shows the trial and "Start 7 days free" by itself;
  nothing extra is needed in RevenueCat.

## Part 5. Google Cloud key

RevenueCat uses it to check purchases with Google. It can take **up to 36
hours** to start working, so do it early.

- [ ] **5.1** https://console.cloud.google.com: create a project `nex30` and
  select it.
- [ ] **5.2** APIs & Services › Library: enable **Google Play Android Developer
  API**, **Google Play Developer Reporting API** and **Cloud Pub/Sub API**.
- [ ] **5.3** IAM & Admin › Service Accounts › Create service account, name
  `revenuecat`. Roles: **Pub/Sub Editor** and **Monitoring Viewer**. Done.
- [ ] **5.4** Open it › Keys › Add key › Create new key › **JSON**. The file
  downloads. It is a password: keep it out of the project, email and chat. If key
  creation is blocked, turn off the policy
  `iam.disableServiceAccountKeyCreation` under IAM & Admin › Organization
  policies.
- [ ] **5.5** Play Console › **Users and permissions** › Invite new users. Email:
  `client_email` from the JSON file. App permissions: add Nex30. Account
  permissions:
  - View app information and download bulk reports
  - View financial data, orders and cancellation survey responses
  - Manage orders and subscriptions
  - Manage store presence

## Part 6. RevenueCat

- [ ] **6.1** Sign up at https://app.revenuecat.com and create a project `Nex30`.
- [ ] **6.2** Apps › add a **Play Store** app: name `Nex30 Android`, package
  `com.fynux.nex30`.
- [ ] **6.3** In that app, upload the JSON under **Service Account Credentials
  JSON** and save. Delete the downloaded file. Wait for **Valid credentials**
  (editing a subscription's description in Play Console speeds it up).
- [ ] **6.4** Same page › **Connect to Google** › copy the Topic ID. Play Console ›
  Monetise with Play › **Monetisation setup** › Real-time developer
  notifications: paste it, choose **Subscriptions, voided purchases, and all
  one-time products**, save, **Send test notification**. RevenueCat should show a
  recent **Last received**. (A permission error here: give the service account
  Pub/Sub Admin.)
- [ ] **6.5** Product catalog › **Products** › import `nex30_pro:monthly`,
  `nex30_pro:quarterly`, `nex30_pro:yearly`.
- [ ] **6.6** Product catalog › **Entitlements** › New: identifier `pro`,
  description `Nex30 Pro`. Attach all three products.
- [ ] **6.7** Product catalog › **Offerings** › New: identifier `default`,
  description `Nex30 Pro plans`. Add three packages, picking the identifier from
  the list: **Monthly**, **Three Month**, **Annual**. Attach the matching product
  to each, save, and set the offering as **default (current)**.
- [ ] **6.8** Integrations › **Webhooks** › Add: the webhook URL above,
  **Authorization header value** = the string from 1.2, both production and
  sandbox. Send a test event: expect 200.
- [ ] **6.9** Project settings › **API keys** › copy the Play Store **public**
  key, which starts with `goog_`.

## Part 7. Connect the app and test

- [ ] **7.1** In `env.json` set `REVENUECAT_PUBLIC_GOOGLE_KEY` to the `goog_`
  key. Never an `sk_` or `test_` key.
- [ ] **7.2** In `pubspec.yaml` raise the version (`1.0.0+2`; every upload needs
  a higher number after `+`), build, and upload to Internal and Closed testing.
- [ ] **7.3** Play Console, account level › Settings › **License testing**: add
  your Gmail so test purchases are free.
- [ ] **7.4** On a phone that installed from Play: sign in, open the Pro sheet.
  You should see Monthly, Quarterly and Yearly with your prices. Buy one with the
  test card; Pro should switch on within seconds.
- [ ] **7.5** Check the server agrees, in the SQL Editor:

```sql
select email, is_pro, pro_expires_at from public.profiles where is_pro;
```

- [ ] **7.6** Try Restore purchases, Manage subscription, cancel, sign out and in
  again, and Delete account on a spare account. Test subscriptions renew every
  few minutes and then end; that is expected.

## Part 8. Production

- [ ] **8.1** Make the reviewer's account in the app, switch Pro on, and put its
  email and password in App content › App access:

```sql
update public.profiles set is_pro = true, pro_expires_at = null
where email = 'REVIEW_EMAIL';
```

- [ ] **8.2** After 14 days: Dashboard › **Apply for production**. Review usually
  takes up to 7 days.
- [ ] **8.3** After approval: Production › Create new release › choose countries ›
  roll out.
- [ ] **8.4** Before launch, settle the content rights note in PLAY_STORE.md.

## If something goes wrong

| What you see | Cause |
|--------------|-------|
| "Plans are not available on this device yet" | Empty key in this build, offering not current, base plans not active, or app not installed from Play |
| Only some plans show | That base plan is not active, or its package was not picked from the list |
| Paid, but Pro stays off | RevenueCat › Webhooks shows the reply. 401: the two secrets differ; 404: not deployed |
| RevenueCat "Invalid Play Store credentials" | Wait up to 36 hours; check the permissions in 5.5 |
| Play says version code already used | Raise the number after `+` in `pubspec.yaml` and build again |
| "This service is not available yet" on Delete account | Functions not deployed (1.1) |
