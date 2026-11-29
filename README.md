# Leftover

**A personal money tracker for iPhone that logs spending by itself.**
Tap Apple Pay, send a bank transfer, or say "Log spending in Leftover", and it lands in one place, gets categorised, and counts against a weekly budget. Everything stays on the phone.

<p>
  <img src="docs/screenshots/home-dark.png" width="260" alt="Home screen in dark mode: $513.60 left this week, top categories, and $90 owed to you">
  &nbsp;
  <img src="docs/screenshots/home-light.png" width="260" alt="The same Home screen in light mode">
</p>

*Home with demo data: what's left this week, the top 3 categories, and who owes you. Rent is tracked but kept out of the weekly budget.*

---

## Why I built it

Most budgeting apps either want your bank login or expect you to type in every coffee. I don't do either, so my tracking never lasted.

I wanted three things:
- **No typing.** Spending is captured from Apple Pay taps and bank transfer screenshots.
- **One number.** "What's left this week" answers the only question I ask daily.
- **Privacy.** No accounts, no server. Data never leaves the phone, except merchant names sent for AI categorisation.

I use it every day. It's also a small end-to-end data pipeline: raw, messy inputs (Shortcuts strings, OCR text) are parsed, validated, deduplicated, categorised with rules first and an LLM second, and turned into one trustworthy figure.

---

## Features

| | |
|---|---|
| **Automatic logging** | Apple Pay taps (via a Shortcuts automation), bank transfer screenshots (Revolut, CommBank), Siri, and manual add in under 5 seconds |
| **Smart categorisation** | Rules first; merchants without a rule get a Claude suggestion that you confirm in one tap. AI never sets a category on its own |
| **Your own categories** | Add categories like Gym or Pets with an icon and colour, and choose whether each counts toward the budget. Deleting one moves its transactions to Other |
| **Weekly budget** | Monday to Sunday in your time zone ($850 default). Rent & Bills are tracked but don't count toward it |
| **Who owes me** | Mark any payment as "paid for a group", split it evenly or by amount, and only your share counts. Each person's total shows what it's for, with undo |
| **"Split it?" reminder** | Optional notification after a big tap at food, entertainment or a new place, with a Split button. Off by default |
| **Recurring payments** | Rent, wifi and subscriptions log themselves when due, catching up missed ones, never twice |
| **Lefty** | An original avatar named after Leftover: a glowing aurora orb with a bold line-drawn face (its "L" nose is the L in Leftover). It goes happy → unsure → sad → angry, changing colour as the weekly budget runs out, with rotating captions |
| **Wallpapers** | Four built-in wallpapers or your own photo, behind Liquid Glass cards. Photos are blurred on device, and the app dims each wallpaper just enough to keep all text at WCAG AA |
| **Catch up on this week** | Started mid-week? Pick screenshots of your bank's transaction list and Leftover finds what you spent since Monday, skips money in and anything already logged, and lets you tick what to add |
| **First-launch setup** | New users get a short welcome: a weekly budget suggested from their take-home pay and bills (Saver, Balanced or Relaxed, each with its monthly saving), the Shortcuts automations, reminders and wallpaper. Existing users skip it, and it can be replayed from Settings |
| **Widgets** | Home Screen (small, medium) and Lock Screen widgets, with tinted and clear styles supported. Tap to add a transaction |

---

## How money gets in

```mermaid
flowchart LR
    A[Apple Pay tap] -->|Wallet automation| L[Log Transaction intent]
    S[Siri / Action Button] --> L
    B[Bank app closed] -->|Get Latest Screenshots| T[Scan Screenshots intent]
    M[Manual add] --> DB[(On-device store)]
    R[Recurring payments] -->|when due| DB
    L --> P[Parse amount + 60s duplicate guard] --> DB
    T --> O[Vision OCR on device] --> X[Transfer parser] --> D[±1 day duplicate check] --> DB
    DB --> REV[To review] --> C[Rules → Claude suggestion → your confirmation]
    DB --> H[Home + widgets]
```

1. **Apple Pay** – iOS Shortcuts has a Wallet *Transaction* trigger. It calls the app's **Log Transaction** action with the merchant and amount, in the background, without opening the app.
   - The amount can arrive as `12.5` or as text like `A$1,234.50`. Both are parsed into **integer cents**.
   - Shortcuts sometimes fires twice, so a repeat with the same merchant and amount within 60 seconds is ignored.
2. **Transfer screenshots** – A second automation runs when you leave your bank app and hands your latest screenshots to **Scan Screenshots**. Details in [How screenshot parsing works](#how-screenshot-parsing-works).
3. **Siri and the Action Button** – Say "Log spending in Leftover". Siri asks how much and who you paid.
4. **Manual** – For cash and anything else. The amount field opens focused, and the date defaults to now.
5. **Recurring** – Each time the app opens, every due date that has passed is added. Monthly payments on the 29th–31st fall on the last day of shorter months.

Automatic entries arrive in a **To review** list, because a misread amount should never reach the budget unchecked.

---

## How categorisation works

1. **Rules first.** Merchant names are normalised, so `SQ *COLES 0832 CARLTON` and `Coles 0911 Carlton` both become `coles carlton`. They're then matched against:
   - rules you've confirmed before, and
   - a small built-in list of common Australian merchants. Matching uses whole words, and longer phrases are checked first, so *Uber Eats* is food and *Uber* is transport.
2. **Claude for the rest.** When the app opens, merchants with no rule are sent to the Claude API in one request:
   - **Only names are sent**, never amounts or dates.
   - The reply is constrained with **structured outputs** (a JSON schema whose `category` is an enum of the 9 built-in categories plus any you've made), so it can't invent a category or return malformed JSON.
3. **Human in the loop.** The AI answer is stored as a *suggestion*, separate from the real category. It only becomes the category when you tap it. Confirming an Apple Pay merchant saves a rule, so that merchant never needs the API again.

Manual entries and transfers don't create rules: what you pay a *person* for changes every time.

---

## How screenshot parsing works

For each screenshot:

1. **Process once.** It's skipped if this exact image (by SHA-256 content hash) was seen before, or if it was taken more than 2 days ago (from the screenshot's EXIF capture time).
2. **Read on device.** Apple Vision recognises the text. The image never leaves the phone.
3. **Match the bank.** Stable phrases identify a Revolut or CommBank *transfer confirmation* ("Sent through Osko", "Transfer completed"…). Everything else is ignored and never sent anywhere.
4. **Parse on device.** The parser handles both layouts:
   - payee names that wrap onto two lines,
   - the initials badge above a Revolut name,
   - dates with no year ("23 Nov, 3:26 pm"),
   - "(Syd/Melb time)" on CommBank receipts,
   - recognition glitches (`PayID` → `PayIDR`).
5. **Fallback.** Only if a matched screenshot can't be parsed is its recognised **text** (never the image) sent to Claude for structured extraction. A failed request is retried on the next run.
6. **Deduplicate.** A transfer is skipped if one with the same amount exists within ±1 day, for example you already logged it.
7. **Full names.** Banks often print "R OKAFOR". If a saved person matches the initial and surname, their full name is used. Correcting a name once is remembered.

Tested on real Revolut and CommBank screenshots, and every transfer was read correctly. The test fixtures are the real recognised text with names and IDs replaced; the images aren't in the repo.

---

## Tech stack

- **Swift, SwiftUI, SwiftData**: iOS 26, with Liquid Glass on navigation, controls and cards
- **App Intents**: background actions for Shortcuts, plus App Shortcuts phrases for Siri
- **WidgetKit**: Home Screen and Lock Screen widgets reading shared App Group data
- **Vision**: on-device text recognition
- **UserNotifications**: the optional "Split it?" reminder with an action button
- **Claude API** (`claude-opus-5-5`): structured outputs for categorisation and the screenshot fallback
- **Swift Testing**: 169 unit tests
- **Metal**: a small shader for the fluted-glass look on the mint wallpaper
- **Core Image**: blurring a wallpaper photo once, on device
- **No dependencies.** No third-party packages and no backend.

### Engineering choices

- **Money is stored as integer cents** and parsed with `Decimal`, never `Double`.
- **Logic lives outside views.** Parsing, the duplicate guard, budget maths, splits, recurring dates, categorisation and screenshot parsing are plain types under `Logic/`, each unit tested.
- **Dates are tested at the edges:**
  - weeks run Monday 00:00 to Sunday in your time zone, including Sunday 23:59:59 and the daylight-saving week,
  - monthly payments on the 31st, and leap years,
  - Revolut dates that cross a year boundary.
- **One Theme file** holds every colour, spacing value, radius and font. Text colours were checked against WCAG AA in light and dark mode, and the app responds to Reduce Transparency, Increase Contrast and Dynamic Type.
- **Readable on any wallpaper.** A photo is sampled as a 24 × 24 grid of colours, and `WallpaperWash` picks the lightest white (or black) wash that gives every text colour at least 4.5:1 on every sample. A calm photo is barely dimmed; a busy one gets more.

```
Leftover/
  Models/        SwiftData models (Transaction, SplitShare, RecurringPayment, …)
  Logic/         Pure, testable rules: parsing, budget, splits, recurring, screenshots
  Services/      Claude API, Vision, notifications, secrets
  Intents/       Log Transaction, Scan Screenshots, Siri phrases
  Persistence/   Shared store, App Group, widget snapshot
  Features/      SwiftUI screens (Home, Transactions, Owed, Settings, …)
  Theme/         All colours, spacing, fonts
Leftover Widget/ Home Screen and Lock Screen widgets
LeftoverTests/   Unit tests and screenshot text fixtures
```

---

## Screenshots

| Home | Transactions & review | Split | Owed | Widgets |
|---|---|---|---|---|
| ![Home](docs/screenshots/home-dark.png) | *coming soon* | *coming soon* | *coming soon* | *coming soon* |

---

## Setup

### 1. Build the app
1. Open `Leftover.xcodeproj` in Xcode 26 or later.
2. Select your team under **Signing & Capabilities** for the **Leftover** and **Leftover WidgetExtension** targets. Both use the App Group `group.com.michaelvallen.Leftover`; change it to your own if needed.
3. Choose the **Leftover** scheme and an iPhone, then press **⌘R**. Run the tests with **⌘U**.

### 2. Add a Claude API key (optional)
Without a key, everything works except AI category suggestions and the screenshot fallback.
1. Copy `Secrets.example.plist` to `Leftover/Config/Secrets.plist`. That path is gitignored.
2. Replace `sk-ant-your-key-here` with your key from [console.anthropic.com](https://console.anthropic.com).

> The key is bundled in the app, which is fine for personal use. A public release would route requests through a small server so the key never ships to devices.

### 3. Set up the Shortcuts automations (on the iPhone)
The same steps are in the app under **Settings → Set up Apple Pay logging**. iOS doesn't let apps create automations, so each person sets these up once.

**Apple Pay logging**
1. Add your card to Apple Wallet and turn on its transaction notifications.
2. In **Shortcuts → Automation → +**, choose **Transaction**, pick your card, select **Run Immediately**, then **Next**.
3. Add **Log Transaction** and set *Merchant* and *Amount* to the matching fields from **Shortcut Input**.

**Transfer screenshots**
1. In **Shortcuts → Automation → +**, choose **App**, pick your bank apps, tick **Is Closed**, select **Run Immediately**, then **Next**.
2. Add **Get Latest Screenshots** (10), then **Scan Screenshots**.

**Siri** needs no setup: say "Log spending in Leftover". To use the **Action Button**, go to Settings → Action Button → Shortcut → Leftover → Log Transaction.

---

## Privacy

- All data is stored on the device in SwiftData. There's no account, no sync and no analytics.
- Screenshots are read on device and never stored or uploaded. Only a content hash is kept, so each one is processed once.
- The Claude API receives merchant names for categorisation; rarely, the recognised text of a transfer screenshot that couldn't be parsed on device; and, only when you use Catch up on this week, the recognised text of the transaction-list screenshots you pick. Images are never sent.
