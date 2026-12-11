# Nex30

Nex30 is now a Tamil wisdom and quotes app. The new Flutter entry point lives in `lib/kural/`: Home, Explore, Widget Studio, and Profile use one dark navy and teal visual system. Free reading and favorites work without an account; the bundled catalog contains all 1,330 Thirukkural verses with Tamil and English text. The Android home-screen widget reads this offline catalog. Pro account, mood, collection, and widget settings use Supabase and RevenueCat.

## Local run

Use `env.example.json` as the template for `env.json` with the same project's public Supabase URL and publishable key. Put only public keys here. Brevo, OTP hashing, service-role and RevenueCat webhook secrets belong in Supabase function secrets.

```powershell
flutter pub get
flutter run
```

A debug build without Supabase keys opens the bundled catalog in local-only mode. A release build requires Supabase configuration.

## Supabase rollout

The migration `supabase/migrations/20261211000000_kural_quotes.sql` adds the new quote, collection, favorite, widget, config, and OTP tables. The following `20261211010000_retire_resolution_tables.sql` migration permanently removes the old goal, action, log, measurement, and AI usage tables and the old AI columns on profiles. Apply both to the **existing Nex30 project** in order. Auth users, profiles, and RevenueCat entitlement fields remain.

Sign-up codes and password reset codes are emailed by Supabase Auth itself. In the dashboard, set Authentication › Emails to custom SMTP (Brevo), paste `supabase/templates/otp.html` into **Confirm signup** and **Magic Link**, and `supabase/templates/reset.html` into **Reset password**. No Edge Function or Brevo API key is involved.

Deploy `revenuecat-webhook` and `delete-account`. `supabase/config.toml` lets the webhook check its own secret; keep `delete-account` authenticated. Set `REVENUECAT_WEBHOOK_AUTH` as a function secret and point RevenueCat to `revenuecat-webhook`. RevenueCat must define the `pro` entitlement and public platform keys in `env.json`. Set store products in their dashboards.

The bundled catalog was generated from `data/raw/thirukkural.json`, `data/raw/detail.json`, the free entries in `data/editorial_quotes.json`, and the curated Sagius selection in `data/raw/sagius_selected_en.json` with Nex30 Tamil renderings in `data/sagius_translations.json`. See `data/SAGIUS_ATTRIBUTION.md` for the source and license. Rebuild the app asset and SQL Editor seed with:

```powershell
python scripts/build_quote_catalog.py
python scripts/build_sql_editor_seed.py
```

### Seed from Supabase SQL Editor

For a database after both migrations, run `supabase/seeds/01_quotes.sql` through `22_quotes.sql` **one file at a time, in numeric order**. Each file holds up to 100 quotes and is under 90 KB. Then run `supabase/seeds/99_finalize.sql` once. It checks the totals and increments `app_config.quotes_version` so installed apps sync. The result should show `1330 | 10 | 10 | 50 | 795` for Kurals, free Nex30 Originals, Pro Nex30 Originals, sourced quotes and the other Tamil books, followed by the new version number. If a batch fails or the browser closes, rerun that batch and continue; inserts upsert by ID and do not create duplicates, so a database seeded earlier is updated by the same steps. `seed_all.sql` is too large for the SQL Editor; it is retained only for direct database connections such as `psql`.

The source Thirukkural dataset is Apache-2.0 licensed; see `assets/data/THIRUKKURAL_LICENSE.txt`. The seed includes Tamil verses and the source's English couplets, without its modern commentary fields. Nex30 Originals are new app-authored content, not presented as classical literature. Additional licensed literature can be added through the same `quotes` schema later.

## Light and dark

Readers choose Phone, Light or Dark under Profile › Appearance. Colours live in `KuralColors.light` and `.dark` in `lib/kural/kural_theme.dart`; screens read them with `context.colors`. The Deep glass widget design is light or dark with that choice, in the app and on the home screen (on Android 12+ and iOS it follows the phone by itself when set to Phone). The other widget designs and the lock screen card do not change.

## Books

Besides Thirukkural the catalog holds Avvaiyar's Aathichoodi, Konrai Vendhan, Moothurai and Nalvazhi, Bharathiyar's Pudhiya Aathichoodi, Pappa Paattu and Achamillai, and Naaladiyar. The Tamil is read by `scripts/build_tamil_works.py` from the Project Madurai pages in `data/raw/project_madurai/`; keep their header pages intact. Project Madurai asks to be contacted before its texts are distributed online, so do that before release. The English meanings in `data/tamil_works_english.txt` are Nex30's own and should be checked by a Tamil reader; Naaladiyar has none yet, and its verses 138, 364 and 399 are left out because the source text is unreadable there. A `!` tag in that file keeps a line off widgets and the lock screen.

Free readers open the first 20 Thirukkural and 5 Naaladiyar chapters, and the first lines or verses of the other books; the numbers are `free` in `lib/kural/books.dart`. Search and Explore follow the same limit. This is a limit in the app only: the texts are public domain, ship inside the app and are readable from Supabase. The daily thought may come from anywhere in the books, so free readers get a taste of the rest.

The widget and lock screen rotate through every line short enough to fit, in an order seeded once per phone (`rotation_seed`), so that two readers rarely see the same thought on the same day.

The REST importer remains available for a future automated catalog: validate with `python scripts/import_quotes.py --validate-only`, then set `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` as process environment variables and run it. Do not put the service key in `env.json` or source control.

## Widgets

Android: `KuralWidgetProvider.kt` is declared in the manifest and uses `home_widget` shared preferences. The free widget changes its daily thought; Pro can tap Daily, Sad, Focus, or Calm on the widget. Android widget placement and lock-screen support depend on the launcher/device. A WorkManager task refreshes the local catalog daily when the OS permits.

iOS: `KuralWidget` is a WidgetKit extension with App Group `group.com.fynux.nex30.kuralwidget` and iOS 17 minimum for interactive AppIntent buttons. It has been added to `Runner.xcodeproj`. On a Mac, enable that App Group for both Runner and KuralWidget in Signing & Capabilities, set a development team, then build and test in Xcode. iOS widget refresh times are scheduled requests, not guaranteed exact execution times.

## Lock screen and widget designs

Most Android phones do not allow app widgets on the lock screen, so Nex30 can show today's thought there as a silent notification. The reader turns it on in Widget Studio, which explains it before Android asks for notification permission. `LockScreenThought.kt` refreshes it about once an hour and restores it after a restart. Many phones show lock screen notifications as icons only; the app cannot change that, so it tells the reader where the setting is.

Free readers get one thought a day, changing at their own midnight, in the app, the widget and on the lock screen. Pro readers can pick a mood and ask for the next thought from all three, and choose a 1 or 3 hour rotation. The rotation rule is `thoughtSlot` in `quote.dart`, repeated in `KuralThought.kt` and `KuralWidget.swift`. What is free and what is Pro is listed in `plan_card.dart`; the lock screen notification never advertises. iPhone uses the WidgetKit lock screen sizes.

There are eight widget designs; Deep glass is free and the others need Pro. Apply `supabase/migrations/20261212000000_widget_designs.sql` before release, or a Pro reader's new design will not be kept in their account. To add a design, change `lib/kural/widget_designs.dart`, add the matching `kural_widget_<id>.xml` and its line in `KuralWidgetProvider.kt`, and extend the database check.

Pro readers choose one of six moods (✨ Daily, 😢 Sad, 🎯 Focus, 😌 Calm, 😰 Anxious, 😠 Angry) on Home, in the Widget Studio, on the widget or on the lock screen card; all four stay in step. Apply `supabase/migrations/20261213000000_widget_moods.sql`, or Anxious and Angry will not be kept in the account.

## Verification

```powershell
flutter test
flutter build apk --debug
```

Before release, test OTP delivery and rate limits against the deployed functions, new and existing account login, RevenueCat purchases/restores/webhook entitlements, favorite sync across devices, widget mood buttons, account deletion, and both iOS and Android widgets on physical devices.
