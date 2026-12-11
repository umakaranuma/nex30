# Nex30: application analysis

Written 10 December 2026 from the code at commit `c13d500`. It describes the app
**before** the 30-day sprint redesign, so the screens, onboarding steps and free
AI limit described here have since changed.

Nex30 is a personal resolution guide. It helps a person decide what to change,
choose how to change it, and keep the plan going through the year.

## 1. The journey at a glance

```
First launch
  → 6 questions about you                 (/welcome)
  → for each resolution chosen to start:
        its own questions → your plan     (/setup)
  → "Your starting plan": Free or Pro,
    account / no account / sign in        (/start)
  → Today · My Resolutions · My Week · Progress
```

There is no sign-in wall. Everything except AI help, backup and purchases works
without an account.

## 2. Onboarding questions

One question per screen. Every one can be skipped.

| # | Question | Choices | What the answer changes |
|---|---|---|---|
| 1 | What would you like to improve this year? | Digital balance, Learning, Appearance and confidence, Money, Wellbeing, Relationships, Career, Something else | Which ideas are suggested first |
| 2 | What would you like to work towards? | Search the ideas, or write your own | The resolutions themselves |
| 3 | What usually makes it difficult to stay consistent? | Busy schedule, Forgetting, Low energy, Unclear steps, Taking on too much, own words | "Taking on too much" gives a lighter plan. The rest only goes to AI |
| 4 | How much time can you realistically give yourself? | 10, 20, 30, 60 minutes, Choose later | Daily time budget in My Week, AI plans, "Help me choose" |
| 5 | How would you like us to support you? | Gentle reminders, Clear daily steps, Weekly planning, Progress reviews | **Nothing. It is saved but never used** |
| 6 | Which would you like to start with? | Your picks, up to 3 on Free. "Help me choose" picks 1 or 2 | The rest are saved for later |

If nothing is picked on question 2, question 6 is not shown.

## 3. Questions for each resolution

All are optional. After them the app shows an outcome you can edit, a choice of
first step, suggested actions you can tick or edit, "Add my own", and
"Suggest steps" (AI).

| Resolution | Questions | Result measured by |
|---|---|---|
| Reduce phone screen time | Hours a day now; which apps; when; what to stay under | Screen time hours |
| Improve my English | Current level; what you want to do; days a week | 1–5 self check |
| Learn something new | What; current level; what you want to do; days a week | 1–5 self check |
| Read more | When you could read | 1–5 reflection |
| Improve my dressing sense | Occasions; styles; wardrobe now; buying anything | 1–5 confidence |
| Feel more confident | Where you want to feel it | 1–5 confidence |
| Take care of my appearance | None | 1–5 confidence |
| Manage my money | Save, spend less, repay or understand; amount; by when; currency | Savings or spending |
| Find ways to earn more | Path; days a week | Steps only |
| Sleep better | What gets in the way; wind-down time | 1–5 reflection |
| Move more | What you enjoy; days a week | 1–5 reflection |
| Go to the gym regularly | Starting point; what gets in the way; days a week | 1–5 reflection |
| Feel calmer | None | 1–5 reflection |
| Make time for family | Who with | 1–5 reflection |
| Stay in touch with friends | None | 1–5 reflection |
| Move my career forward | Aim; days a week | Steps only |
| Explore business ideas | Problem to solve; where you are; days a week | Steps only |
| Change my drinking habits | Change wanted; support you have | 1–5 reflection |
| Your own words | Success; first small action; routine, target or finish; part of life; total and unit; days a week | Depends on the type |

Drinking support is left out of release builds until a clinically qualified
person has reviewed it. AI never plans it.

## 4. Accounts

| Path | Steps |
|---|---|
| No account | A random ID is created on the phone. Data stays on the phone |
| Create account | Email → 6-digit code → password (8+ characters, a letter and a number) → data is uploaded |
| Sign in | Email and password |
| Forgot password | Email → 6-digit code → new password |
| Sign out | Syncs, then removes data from the phone |
| Delete account | Server function deletes the account and all its rows |

Rules worth knowing:

- Signing in moves everything made as a guest into the account. If that passes
  the 3 free active resolutions, the extra ones are paused.
- Signing in with a different account clears the phone first.
- A verified email with no password yet survives an app restart.
- If the server ends the session, data stays and changes wait for sign-in.
- "Create account" with an email that already exists signs in and **replaces the
  password** without saying the account existed.
- Without Supabase keys the app runs in demo mode and sends no email.

### Email code settings in Supabase

- Your verify template belongs in **Confirm signup** and **Magic Link**.
- `supabase/templates/reset.html` belongs in **Reset Password**.
- Set the code length to 6.
- Set the code expiry to 600 seconds. Your template says 10 minutes, and
  `config.toml` only affects a local Supabase.
- Real delivery has not been tested from this side.

## 5. Screens and features

| Screen | What it does |
|---|---|
| **Today** | Today's steps and estimated minutes, a "Start here" step, yesterday's missed steps (do today, move, skip, did it), completed list, reminder offer, resolution summary |
| Today: weekly review card | Saturday to Monday, once something has run 5 days |
| Today: welcome back card | After 4 quiet days: continue today or make it easier |
| **Action card** | Done, add amount, timer or checklist. Menu: smaller step, move, skip, make easier, open, pause |
| **My Resolutions** | Active, saved for later, paused, finished. Add button |
| **Resolution detail** | Outcome, next 7 days, steps (add, edit, delete), milestones, progress, adjust, pause, finish, delete, 2-week history that can be corrected |
| **My Week** | Next 7 days, minutes per day against your budget, move, skip, lighten |
| **Progress** | Per resolution: "Following my plan", "Getting closer", "Plan check". Weekly counts. No overall score |
| **Weekly review** | What you managed → Easy, About right or Difficult → keep or adjust |
| **Add a resolution** | Own words, ideas, saved for later |
| **Profile** | Sign in or out, About me, Pro, restore purchases, daily overview, streaks, theme, privacy, delete |
| **Paywall** | Store prices, free trial if the store has one, restore |

### How a lighter plan is suggested

If you say "Difficult", or miss 2 or more sessions and did not say "Easy", the
review proposes fewer days, or half the minutes (at least 5). It works without
AI, and nothing changes until you accept.

### Reminders

Local notifications: one daily overview and one per action time, scheduled 14
days ahead. Drinking items never show their name on the lock screen.

### Free and Pro

| | Free | Pro |
|---|---|---|
| Active resolutions | 3 | Unlimited |
| AI requests | 2 in total | 60 a month |
| Progress history | 4 weeks | 12 weeks |
| Recover a missed day | 1 a month | Any time |
| Your photos on vision cards | 1 card | All cards |
| Share the vision board | No | Yes |

Planned prices: $29.99 a year (7 days free), $12.99 for 90 days, $4.99 a month.
The app shows the store's own prices once the RevenueCat keys are added.

The server also limits AI to 20 a day per person and 20,000 a month in total.
AI needs an account.

## 6. How it is built

| Part | Choice |
|---|---|
| App | Flutter, Riverpod, go_router |
| On the phone | Hive. The app works offline |
| Sync | Changes queue in an outbox and upload when possible |
| Server | Supabase: sign-in, Postgres with row-level security, edge functions |
| Email | Supabase Auth through Brevo SMTP |
| AI | Gemini, called only from the server |
| Purchases | RevenueCat |

Tables: `profiles`, `goals`, `actions`, `daily_logs`, `measurements`,
`app_limits`, `ai_usage`. A user can read their own profile but cannot make
themselves Pro. The server enforces the free limit and AI limits.

Edge functions: `ai-plan`, `ai-adjust`, `delete-account`, `rc-webhook-sync`.

**Not backed up:** the onboarding answers and settings stay on the phone. The
weekly review's Easy or Difficult answers are not saved at all.

## 7. Analytics

### What the user sees today

Sessions done against planned, small steps, each resolution's own result,
milestones, weekly history and optional streaks.

### What you see as the owner

**Nothing yet.** There is no event tracking and no crash reporting.

You can run these in the Supabase SQL Editor. They cover only people with an
account, and I have not run them.

```sql
-- New accounts per week
select date_trunc('week', created_at) as week, count(*)
from profiles group by 1 order by 1;

-- Accounts that started or saved at least one resolution
select count(*) as accounts,
       count(*) filter (where exists
         (select 1 from goals g where g.user_id = p.id)) as with_resolution
from profiles p;

-- Most chosen resolutions
select coalesce(nullif(resolution, ''), 'own words') as resolution,
       status, count(*)
from goals where resolution <> 'drinking'
group by 1, 2 order by 3 desc;

-- Weekly active people
select date_trunc('week', log_date) as week, count(distinct user_id)
from daily_logs
where status in ('done', 'small') or logged_value > 0
group by 1 order by 1;

-- Pro share
select count(*) filter (where is_pro) as pro, count(*) as accounts
from profiles;
```

### Events worth adding

| Question you want answered | Event |
|---|---|
| Where do people leave onboarding? | `onboarding_step` (number, answered or skipped) |
| Do they start a plan? | `plan_started` (catalog ID or "own") |
| Account, guest or sign in? | `start_choice` (free or pro, path) |
| Is the email code working? | `otp_requested`, `otp_failed` (error code), `account_created` |
| Do they come back? | `app_opened`, `action_logged` (done, small, skipped) |
| Does the review help? | `review_finished` (kept, accepted, edited) |
| Will they pay? | `paywall_viewed`, `purchase_finished` |

Never send titles, typed text, email addresses or anything about drinking.
Adding tracking means updating the privacy policy and the Play Data safety form.

## 8. Gaps to fix

### Before release

1. No Android release key (`android/key.properties` is missing), so a release
   build is signed with the debug key and Play will reject it.
2. `PRIVACY_URL` and `TERMS_URL` are empty. Play requires a privacy policy.
3. The RevenueCat keys are empty, so Pro cannot be bought.
4. Email code delivery is not yet confirmed.
5. Deployment of the edge functions is not confirmed. Without them AI and
   account deletion fail, and Play requires account deletion.

### Product

6. Question 5 (support) has no effect.
7. "About me" in Profile reopens onboarding and ends on the Free or Pro screen.
8. Pressing Skip while editing "About me" erases that saved answer.
9. Onboarding answers are lost on a new phone or after sign out.
10. Review answers are not saved, so there is no history of what felt hard.
11. "Create account" can silently change an existing password.
12. No analytics or crash reporting.
