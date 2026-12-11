# Nex30 on Google Play

Prepared 11 December 2026. Replace everything in `[SQUARE BRACKETS]`.

## Fix these before you submit

| # | Missing | Why it blocks you |
|---|---------|-------------------|
| 1 | Publish the website: the pages are in `fynux_web/public/nex30/` but not pushed | Play needs working privacy and deletion links |
| 2 | RevenueCat Google key and subscriptions (key is empty) | The Pro sheet says "Plans are not available on this device yet" |

## Timeline

A **personal** developer account created after 13 November 2023 must run a closed
test with **at least 12 testers, opted in for 14 days in a row**, before it can
publish. Google then reviews the request, usually in about 7 days. Starting on
14 December, that means going live in early January at the earliest. An
**organisation** account (needs a D-U-N-S number) skips this test.

---

## Step 1. Developer account

1. Go to https://play.google.com/console and pay the one-time US$25 fee.
2. Choose Personal or Organisation, then complete identity verification.
3. For paid subscriptions, set up a **payments profile** (Setup › Payments profile).

## Step 2. Create the app (All apps › Create app)

| Field | Value |
|-------|-------|
| App name | `Nex30: Tamil Quotes & Kural` |
| Default language | English (United States) |
| App or game | App |
| Free or paid | Free (Pro is an in-app subscription) |
| Package name (from the build, permanent) | `com.fynux.nex30` |

## Step 3. Main store listing

**Short description** (80 characters at most)

```
Daily Tamil wisdom: Thirukkural and more, with home and lock screen widgets
```

**Full description** (4000 characters at most)

```
Nex30 brings a line of Tamil wisdom to your day, on your home screen, your lock screen and inside the app.

Read Thirukkural, Avvaiyar, Bharathiyar and Naaladiyar, along with short quotes from world thinkers.

FREE
• A new thought every day, in Tamil, English or both
• A home screen widget in the Deep glass design
• Today's thought on your lock screen
• The first chapters of every book
• Save your favourites and share them
• Light and dark themes
• No account needed to read

THE LIBRARY
• Thirukkural: all 1,330 kurals with English meanings
• Avvaiyar: Aathichoodi, Konrai Vendhan, Moothurai and Nalvazhi
• Bharathiyar: Pudhiya Aathichoodi, Pappa Paattu and Achamillai
• Naaladiyar (in Tamil)
• Quotes from Emerson, Thoreau, Franklin, Seneca and others, with Tamil renderings

NEX30 PRO (optional subscription)
• Every chapter and line of all nine books
• Pick your mood: sad, focus, calm, anxious or angry
• Mood buttons on your widget and lock screen
• A new thought whenever you want, or every 1 or 3 hours
• Your own collections
• Tanglish search
• 7 more widget designs, Tamil fonts and share styles

Pro needs a free account. The subscription renews automatically until you cancel it in Google Play.

CREDITS
Tamil literary e-texts: Project Madurai (projectmadurai.org).
World quotes: Sagius (sagius.app), CC BY 4.0.
```

**Release notes** (500 characters at most)

```
First release of Nex30: a daily Tamil thought, Thirukkural and other classics, and home and lock screen widgets.
```

### Tamil listing (optional: Store listing › Manage translations › Tamil)

Have a Tamil reader check it before publishing.

- App name: `Nex30: தமிழ் குறள் & பொன்மொழி`
- Short description: `தினமும் ஒரு தமிழ்ச் சிந்தனை: திருக்குறள், முகப்புத் திரை விட்ஜெட்`

### Graphics

| Asset | Size | File |
|-------|------|------|
| App icon | 512 × 512 PNG, up to 1 MB | `store/play-icon-512.png` |
| Feature graphic | 1024 × 500, no transparency | `store/graphics/feature_graphic_1024x500.png` |
| Phone screenshots | 1080 × 1920 (9:16), 2 to 8 | `store/graphics/screenshots/` (6 images) |

The screenshots are real app screens captured with Pro switched on. Rebuild them
with `python store/make_graphics.py <folder with the captures>`. Retake them
if the app's screens change.

## Step 4. Store settings

| Field | Value |
|-------|-------|
| Category | Books & Reference |
| Tags | Pick up to 5 close to books, quotes and reading |
| Email (shown publicly) | `fynux.bussiness@gmail.com` |
| Website | `https://fynux-web.vercel.app/nex30` |

## Step 5. App content (Policy and programmes › App content)

| Question | Answer |
|----------|--------|
| Privacy policy | `https://fynux-web.vercel.app/nex30/privacy-policy` |
| Ads | No |
| App access | Some features need login. Give a test account with Pro switched on: email `[TEST EMAIL]`, password `[TEST PASSWORD]`. Say: "Profile › Sign in" |
| Content rating | Category "All other app types". In the download: violence, sexuality, gambling themes and alcohol: Yes (text only); fear, language, crude humour: No. User content sharing: No. Online content: Yes; its violence, sexuality and drugs: Yes; its language: No. Age-restricted products: No. Shares location: No. Digital goods: Yes. Cash rewards or NFTs: No. Browser or search engine: No. News or educational: No |
| Target audience | 13 and over (do not tick under 13) |
| News app | No |
| Government app | No |
| Financial features | None |
| Health features | None. Do not advertise mood buttons as help for anxiety or any condition |

### Data safety

**Data collection and security**

| Question | Answer |
|----------|--------|
| Collects or shares required data types | Yes |
| All data encrypted in transit | Yes |
| Account creation methods | Username and password |
| Delete account URL | `https://fynux-web.vercel.app/nex30/delete-account` |
| Delete some data without deleting the account (optional) | No |
| Additional badges | Leave unticked |

**Data types, and usage for each.** Every one is Collected, not Shared, and not
processed ephemerally. Supabase, RevenueCat and Brevo are service providers.

| Data type | Required or optional | Purposes |
|-----------|----------------------|----------|
| Location: Approximate location | Required | App functionality, Analytics |
| Personal info: Name | Optional | Account management |
| Personal info: Email address | Optional | App functionality, Account management |
| Personal info: User IDs | Optional | App functionality, Account management |
| Financial info: Purchase history | Required | App functionality, Analytics |
| App activity: Other user-generated content (collection names) | Optional | App functionality |
| App activity: Other actions (saved thoughts, widget settings) | Optional | App functionality |
| Device or other IDs (RevenueCat's install ID) | Required | App functionality |

Nex30 has no ads and no analytics SDK. If you add one, update this form.

## Step 6. Signing key

Done: the upload key was created on 11 December 2026. Do not create another.

| File (never committed) | Holds |
|------------------------|-------|
| `android/keystore/nex30-upload.jks` | The key (alias `upload`, RSA 2048, valid until 2054) |
| `android/key.properties` | Its password and path |

A copy of both is in `%USERPROFILE%\nex30-keys\` on the build computer. Also
keep one **off that computer** (password manager or private drive): git does not
hold these files, so a fresh clone or `git clean -x` will not have them.

Upload key SHA-256, to compare with Play Console › App integrity:

```
AD:C8:4F:FB:E4:FE:B6:F7:3C:85:67:36:CD:EF:2C:4B:A1:CD:8B:C2:5D:1D:22:BB:01:74:9F:B4:A0:88:07:00
```

On another computer, copy both files back to the paths above
(`android/key.properties.example` shows the format). Without them a release
build is signed with debug keys, which Play rejects.

Keep Play App Signing on: Google then holds the app signing key, and a lost
upload key can be reset from Play Console.

## Step 7. Build

```powershell
flutter build appbundle --release
```

Upload `build/app/outputs/bundle/release/app-release.aab`. Every later upload
needs a higher number after `+` in `pubspec.yaml` (`version: 1.0.0+1`).
The app targets API 36, which meets Google's current requirement.

## Step 8. Subscriptions

1. Upload the first bundle to **Internal testing** (Play needs it before you can add products).
2. Monetise › Subscriptions: create `nex30_pro` with base plans `monthly` and `annual`. Set your prices.
3. In RevenueCat: add the Android app `com.fynux.nex30`, connect a Google service account, create the entitlement `pro`, and an offering with a Monthly and an Annual package.
4. Put the public Google key in `env.json` as `REVENUECAT_PUBLIC_GOOGLE_KEY` (the privacy and terms links are already there).
5. Point the RevenueCat webhook at your `revenuecat-webhook` function (see `README.md`).
6. Rebuild, upload, and test a purchase with a licence tester account.

## Step 9. Test and publish

1. Check Supabase is ready: migrations and seeds applied, functions deployed, sign-up code email arrives.
2. Testing › Closed testing: add at least 12 testers' Gmail addresses and share the opt-in link.
3. Keep them opted in for 14 days; ask them to use the app and send feedback.
4. Dashboard › Apply for production, and describe what you tested and changed.
5. After approval: Production › Create release › choose countries › roll out.

## Before launch: content rights

Project Madurai asks that its header stays with its texts. Nex30 keeps the
notice, but some of these texts are behind Pro, so write to them and confirm
that is acceptable.
