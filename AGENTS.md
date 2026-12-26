# Droword — context for AI agents

Language-learning iOS app: personal dictionary + SRS reviews + AI enrichment (translate, suggest, story, photo/text extract, TTS). Local-first data; Claude/OpenAI go through a Cloudflare Worker.

Use this file as the default project map. Prefer reading real code over inventing architecture.

---

## Product in one paragraph

User picks native + learning language (CEFR A1–C2). Adds words (manual, Share, camera scan). AI fills translation, examples, transcription, etc. Home shows **one primary CTA**: today’s daily lesson (due reviews + new/weak words in one queue). Practice is optional extra quizzes. Progress: badges (+ celebration overlays), study time, daily challenges. iCloud sync for the dictionary file is on by default. Monetization: free daily caps vs Pro (StoreKit).

Tone: friendly tutor, Duolingo-adjacent energy (`DuoChaosCopy`, soft chaos), not corporate.

---

## Repo layout

| Path | Role |
|------|------|
| `Droword/` | Main SwiftUI app |
| `Droword.xcodeproj/` | Xcode project |
| `droword-worker/` | Cloudflare Worker API (`src/index.ts`, `src/guard.ts`) |
| `DrowordShare/` | Share extension → photo = scan; short text = Add; long text = extract |
| `Droword​Widget/` | Widgets: **Add a new word** (small plus → `droword://add`; medium Add / Scan tiles; lock circular), **Recent words** (last 3 → dictionary), **Today's lesson** (home small/medium + lock rectangular) |
| `DrowordWatch Watch App/` | watchOS app (`com.droword.watchkitapp`, watchOS 11): due cards from the phone, Show answer → ✕ / ✓ |
| `DrowordWatchWidget/` | Watch-face complication «Words to review» (circular, corner, inline, rectangular) |
| `DrowordTests/` | Swift Testing unit tests (SRS, mastery / level goal, daily lesson builder, share links, reminder timing, context finder, learning path, path reminders, alphabet charts; `CoreSafetyTests`: free limits, answer matching, word storage + review inbox, iCloud pull, CSV, auto-level, notification copy, badges; `MoneyAndDataTests`: trial, words file / backup / migration, enrichment; `QuizAndSpeechTests`: quiz session, speech match, highlighting, conjugation drill; `LinksAndDevicesTests`: deep links, Share routing, widget / watch counts; `HomeLogicTests`: story seeds, weekly recap, soft cover queue, review prompt, daily challenges) |
| `DrowordUITests/` | XCUIAutomation UI tests: lesson opens and closes, a full lesson to its results, a path step from «Beyond words» runs to its results, Add word without AI (limit page), word pack Add all, Alphabet (launch arg `-uiTesting` → `UITestSeed`) |
| `docs/` | Privacy / terms / support HTML |
| `marketing/app-store/` | Listing copy, EN/RU posters in `out/`, `compose.py` |
| `scripts/` | Icon / preview helpers |

Bundle IDs: `com.droword`, share `com.droword.share`, widget `com.droword.widget`.  
App Group: `group.com.droword.shared` (words + language prefs shared with extensions/widget).  
iCloud container: `iCloud.com.droword` (sync of `words.json`, on by default).

---

## App architecture (SwiftUI)

### Entry

- `DrowordApp.swift` — wires stores, appearance, trial, notifications, enrichment retry, study-time session, Share deep links (`pendingSharedWord` / `pendingSharedText` → extract; photo → `droword://scan` + `SharedScanInbox`).
- `ContentView` — splash → onboarding **or** `HomeView`.
- Splash: `SplashView` types the lowercase `droword` letter by letter on white (black in dark mode). A violet `mainAccentColor` caret follows the letters and blinks twice, then the app appears. Reduce Motion: the full word, a short fade.

### Environment objects (injected from app root)

- `WordsStore` — dictionary + SRS fields, persistence, widget reload, iCloud push/pull when sync is on (default)
- `SuggestedWordsStore` — AI word suggestions
- `LanguageStore` — native/learning language, CEFR level, learning score / auto-level
- `ThemeStore` — palettes (free = default colorful; Pro unlocks others / glass / Green Owl)
- `BadgeStore` — achievements + `pendingCelebration`
- `StudyTimeTracker` — session timing for challenges/stats

Other notable stores (often `.shared`): `LearningProfileStore`, `StudyActivityStore`, `TagStore`, `StoreKitManager`.

### Folder map (`Droword/`)

| Folder | What belongs here |
|--------|-------------------|
| `Home/` | Tabs shell, dictionary, settings, stats, add-word |
| `Components/` | UI building blocks, practice, quiz, premium, packs, empty states |
| `Components/Quiz/` | Multiple choice, typing, matching, listening, cloze, sentence building |
| `Domain/` | Pure logic: SRS, due checks, limits |
| `Store/` | Observable persistence / IAP / badges |
| `Helpers/` | Keys, design tokens, builders, TTS, haptics, iCloud sync, notifications copy |
| `Claude/` | API client wrappers (translate, suggest, extract, TTS) |
| `Droword/Claude/` | Story generation (`ClaudeStory.swift`) |
| `Onboarding/` | First-run flow + illustrations |
| `Skeleton/` | Loading placeholders |

### Navigation / tabs (`HomeView`)

Tabs: **home** · **practice** · **add** · **list** (dictionary).  
Home hero = **`DailyLessonCard` only** (no separate due-review / next-review cards). The daily lesson is word review only: no path line on the card and no next-step offer in its results. Below the lesson card, «Beyond words» (`BeyondWordsSection`, one card with divided rows) groups Your path (`map`, «Step N of 12: …»), Reading (story) and Word packs; each row hides when it has nothing to show (path shows when online or a path exists, even with an empty dictionary — the worker builds language basics for any learning language; reading follows `showHomeReading` + online + 3 story candidates in the current learning language (`StoryWordPicker.candidates`); packs follow `showWordPacks` + packs left). Home prefetches the next step's content after `ensurePath`. The lesson subtitle counts the plan's words as new vs review only («8 words to review», «4 new words», «3 new · 5 to review», `DailyLessonBuilder.lessonSubtitle`); no learning-style label. Suggestions (`SuggestedWordsView`) are one card with up to 3 compact rows (word, translation, `WordSpeakButton`, accent «+» that adds); tapping a row expands transcription · type, example, explanation, and Skip. No glow shadow. `SuggestedWordsStore.language` records the learning language they were fetched for; `words(for:)` / `hasContent(for:)` hide them under any other language. «Recently added» shows the last 3 words of the current learning language as full `WordCardView` cards, with no link to the Dictionary. `CloseButton` is the plain `CloseButtonIcon` with no extra frame: a 44pt frame turns the iOS 26 toolbar glass into a capsule. Practice = optional extra drills.

---

## Core domain

### `StoredWord` (`WordsStore.swift`)

Identity + copy: `word`, `type`, `translation`, `example` (one sentence on the card — no extra examples / More examples). Card type ladder (`WordCardFace`): word `semibold(24)`, transcription and type `regular(14)` / `secondaryText`, translation `medium(18)` / `mainText`, example 16 with gold highlight, explanation `regular(15)` / `secondaryText`, breakdown under a «Word breakdown» caption like Common phrases / Synonyms; long text wraps (never «…»), `explanation`, `breakdown`, `transcription`, `comment`, `tag`, languages, dates.  
SRS: `easeFactor`, `intervalDays`, `repetitions`, `lapses`, `dueDate`, `introduced`.  
Enrichment extras: `collocations`, `synonyms`, `antonyms`, `mnemonic`, `reaction`, `needsEnrichment`.

Persistence: App Group file storage (migrated from UserDefaults). Call `flushPendingSave()` on background; `reloadFromDisk()` on foreground.  
Edit existing cards via `EditWordView` (from `WordCardView`). Tag delete clears `StoredWord.tag` via `WordsStore.clearTag`.

New cards stay `introduced == false` until a lesson introduces them (daily new-word cap). Offline add without AI is allowed when the free translate quota is spent (`needsEnrichment` / local save path in `AddWordView`).

### SRS (`Domain/SRSScheduler.swift`, `WordDue.swift`)

SM-2–inspired. Grades: hard / good / easy (reviews) and quiz correct/almost/strong.  
Hard → short delay (~10 min) + reinsert. Due only if `introduced` and `dueDate <= now`.  
`WordDue.isUpcoming` used for “next review” copy on a completed lesson card.

### Daily lesson (`DailyLessonBuilder` + `DailyLessonCard`)

**Single Home learning surface.** Queue order: carryover → **due (fill up to `maxWords`)** → new (capped by `DailyLimitsManager.newWordsRemainingToday`) → weak → topical → rest.  
`minWords = 4`, `maxWords = 8`. New words/day cap: `DailyLimitsManager.maxNewWordsPerDay` (12).

Card states:
- Locked (< 4 eligible words) → CTA opens add-word (`onAddWords`)
- Ready → start `DailyLessonSessionView` (quiz mix). Under the CTA, «Short on time? 2-minute round» (`onQuickStart`, `DailyLessonPlan.quick()`: first 4 words) only when the plan is full (8 words, `quickOfferMinWords`). If introduced words are more than a day overdue, an hourglass line says «N words are slipping away» (`WordMastery.slippingCount`).
- Done → score + next-review countdown (or tomorrow word preview); dismissible for the calendar day. Secondary «Bonus: use today's words» opens `UseWordsSessionView` with up to 3 words from today's lesson (`LessonSnapshot.wordIDs`): say each one aloud (`SpeechListener`, on-device Speech + mic, fuzzy match ignoring articles/accents), then write one sentence that the worker checks (`ClaudeCheckSentence` → `POST /check-sentence`, note in the native language). No SRS change; it records a study day.

Word stages (`Domain/WordMastery.swift`): new (not introduced) → learning → known (2+ reps, interval ≥ 6 days) → mastered (interval ≥ 21). A leech is 3+ lapses and not yet known; the lesson opens with «Tricky ones first» (`TrickyWordsIntro`: mnemonic / explanation / breakdown + example) for up to 2 leeches in the plan.

Do **not** reintroduce separate Home due-review / quick-review CTAs next to the lesson.

### Practice / quiz

Directions L1↔L2. Modes include typing, matching, multiple choice, listening, cloze, sentence building (`QuizSessionManager` + `Components/Quiz/`). Results feed SRS + learning score. Skipping listening must not count as a correct SRS grade. Listening does not auto-play — only the wave control starts TTS.

Practice haptics: `Haptics.quizCorrect(streak:)` (a bright ding-ding plus sparkle ticks, stronger as the streak grows), `quizAlmost` for a typo that still counts, `quizWrong` (a dull double thud with a low buzz, alongside the shake), and `quizMatch` for a matched pair.

Feedback colors: Practice correct/wrong use `successStrong` / `errorStrong` = theme `accentGreen` / `accentRed` (same as word toasts «Красава» / errors). Duo soft pastel fills stay Green Owl only.

Typing: after an answer the field keeps what the user typed (red for wrong, gold for a typo that still counts), and a green row with the correct answer + check sits under it — same look as the correct option in multiple choice. A typo ("almost") is graded correct, so its lines say it counted ("Counted. Mind the spelling"), never "Try again". Every correct / wrong / almost mark is `StatusMark` (`Helpers/StatusMark.swift`): a filled circle in the feedback color with the check or cross in a darker shade of the same color (`Color.deepTone`); toasts and feedback badges (`AppToastChrome`) swap `checkmark.circle*` / `xmark.circle*` for it. Text on those tinted surfaces (feedback toasts, answered quiz rows, matched / wrong tiles, result rows in Practice and Story) uses `Color.inkTone` of the same color: darker in light mode, lighter in dark mode. The sticker `correct` / `wrong` badges draw the mark in `tone.side`. Matching: the selected tile gets a 2pt `mainAccentColor` border. Combo / ON FIRE use orange `StreakFireStyle.red` (`#FF7A1A`) so streaks never read as mistakes; lost lives are `StickerHeart(.ash)`.

Empty Practice / not-enough / locked lesson use `PracticeEmptyContent` with a strong **Add a word** CTA (`NotificationCenter.openAddWord`).

The finish splash (`PracticeFinishBurstView`, «Well done») is a victory beat on the accent fill: white sunburst rays turn behind the text, the letters drop in one by one with ticks, then the word slams down (`Haptics.victorySlam`), white shock rings ripple out and gold / pink / green `StickerStar`s burst around it; the word then grows and fades into the results. Tap skips it. Reduce Motion shows the final frame with one success haptic. Results open with `QuizVictoryHero` after the finish splash: rotating pastel rays in the score color, a sticker hero that drops in with a bounce (crown 100%, trophy ≥70, medal ≥40, brain below), a burst of `StickerStar`s on landing, then a count-up of correct answers with rising haptic ticks (`Haptics.victoryLanding` / `victoryCount` / `victoryFinale`), a % pill, confetti at the finale (≥70%), and the rest of the page staggering in. Reduce Motion shows the final state with one success haptic.

Practice results (`QuizCompletionView` via `PracticeView.showingResults`) hide the tab bar (`TabBarVisibility.hide`); closing or starting another round shows it again.

Small wins get their own celebration, all built on `StarBurst` (sticker stars flying out plus a shock ring):
- **Adding a word** has no celebration on purpose: Add word closes right away, so adding stays fast.
- **Achievements and milestones** (`MilestoneCelebrationView`): the sticker hero (1.5×) falls in and squashes on landing over rotating accent rays. Two waves of `StarBurst`, then confetti; the title springs in and the hero floats idly. Haptic: `Haptics.achievementUnlocked` (rising whoosh, slam with rumble, sparkle cascade, double finale).
- **Suggested words**: when they arrive, stars burst around the «Suggestions» title and the rows deal in one by one with a spring and a `sparkleTick` each. Accepting one fires a burst with `Haptics.quizMatch`.
- **The lesson card** on Home, after today's lesson, does a drum roll and dips, then bounces back with an accent glow. Its heart pops with stars; if words came due again and the card is back to ready, the stars burst over the card. Haptic: `Haptics.lessonComplete`. This plays once per day (`dailyLessonCelebratedDay`).
- **Today's circle in `HomeStreakStrip`** can still fill with a bounce, a check, and stars (`Haptics.dayFilled`, `celebrateToday`), but the strip no longer sits on Home, so nothing triggers it now.

Home celebrations run only while Home is in front (`homeIsInFront`: no lesson, Add word, story, calendar, soft cover, or milestone on screen). If a cover appears during the delay, the celebration cancels and plays again later. Reduce Motion shows the final state with one success haptic.

### Dictionary tags and reactions

Long-press on a card opens `WordCardFocusOverlay`: the reaction bar, the card, then the action menu (260pt wide, one line per item). Bar and menu are translucent Liquid Glass panels in every theme (`FocusPanel` → `drowordGlassEffect`, material fallback before iOS 26) with a soft shadow and `cardRadius`. The current reaction gets a pastel accent circle with a 2pt `mainAccentColor` ring. Delete is `accentRed`.

`TagsView` on Dictionary shows tag chips, then circular chips for every `StoredWord.reaction` in use. Tap a reaction to filter; search also matches `reaction` (and `tag`). On Add word the tags wrap into rows (`TagsView(wraps: true)`, shared `FlowLayout`); Dictionary keeps the horizontal scroll row. Sort / edit / add controls are the same height as tags (`DesignChip.circle`) but stay circular. Card-corner reactions use the same `DesignChip` diameter and emoji size. Glass shapes include `.circle`.

### Capture / Scan

- **Scan toolbar**: camera / library (`ScanWordsView`).
- Share: photo → `droword://scan` + App Group JPEG (`SharedScanInbox`) → `ScanWordsView` extract; short → Add; long / `pendingSharedText` → extract (`droword://extract`, `/extract-words` text).
- Dedup: words already in the dictionary are not re-added; UI shows them as **Saved**.
- No in-app clipboard paste → extract (removed).

### Story

`generateStory` / `/story` — short story from a handful of dictionary words (`ClaudeStory.swift`). While it writes, `StoryWritingView` shows an open book lying on a table (28° perspective tilt, curved pages with spine shading, a two-tone page stack, `mainAccentColor` cover with a darker lip, soft ground shadow) whose right page keeps turning over the spine (`rotation3DEffect`, `TimelineView`), with a soft `Haptics.sparkleTick` as each page lands, and five `StickerStar`s twinkling around it. Below, the seed words fade in from a blur one by one (centered `FlowLayout`), then the loading line with a shimmer sweep. Reduce Motion: a still open book. A fresh story reveals in steps with `Haptics.storyReady`: the title springs in with a burst, the body un-blurs, then the word chips deal in with a `sparkleTick` each and the actions slide up. A story restored from `StoryArchive` shows at once; Reduce Motion shows the final state with one success haptic. The worker asks for 2 of the offered words and retries once if fewer land; `usedWords` keeps only offered words, in their offered spelling. Today's story is kept (`StoryArchive`) and shown again until New story. Tapping a highlighted word, including an inflected form, shows its dictionary translation and can play it. Each highlighted word gets a meaning question in turn. After the last answer, correct pairs sit above the missed ones, in the same rows as Practice results. A right answer pulls an introduced card's review to tomorrow when it was further out, a miss brings it back in about 10 minutes. The title is `display(28)`, left-aligned. Show / Hide translation is plain `secondaryText` text with no icon. The «N free stories left today» line sits under **New story**. Word chips under the story wrap (`FlowLayout`); tapping a chip or a highlighted word toggles its translation card and scrolls to it. New story only asks the quiz for words not answered yet. If a new story fails while an old one is on screen, the error shows above New story. Errors use stickers (offline, warning, book when there are too few words). Gated by `DailyLimitsManager.canGenerateStory` (2/day free). If fewer than 3 seed words are available, show copy only (no Try Again); retries stay for offline / generation failures.

### Badges, challenges, week calendar

`DailyChallengeManager`. Home is header → lesson card → «Beyond words» → challenges / suggestions; the week strip is not on Home. The round chart button in the Home header (`ProfileHeaderView(onOpenProgress:)`, `home.progress`) opens «Your progress» (`ProgressScreen`): the week strip, a `PathProgressCard` (level pill, steps done, next step, open mistakes, level-check history; taps into «Your path»), the month calendar, then `DetailedStatsView(embedded: true)`. The week strip (`HomeStreakStrip`) shows the current calendar week (locale first weekday, future days faded), a soft weekly goal chip (`WeekProgress.goalDays` = 4 studied days, «Goal 3/4» → «Goal reached»; a missed day never resets anything), and under a divider «You know N words» with a green «+M this week» pill (`WordMastery.knownCount` minus the week's baseline, `AppStorageKeys.knownBaseline(week:language:)`). On the progress screen it is not tappable; the study calendar (`StreakCalendarView`) sits right under it — studied days only, no day-streak count and no freeze. The three stat tiles (Active days, Words added, Time in app) cover the month on screen up to today and update when you switch months. A day is active if you studied or added a word that day (`WeekProgress.addedDays` / `isActive`, the same rule for the week strip, the calendar, and the habit stat): accent fill with a white number. Today's circle fills with stars once a day on «Your progress» (`weekStripCelebratedDay`). Today is a pastel fill with an accent ring. The week starts on the locale's first weekday, and dates use localized templates. Tapping a day opens a card below the grid with studied / words added / minutes and that day's words as chips. Quiz combo streaks in Practice are separate and still show.  
Home shows `MilestoneCelebrationView` for word-count / daily-goal milestones as a full page in the same soft-wash layout as `StudyExtrasPromptPage` (each page keeps its own accent). Alerts (delete, copy, language switch, import) use that same layout. Adding every word from a scan or word pack opens `WordsAddedPage`. Soft covers on Home (first words, coach marks, study extras, suggested intro, Pro invite, motivational paywall) go through one queue (`HomeSoftCover` + `enqueueSoftCover` / `presentNextSoftCoverIfNeeded` in `HomeView`) so they do not stack. Once the dictionary reaches 5 words, `StudyExtrasPromptPage` offers any Home extras that are still off (reading, daily challenges, word packs). If every one of those is already on, the page stays hidden. `ProInvitePage` appears from day 2, then every 4 days, for people without PRO. At 10 dictionary words, once no cover is on screen, Home calls StoreKit `requestReview` directly (`ReviewPrompt`, `hasRequestedReview`) and never asks again. The system review sheet and the PRO invite never show in the same session.  
`BadgeStore.checkForNewUnlocks` celebrates badge categories; word / daily-goal overlays call `markCelebrated` so they don’t double-fire with badge popups.

### CSV / dictionary settings

Import/export in `DictionarySettingsView` through `DictionaryCSV` (includes SRS fields). Import reads Anki / Quizlet headers (`Front`/`Back`, `Term`/`Definition`), CRLF lines and quoted fields; rows without a language column get `fromLanguage` = learning and `toLanguage` = native; duplicates in the file or dictionary are skipped. Clear dictionary requires confirm. **iCloud Sync** is on by default (`WordsICloudSync.isEnabled` treats a missing key as true); the Dictionary settings toggle can turn it off.

### iCloud (`Helpers/WordsICloudSync.swift`)

- Container `iCloud.com.droword`, file `Documents/words.json`.
- Pull-if-newer on reload; push after local save when enabled + signed into iCloud.
- Still local-first: App Group file is source of truth on device.
- **Signing:** iCloud keys are **active** in `Droword/Droword.entitlements` (`iCloud.com.droword`, CloudDocuments). Requires paid Apple Developer Program + iCloud capability on the App ID. Do not delete `WordsICloudSync` if you temporarily comment entitlements for a Personal Team device run.

---

## AI / backend

### Client

`Claude/APIClient.swift`  
- Base URL: `https://droword-api.droword.workers.dev`  
- Auth header: `X-App-Key` (obfuscated in app; **not** a real secret)  
- Helpers: `makeRequest`, `perform`, `validateResponse` (maps 429, offline)

Wrappers:

| Swift | Worker path | Purpose |
|-------|-------------|---------|
| `ClaudeTranslate` | `POST /translate` | Word card enrichment |
| `ClaudeSuggestedWord` | `POST /suggest` | Suggested vocabulary |
| `ClaudeStory` | `POST /story` | Story from words |
| `ClaudeExtractWords` | `POST /extract-words` | Words from photo and/or pasted text — full dictionary cards (example, explanation, forms, collocations…) |
| `fetchWordForms` (`ClaudeTranslate.swift`) | `POST /forms` | Inflected forms of one headword that appear in its example / collocations |
| `Analytics` | `POST /events` | Anonymous usage events → Analytics Engine (no AI) |
| `ClaudeCheckSentence` | `POST /check-sentence` | Checks a learner's sentence with one word: `usesWord`, `ok`, `corrected`, `note` (native language, warm tutor tone) |
| `ClaudeConjugate` | `POST /conjugate` | Verb tables (`isVerb`, `tenses[{name, original, rows[{person, form}]}]`), cached on `StoredWord.conjugations`; spends one AI card for free users |
| `ClaudeLearn` | `POST /path`, `/step`, `/check-answer`, `/level-check` | Learning path: 12 small steps per level, a 2-minute micro lesson per step, checking a free answer (with `mistakes[{label, fix}]`), a 12-question placement check |
| `WordPackStore` | `POST /pack` | Word pack cards for any language pair (`droword-worker/src/packs.ts`: headwords then full cards on `claude-sonnet-5-5` with a Haiku fallback, dedup, capitalized; edge-cached only with 15+ cards) |
| `AudioManager` | `POST /tts` | Azure Neural TTS with a native voice per language (`AZURE_VOICES` in the worker: coral / alloy → female, verse / sage → male); falls back to OpenAI `gpt-4o-mini-tts` when Azure secrets are missing or Azure fails (`TTSCache` on disk by text+voice+language; replay is instant). `POST /voices` returns the live Azure voice list for the learning language; Voice & Speech shows those native voices, the choice is saved per learning language (`AppStorageKeys.ttsVoice(for:)`), and the preview speaks `VoicePreviewCopy` in the learning language. Offline it falls back to a female / male pair |

Models: fast routes (translate, suggest, story, forms, conjugate, check-sentence, step, check-answer, level-check) use `claude-haiku-5-5` with thinking off and `effort: "low"` (`FAST_MODEL` / `FAST_OPTIONS` in `index.ts`, `askClaude` in `learn.ts`); photo / text extraction, the path plan, and packs use `claude-sonnet-5-5` with `effort: "medium"`. Haiku 5.5 takes no `temperature` and no prefill.

Prompts and CEFR/script rules live in **`droword-worker/src/index.ts`** (path / step prompts in `learn.ts`, packs in `packs.ts`). Rate limits / body size / key check in `guard.ts`. Worker README: `droword-worker/README.md`.

### Free vs Pro limits (client-side)

`DailyLimitsManager` + `TranslationLimits` (local UserDefaults, reset each calendar day).  
Free checks are always `isPremium || DailyLimitsManager.can…`.

| Feature | Free | Pro / active trial |
|---------|------|--------------------|
| AI translations | **10/day** first 7 days after install, then **5/day** | Unlimited |
| TTS | **10/day**. Replaying the same text the same day does not spend another play. `WordsStore.add` calls `TTSPlayer.prefetch` (fetch+cache, no play, no quota) so the first tap is usually instant | Unlimited |
| Suggestion fetches | **4/day** | Unlimited |
| Photo / text scan | **3/day** | Unlimited |
| Story | Daily cap via `canGenerateStory` | Unlimited |
| New words into lesson | **12/day** (all users) | same |
| Themes / seasonal | Default theme only | Themes and seasonal unlocked |

Optional **7-day PRO trial** (button on paywall) sets `isPremium` via `hasUsedTrial` + `trialStartDate` (+ Keychain). That is separate from the soft translation ramp above.

IAP: `com.droword.pro.monthly`, `com.droword.pro.yearly`. Flag: `AppStorageKeys.isPremium`. Paywall layout: the main CTA is pinned to the bottom (`safeAreaInset`). It is **Start 7-Day Free Trial** while the trial is unused; otherwise **Subscribe**, with the selected plan's price under it. When the trial is available, Subscribe sits under the plans as a secondary button. People on the trial see «Keep PRO after the trial» with plans and the pinned Subscribe; only real subscribers get the Plan / Price card and Manage Subscription. Plan cards use `cardRadius`, and the selected one gets a 2pt accent border. The free/PRO table reads the limits live. The paywall shows StoreKit `displayPrice` for the Apple ID storefront, including the yearly per-month amount and the savings badge. Do not hardcode a dollar price. The paywall sells growth first: the free header is «Your level grows faster», the table starts with Path steps (1 / day → Unlimited), Mistake drills (AI cards → Unlimited), Level check (Monthly → Any time), and active PRO opens with a «Grow faster» card. Do not list conversation or other features that do not exist yet. Tapping a PRO feature row opens `ProFeaturePlaque` over a dimmed paywall (slides up; fade with Reduce Motion): a Telegram-style pager over every `ProFeature`, starting on the tapped one. Swipe left/right between features. Each page carries its own pastel color (`tint` in `ProFeaturePlaque` returns a `StickerTone` — purple, red, gold for the growth pages, then blue, pink, gold, purple, green, pink, red, blue — painted as one flat fill of its `face` at low opacity, so it matches the flat stickers). No gradients between colors and no sparkles. The close cross is `mainText` on a soft `appBg` circle. The color and the phone mock (`ProFeatureShot`, playing a short looping scene from `ProFeatureScene`) fade softly into the page background, then title, description, and tapered `PageCapsules` (`tapered: true`: active dot in `mainAccentColor`, the farthest dots shrink). In `PremiumView` the plaque is 70% of the screen height and sits flush on the bottom screen edge (10pt side inset, no bottom inset). The dim and the plaque are `.overlay`s on the scroll so they never re-lay out the page; while the plaque is open the navigation bar background is hidden and a page-color band fills the top safe area, so one even dim covers the whole screen (no separate dark bar, no content showing through). The «Your path no limit» row title is plain `mainText`, like every other row; the toolbar back/close button stays put, and swipe-back is off while the plaque is open (`enableSwipeBack(selectedFeature == nil)`). The pager lays the tapped feature out at its final offset, so the phone does not slide in from the first page. The only control is the close cross at top left; there is no OK button. Scenes are driven by `TimelineView` + `MotionCurve`, run only on the visible page, and hold a still frame under Reduce Motion. Each scene is a real app screen laid out at 393×852 and scaled into the phone: «Your path» with the road (`PathRoadRow`), «Work on it» (`WeakTopicRow`, a fixed topic disappears), the level check climbing A1 → B1, Dictionary, Home + Suggestions, Story, Scan words (a scan line sweeps the photo and marks words, then the result cards, Add all, and «N added»), the theme picker, Home with `SeasonalOverlayView`. The Home header in the mocks is always «Alex» · «1 month with Droword». App icons is not a phone: `ProFeatureIconCluster` floats five alternate icons on the pastel fill. The phone scenes are built from the same views the app uses — `WordCardFace` (the visual card inside `WordCardView`), `DailyLessonCard`, `ThemePreviewCard` + `ThemeChooseChrome` (shared with `ThemePickerView`), `TagBadge`, `SoundWavesView`, `PageCapsules`. A translucent circle marks the simulated tap. When one of those screens changes, the mock follows automatically; keep new mock content in the shared views, not copies.

When a free daily cap runs out, the user sees `LimitReachedPage` (`.dailyLimitCover`, `DailyLimitKind`: voice, AI cards, scans, stories) in the soft-wash layout with **Get PRO** (opens the paywall) and **Tomorrow then**, not the paywall straight away. Voice: the page shows once, after the last free play finishes (`TTSPlayer` `onUsedLastFree`); from then on, play buttons for words not heard today are gray with a small lock (`SoundWavesView(locked:)`, observed through `@AppStorage(DailyLimitsManager.ttsKey)`), and tapping one shows the voice limit page (its **Get PRO** opens the paywall). AI cards: the word is still saved offline, the page shows, and Add word closes when it is dismissed. Stories: with no story on screen, closing the page also closes Story (no error screen behind it). Practice and the daily lesson only assign listening to words that can still play (heard today, or within the remaining free plays), and listening plays count toward the voice cap.

Worker IP limits in `guard.ts` are abuse protection only — not the product paywall. TTS prefetch sends `X-TTS-Prefetch: 1` and counts in its own `/tts-prefetch` bucket (`rateBucket`), so background prefetch never eats the budget for taps. A prefetch 429 pauses the queue for a minute.

Playback errors show `ErrorToast` (`Helpers/ErrorToast.swift`): a red bottom toast in its own pass-through window, so it shows over lessons and covers too. It names the cause (offline, timeout, too many requests) or says «Oops! Something went wrong.»; cancellation stays silent. Call `ErrorToast.shared.show(error:)` from new places that fail visibly. Audio session setup and `AVAudioPlayer` prep go through `AudioSessionGate` (async `activate` on iOS 27, a background task before), never on the main thread.

---

## UI / design conventions

- Type and icons: **`.cursor/rules/type-and-icons.mdc`** — check on every UI edit (title/subtitle size + color, icon color). Soft-cover title is `display(32)` / `mainText`; subtitle `regular(16)` / `secondaryText`. Row and toggle SF Symbols are `mainText`, not a tinted purple/blue.
- Fonts: bundled **Onest** (Latin + Cyrillic; Regular, Medium, SemiBold, Bold, ExtraBold, Black cut from the Google Fonts variable font; registered in `DrowordApp`). `display()` is Onest ExtraBold (screen, soft-cover, and paywall titles). 8-bit uses PixelifySans.
- Droword palette matches the flat stickers: `AccentBlue` (main CTA, tabs, links) is the brand violet `#7A5AF8` (dark `#8B6FFF`), `AccentPurple` `#5536D6`, `AccentGreen` `#22B15F`, `AccentPink` `#F2558F`, `AccentRed` `#F2483D`; `AccentGold` stays `#E2A046` because it is used as example-highlight text. `iconAccent` and the `icon*` rainbow tokens use the same sticker hues. Do not reintroduce the old indigo `#5453E0` or muted blue `#5B9BD5` for Droword.
- No-photo avatar is `AvatarPlaceholder`: pastel `mainAccentColor` circle with the name's first letter (or a filled person glyph), on Home and in Settings. The Home week strip (`HomeStreakStrip`) uses 30pt circles: studied = accent fill + white check, today = pastel fill + accent ring and accent weekday letter.
- Form fields (`FormTextField`, the Add word field) are flat: `fieldFill` on the page background (Green Owl / 8-bit `cardBg`, Liquid Glass white / `#1C1C1E`, otherwise `controlFace`), no border or shadow; field labels are `FormFieldLabel` (`medium(15)` / `mainText`, optional `N/40` counter on the right). Every text input uses that flat `fieldFill`: Add word, Dictionary search, New tag, Personal details, the onboarding name, and Edit word (which has a label over every field). The Travel tag uses `iconBlue` (Droword `#3B82F6`) so it never matches Street purple.
- Icons are black (`mainText`) everywhere — rows, banners, buttons, lesson-card timer. The PRO sparkle stays accent (blue on Home and Settings, accent on «PRO is active»). Only semantic marks keep color: quiz correct / wrong checks and crosses (`successStrong` / `errorStrong`), destructive red (delete), toasts, and stickers / illustrations.
- Spacing / radius: `Helpers/DesignTokens.swift` (`DesignSpacing`, `DesignRadius`, `DesignChip` for tag-row circles / reaction emoji size).
- Themes: `ThemeStore` palettes; prefer `themeStore.mainAccentColor` for CTAs. Palette titles (`Droword`, `Green Owl`, `Liquid Glass`, `Custom`) and subtitles are localized via `String(localized:)` — brand name **Droword** stays Droword in every locale. **Liquid Glass** (`requiresIOS26`) only appears in the picker when `ThemeStore.glassAPIAvailable` (iOS 26+); on older OS it falls back to Droword and `glassEffect` goes through `drowordGlassEffect` / `GlassCardModifier` with a material fallback. Large empty/soft-cover heroes are stickers (`StickerTone`). Stickers follow the theme through `\.stickerStyle` (set at the app root from `ThemeStore.stickerStyle`): `.flat` (Droword + Custom, and the environment default: flat fills only — no side block, outline, or shine; `side`/`line` are darker shades for details; no hand-drawn ink strokes around stickers), `.droword` (legacy soft 3D: side block, thin outline, shine; no theme uses it now), `.duo` (Green Owl: Duo colors, flat face + bottom lip, no outline; white parts get a light gray outline), `.glass` (Liquid Glass: Apple system colors, translucent gradient, white top sheen + rim, blurred soft shadow — not `.shadow`, which draws a box on iOS), `.pixel` (8-bit: ink outline + hard ink shadow, then `StickerPixelFrame` renders the sticker small with `ImageRenderer` and scales it up with `.interpolation(.none)`). Colors come from `StickerPalette`; `StickerTone.face/side/highlight/line` are `StickerPaint` shape styles that resolve against the environment. Every root sticker view wraps its art in `StickerPixelFrame`. No Metal shader: the Metal toolchain is not installed. `StickerProBadge` is not pixelated, so the PRO text stays readable. Only a hero that falls back to an SF Symbol uses `themeStore.iconAccent` (Droword `#7A5AF8`, Green Owl blue, Glass purple, Custom purple). Small settings/menu icons stay `mainText` or the rainbow `iconBlue` / `iconGreen` / … tokens. Soft-cover pages: content vertically centered, CTAs pinned to the bottom. `cleanCard(themeStore:)`, `modernSheet()`.
- Theme-aware radii: `themeStore.cardRadius` (blocks), `controlRadius` (primary buttons), `chipRadius` (tags/chips). Prefer these over hard-coded `DesignRadius.*` on content cards.
- Buttons: `duo3DStyle` / `duo3DSecondaryStyle` (on Green Owl the secondary gets the same 4pt lip as the primary so side-by-side buttons line up) + `Duo3DButtonStyle` (`Helpers/DuoButtonStyle.swift`) for primary/secondary CTAs; tags via `TagBadge` / `TagsView` Duo chips. `PressableButtonStyle` only where Duo chrome does not apply.
- Empty states: `EmptyListView` / `PracticeEmptyContent` — include tip + **Add** CTA when the user can fix emptiness by adding words.
- Localization: `Localizable.xcstrings` + `String(localized:)` / `LocalizedStringKey`. Locales: en, ru, de, es, fr, it, pt-PT, ja, ko, ar, zh-Hans, zh-Hant. When adding UI copy, translate all of them in the same change. Count-based strings need catalog `plural` variants with correct declension (see `.cursor/rules/localization.mdc`). Share extension also has `.lproj` files.
- Settings keys: always add to `AppStorageKeys` — do not scatter raw string keys.
- iPad: `iPadContentWidth` for readable width.

### Green Owl (Duolingo) palette (`.duolingo`)

Only this palette uses the Duo surface language:

| Token | Light | Notes |
|-------|-------|--------|
| `appBg` | `#FFFFFF` | Page background |
| `cardBg` | `#F7F7F7` | Content blocks / cards |
| `controlFace` | white (`appBg`) | Outlined buttons/chips on gray cards |
| `dividerColor` | `#E5E5E5` | Borders / lips |
| Accents | `#58CC02` green, `#FF4B4B` red, `#1CB0F6` blue, … | Buttons, toasts, and quiz correct/wrong |
| Quiz feedback | `successStrong` / `errorStrong` | Always theme `accentGreen` / `accentRed` (toast match) |
| Radii | card/control **16**, chips **12** | Match Duo feed cards |

Sheets stay on `appBg` (white). Duo content cards use gray fill **without** a stroke border. Do not apply `#F7F7F7` card fill to other themes. When previewing Green Owl in `ThemePickerView`, **Choose** is the Duo lip button. Do not route it through `duo3DStyle`, which follows the active theme.

Match neighboring screen patterns (sheet chrome, close/back buttons, toast/coach marks) before inventing new layout systems.

### Language pair

`LanguageCatalog.availableLanguages` is the source for onboarding and settings. Names are endonyms. After the original 12 (English, Español, Русский, Français, Deutsch, Italiano, Português, 한국어, 中文, 日本語, العربية, हिन्दी) the catalog also includes Українська, Türkçe, Ελληνικά, Nederlands, Polski, Svenska, Norsk, Dansk, Suomi, Tiếng Việt, Bahasa Indonesia, ไทย, עברית, Čeština, Română, Magyar. `LanguageLevels` is the same CEFR list for every language. Word packs still cover only some pairs and fall back.

Picker flags are drawn illustrations (`LanguageFlagView`), used by `LanguageCube` and `LanguagePairHero`. They match the flat stickers: bright flat colors from the sticker palette (red `#FF5A4F`, blue `#3D6BFF`, navy `#2A3A9C`, yellow `#FFD43B`, green `#2BC46B`), a faint 1pt `Color.primary.opacity(0.1)` hairline so white stripes stay visible, no ink outline, side block, shine, gradient, or drop shadow. Do not switch them back to emoji, and do not put a `DragGesture(minimumDistance: 0)` on language cards — that gesture blocks scrolling over the icons. Glass on those cards is non-interactive for the same reason.

### App icons

`AppIconStyle.customizationCases` is what App Customization and the icon picker show (`allCases` order). Language/flag and face-style alternate icons are gone (no enum cases, no `Info.plist` entries, no PNGs). **Christmas** (`.christmas`, `AppIconStyle.defaultStyle`) is the primary icon in `AppIcon.appiconset`: black felt quotes on a light-green sweater knit (stockinette V stitches, `sweater_texture`); light, dark, and tinted use the same artwork, and the same PNGs stay as the `AppIconChristmas` alternate so people who picked it before keep it. **Main** (`.classic`) is the free alternate `AppIconClassic`: black quotes on white (`scripts/generate_app_icons.py primary`). On every launch `AppIconChanger.syncStoredStyleWithSystem()` sets the saved choice from the icon iOS actually shows. `plain` in saved prefs maps to Main. Other customization alternates use patterned artwork with a bold `D`, the quote mark, or the Poppins `Droword` wordmark (`word*` cases), plus theme-matched quote icons: `pixel` (8-bit red), `owl` (Green Owl, no bottom lip), `crystal` (liquid-glass sheen). Keep Christmas aligned with `AppIcon.appiconset`. The tab bar uses the custom monoline artwork in `MenuBarIcons` (home, page for dictionary, lightbulb for practice, plus), with thicker selected strokes and `themeStore.mainAccentColor` tint. Keep the system bar height: `.tabBarMinimizeBehavior(.never)` and do not shrink height in `SlidingTabBar.sizeThatFits`. The rest of the app uses SF Symbols.

### Page indicators and theme picker

Onboarding, the Home & Practice tour, replay, and the theme picker use `PageCapsules` (`Components/PageCapsules.swift`). Do not bring back `UIPageControl`. Capsules are liquid glass when the app theme is glass, and also when the theme picker is previewing the glass page. In the theme picker, pass `usesThemeGlass: false` so the active Liquid Glass theme does not glass every page indicator. Glass there only when the previewed page is Liquid Glass. Theme-picker capsule color otherwise follows the previewed palette (Green Owl green, Custom = chosen accent, Droword blue), with inactive dots in `MainGrey`.

Theme preview cards hug their content (equal inset, leftover space is sheet background). The Custom accent control is the color circle in the preview header, opposite the avatar, with no “Accent color” label. Green Owl **Choose** uses a 14pt vertical pad so face + 4pt lip matches the flat buttons’ 32pt. Gap from Choose to the capsules is 16. **Choose** always looks as it does when the app theme is Droword: flat accent fill, Duo lip only on the Green Owl page, glass only on the Liquid Glass page. The active theme must not turn every **Choose** into glass or Duo. Each preview card has a 1.5pt stroke: Droword uses `AccentPurple`; every other palette uses its `mainAccentColor`.

The pager opens on the saved palette (`initialPalette`, otherwise `themeStore.palette` / `ThemeStore.rememberedPalette()`), not the first page. Mount the page `TabView` only after that selection is set (`showPager`). Setting the selection after the pager exists leaves it on Droword. The App Customization theme strip scrolls to the current palette.

### PRO mark

Next to the name on Home, PRO is a plain `MenuSymbol` sparkle in `accentBlue`. Do not replace it with `ProPillBadge` or a themed 3D/glass star.

The paywall plaque is `StickerProBadge`: white `PRO` (Onest ExtraBold) on a purple sticker capsule (`Capsule().sticker(.purple)`, so it follows the theme's sticker style: flat on Droword / Custom, lip on Green Owl, glass on Liquid Glass), no gradient and no shine, with `StickerStar`s around it: gold top-right, pink bottom-left, a tiny blue top-left. 52pt in the offer header, 40pt next to “is yours”. The paywall feature rows and the “PRO is active” sparkle stay plain SF Symbols, not stickers. `ProPillBadge(prominent: true)` stays in code but is no longer on the paywall.

Small `ProPillBadge()` chips in settings and App Customization use the same purple sticker capsule with white PRO and one small gold `StickerStar` on the top-right corner. `ProPlusMark` and every PRO sparkle mark stay static: no `symbolEffect` bounce/pulse and no `TimelineView` twinkle, and no moving sparkles in `ProFeaturePlaque`. The one exception is the paywall `StickerProBadge`: its three stars twinkle softly (scale, a small tilt, and opacity; each star has its own rhythm). Under Reduce Motion they stay still. The App Customization settings row does not show a PRO badge.

### Irregular forms

Highlight conjugated/inflected forms only inside the example sentence. The worker returns `forms` on translate/suggest and on `POST /forms` (only forms that really occur in the sent sentences, never the headword); `HighlightedExample` paints those strings, whole words only when the text has spaces (no «chat» inside «achat»; CJK still matches inside the line). Do not highlight the headword itself or forms outside the example.

---

## Important behaviors to preserve

1. **Local-first** — dictionary must work offline; AI features degrade with clear copy (network monitor). Saving a word must still work when the free AI quota is spent.
2. **Enrichment** — `WordEnrichmentService` retries `needsEnrichment` words when online. Scan marks enrichment only when translation, example, or explanation is missing (old thin extract still fills in). Import should not force enrichment if a translation already exists.
3. **App Group** — word/language changes must remain visible to Share/Widget.
4. **Home vs Practice** — Home = one daily lesson hero; don’t dump quiz UI or a second review CTA onto Home.
5. **Non-Pro theme lock** — on active scene, non-premium forced back to `.colorful`.
6. **Secrets** — never commit real `ANTHROPIC_API_KEY` / `OPENAI_API_KEY` / `APP_KEY`; local worker uses `.dev.vars`.
7. **Don’t rewrite worker prompts** casually — they encode CEFR + Japanese/Chinese/Korean script rules.
8. **node_modules** under `droword-worker/` — ignore; not app source.
9. **Capture** — Share a photo from Photos (or elsewhere) opens Droword and runs scan (`droword://scan`, `SharedScanInbox`). Share long text opens extract (`ScanWordsView`, `/extract-words` text). Short Share still opens Add. In-app photo scan on Scan. Extract returns full dictionary cards (same fields as translate/suggest). Dedup against existing dictionary words. No clipboard-paste extract UI. Scan results, word packs, and suggested words all use `SelectableWordCard` → `WordCardView` (same header, waves, expand, `TTSPlayer.prefetch` on appear). Page chrome matches packs (count + Add all, Skip capsule). Already-saved words stay hidden, like packs.
10. **iCloud** — on by default via `WordsICloudSync` + Dictionary settings toggle; entitlements are on; still local-first App Group file.
11. **Empty states** — prefer a strong Add CTA over text-only emptiness (Dictionary, Practice, filter/search, locked lesson). Home is the `addWord` sticker (word card; dark mode uses `StickerTone.slate` so the card is not paper-white). The empty dictionary is `cards` (three stacked word cards). Practice and the locked lesson are `StickerBulb`, an empty tag filter is `StickerTag`. Stickers live in `Components/Stickers/`, drawn from `StickerShape` + `StickerTone` (`Helpers/`): Droword style is a soft 3D fill and thin outline; Green Owl, Liquid Glass, and 8-bit restyle through `StickerStyle`. Onboarding pages use the same stickers (book + tag, bulb + check, stars around the app icons). Soft-cover modals (coach marks, first words, suggested words, Words added, Study extras, PRO invite, celebrations, alerts) draw their hero through `SoftCoverHero` → `StickerSymbol`, which maps the SF Symbol name to a sticker via `StickerArt(systemName:)` and falls back to the SF Symbol for unknown names. Row icons on Nice work and Suggested words stay SF Symbols; other soft-cover rows use `StickerSymbol` at 28pt. Also stickers: the Home empty state (`text.badge.plus` → `addWord`) and empty dictionary (`square.stack.3d.up` → `cards`; `EmptyListView` / `PracticeEmptyContent` use a sticker whenever `StickerArt(systemName:)` knows the icon, otherwise `HaloIcon`), the Scan words hero (`scan`), the Practice matching lives (`StickerHeart`: `.red` left, `.ash` lost), Achievements badge cards (`BadgeCardView` → `StickerArt(badgeEmoji:)`: sprout, herb, tree, trophy, crown, diamond, target, notepad, bulb, flame, bolt, sparkles; glyphs in `StickerGlyph+Badges.swift`; locked = grayscale + faded; unknown emoji falls back to the emoji), Well done (colored `StickerStar` sparkles on the finish splash, correct / missed / best-streak / Perfect lesson icons). A new modal icon gets a `StickerArt` case + glyphs in `StickerGlyph+Modals.swift`. Do not put SF Symbols back in those spots.
12. **Badges** — unlocks should surface via Home celebration (`MilestoneCelebrationView` / `pendingCelebration`); don’t silently unlock without UX.
13. **Language flags** — illustrated `LanguageFlagView` in the language picker; scrolling must work when the drag starts on a language card.
14. **App icon picker** — `customizationCases` only. No language/flag app icons in the product. Tab bar artwork lives in `MenuBarIcons`.
15. **PRO sparkle** — static. No bounce or pulse. Home keeps the plain blue sparkle. The paywall plaque is the sticker `StickerProBadge`; only its stars twinkle softly (still under Reduce Motion).
16. **Notification voice** — Droword itself speaks in first person: playful, warm, a little self-ironic ("I tidied up, all 48 words are here, I counted. Twice."). No threats, guilt, or fake drama. `NotificationCopy` builds every line from real data: due count, a real word from the dictionary (`{WORD}` / `{MEANING}`), total word count. The daily reminder rotates by day: time-of-day lines (morning / day / evening / night by the reminder hour), a quiz ("How do you say “{MEANING}”? Answer inside"), and a word-of-the-day line. When the learning path has a next step (`LearningPathState.reminder(dayOffset:)`, the real next step; nothing on a day whose step is already done), the non-quiz days talk about it instead («Today, step 4: Passé composé. Two minutes»), or about the top weak topic (2+ open mistakes, `topWeakLabel`); those carry `userInfo["path"]` and open «Your path» (`SplashGate.pendingLearningPath` + `.openLearningPath`). Reminders are rescheduled on background so the step number stays current. It is scheduled as 7 non-repeating requests (`notif.daily.reminder.<offset>`) so each day gets its own text; vocab is capped so the total stays under the iOS 64 pending limit. Notifications that use a word put it in `userInfo["word"]`; tapping one opens the Dictionary with that word in search (`SplashGate.pendingDictionarySearch` + `.openDictionarySearch`); an exact headword match is listed first. Open covers (lesson, Add word) are not closed by the tap. Russian lines are the source of meaning; other locales (en, de, es, fr, it, pt-PT, ja, ko, ar, zh-Hans, zh-Hant) translate them natively with correct plurals (`wordsNoun`). Notifications start **off** (`notifGlobalEnabled` false for new installs) and onboarding has no notifications page. On the last day of the week (`WeeklyRecap.isDue`, once per week via `weeklyRecapSeenWeek`, only if the user studied that week) Home queues `WeeklyRecapPage` (`HomeSoftCover.weeklyRecap`): days studied / added / learned tiles, the toughest word (most lapses), and «Share my week» (`ImageRenderer` card through `ShareLink`). After the first finished daily lesson, or once the dictionary has 3 words, Home queues `ReminderInvitePage` (`HomeSoftCover.reminderInvite`, once, `hasSeenReminderInvite`): «Same time tomorrow?» — **Remind me** turns on the daily reminder at the current time (rounded down to 15 min) and only then fires the iOS permission prompt.
17. **Icon badge** — review-due notifications set `content.badge` to that day’s due count. Opening the app (`scenePhase` `.active`) calls `NotificationManager.clearBadge()`: badge `0` and delivered notifications removed. Pending future reminders stay.
18. **Dictionary reactions** — used card reactions appear as circular filter chips after tags; searching an emoji finds those cards.
19. **Widgets**
    - **Add a new word** (`droword://add`): home-screen `systemSmall` is a flat accent plus tile with «Add a word». `systemMedium` has two `Link` tiles, Add a word and Scan a page (`droword://scan`). Lock screen is `accessoryCircular`.
    - **Recent words** shows the last 3 as mini dictionary cards (small = stack, medium = three tiles; `droword://dictionary`, or `droword://add` when empty).
    - **Today’s lesson** is small/medium plus lock-screen `accessoryRectangular` only (no circular). Medium shows the due count with a **Start lesson** chip next to the word of the day.
    - Widgets count «to review» like the app: only `introduced` words with `dueDate <= now`, in the current learning language (`learningLanguage` in the App Group). Recent words filter by that language too. The snapshot carries `introduced` and `fromLanguage`.
    - Style: Onest, bundled in the widget target via `UIAppFonts`. Flat background `#F5F4FA` / `#15141C` with white / `#23212E` cards. The accent comes from the app theme: `ThemeStore` writes `widget.accentLight` / `widget.accentDark` to the App Group and reloads timelines. Language changes reload timelines too.
    - Every widget string is in `Droword​Widget/Localizable.xcstrings` for all 12 locales.
    - Opening Add word focuses the word field, so the keyboard is up right away.
    - Edit the live target in `Droword​Widget/` (ZWSP folder), not `DrowordWidget/`.
    - **Quick review** (`ReviewCardWidget`, small/medium) is interactive: front shows a due word + **Show answer** (`RevealReviewCardIntent`), back shows the translation + **Forgot** / **I knew it** (`GradeReviewCardIntent`). Grades go to the App Group `ReviewInbox` (`reviewInbox.pending`); the app applies them on foreground (`WordsStore.applyReviewInbox` → `SRSScheduler.scheduleQuiz`). Extensions never write `words.json`.
20. **Notification quiz** — `NotificationPreferences.quizEnabled` (on unless turned off, «Quiz me in notifications» in notification settings). Once a day (18:30, or 13:30 when the reminder is 15:00 or later) a `quiz.ask` notification asks a meaning; long-press → **Show answer** posts the answer with **I knew it** / **Forgot** (`quiz.answer`). Grades use the same `ReviewInbox`. Vocab notifications are capped at 35 when the quiz is on, to stay under 64 pending.
21. **Context sentence** — `StoredWord.context`: the sentence where the word was met. Scan fills it from the photo OCR (`ContextFinder.recognizeText`) or pasted text (`ContextFinder.sentence`). `WordCardFace` shows it under the example as «Where you met it» (gold bar, italic); Edit word has a field for it. CSV export does not include it.
22. **Level goal** — `LevelGoal` (`WordMastery.swift`): A1 250 → A2 500 → B1 1000 → B2 2000 → C1 4000 → C2 8000 known words. `HomeStreakStrip` (on «Your progress») shows a bar to the next level above the learner's CEFR level (`LevelGoal.next(after:above:)`), e.g. «Next level: B1» with known / target under «You know N words».
23. **Siri / Shortcuts / Spotlight** — `DrowordIntents.swift`: `AddWordIntent` (`droword://add?word=`), `StartLessonIntent`, `ScanPageIntent` (all `openAppWhenRun`; app target is iOS 18.6, so no `IntentModes`). `DrowordShortcuts` phrases are English. `SpotlightIndexer` reindexes the dictionary (`com.droword.words`) on background when it changed; tapping a result opens Dictionary search.
24. **Audio lesson** — A square headphones button (secondary Duo style, 60pt wide, VoiceOver «Listen with headphones») to the right of **Start today's lesson** on the ready `DailyLessonCard` opens `AudioLessonView`: the word (cloud TTS), a 3 s pause, the meaning in the native language (on-device `AVSpeechSynthesizer`, no quota), the word again. Keeps running with the screen locked (`UIBackgroundModes` audio + silent keep-alive loop, lock-screen controls). Free users spend the voice cap per word; words over the cap are skipped with a note. Finishing records a study day; no SRS change.
25. **Analytics** — `Analytics.swift`: anonymous events (`app_active` daily, `onboarding_done`, `word_added`, `lesson_done`, `lesson_quick_start`, `audio_lesson_open`, `paywall_shown`, `trial_started`, `purchase`, `word_shared`, `word_list_shared`, `shared_word_added`, `shared_list_added`, `quick_review`, and extras usage: `story_open`, `pack_open` (`pack` id), `alphabet_open`, `use_words_open`, `challenge_open`, `suggestion_added`) queued in UserDefaults and posted in batches to the worker `POST /events` → Cloudflare Analytics Engine (`EVENTS` binding, dataset `droword_events`). Random install ID only; no words, names, or contacts. Settings → Privacy «Share anonymous usage stats» (`AppStorageKeys.analyticsEnabled`, on by default); turning it off drops the queue and the ID. Privacy policy section 5 describes it. Counts go through `Analytics.bucket`, never raw.
26. **Word lists** — in Dictionary select mode, **Share** next to Delete sends a link `https://droword-api.droword.workers.dev/l/<base64url JSON>` (`SharedWordLink.listURL`, up to 20 words of one learning language: word, translation, type, example, transcription). The worker serves a web list with **Add them to my dictionary** (`droword://list/<token>`); the app opens `SharedWordListPage` from Home with **Add all N** (already saved words are marked Saved and skipped; same language rules as `SharedWordPage`).
27. **Conjugation** — expanded verb cards in the dictionary (`VerbDetector.isVerb(type:)`, stored words only) show «Conjugation ›» → `ConjugationSheet`: tense tables from `POST /conjugate` (cached in `StoredWord.conjugations`, first fetch costs one free AI card, `.aiCards` limit page otherwise), then «Practice these forms»: 8 random forms typed in `FormTextField`, typos count, `StatusMark` rows. Finishing records a study day; no SRS change.
28. **Reminder at your time** — `ReminderTiming` logs the minute of each finished lesson (`studyTimeLog`, ~28 days). With 5+ days in the last 14 and the median 90+ min away from the daily reminder, Home queues `ReminderTimePage` (`HomeSoftCover.reminderTime`) after the lesson: «Move to HH:MM» / «Keep HH:MM», at most every 21 days (`reminderTimeOfferedDay`).
29. **Apple Watch** — `WatchBridge` (phone, `WCSession`) sends up to 20 due cards of the learning language via `updateApplicationContext` on foreground / background / after inbox apply. The watch (`WatchStore`) stores them in the App Group, grades with ✕ / ✓ and sends them back with `transferUserInfo`; the phone appends them to `ReviewInbox`, so SRS runs only on the phone. The complication reads `watch.dueCount` from the watch App Group. Watch strings live in each watch target's own `Localizable.xcstrings`.
30. **Accessibility** — fonts are `Font.custom`, so they scale with Dynamic Type; the lesson card stacks its buttons at accessibility sizes. Quiz rows announce «Correct answer» / «Wrong answer», matching tiles «Matched» / «Not a pair», word waves are a «Play pronunciation» button.
31. **Tests** — `DrowordTests` (Swift Testing, `@MainActor` suites, `isolatedDefaults` for UserDefaults) and `DrowordUITests` (XCUIAutomation). UI tests launch with `-uiTesting`: `UITestSeed` (called first in `DrowordApp.init`) skips the splash and onboarding, turns off iCloud sync, notifications, analytics and soft covers, writes 8 due French words and a learning path with cached step content, so nothing needs the network. The lesson start button is `lesson.start`; Beyond words rows are `home.path` / `home.reading` / `home.packs`; the avatar is `home.settings`; native language cubes on Language Pair are `native.<name>`; `CustomAlertView` buttons are `alert.primary` / `alert.secondary`. Unit tests also cover the in-app language switch (`AppLanguageTests`), the card voice language, active days, the path gate, the lesson subtitle and language-bound suggestions (`HomeListsTests`); UI tests cover switching / keeping the app language, Dictionary search, Practice with seeded words, Add word opening with the keyboard, a full lesson to its results (under `-uiTesting` every lesson question is word → translation multiple choice), Add word with the free AI cards spent (`-uiTestingNoAI`: the word is saved and the limit page shows), a seeded Basics pack (`UITestSeed.packWords`) with Add all, and the Alphabet from «Your path» (`-uiTestingRussian` makes the learning language Русский). The seed also sets `isPremium` false, turns word packs on, and skips the trial check. `-uiTesting -marketing <seed.json>` swaps in `MarketingSeed` for App Store screenshots: the JSON (`marketing/app-store/seed/<lang>.json`, built by `marketing_seed.py`) sets the pair (Español A2 for every locale, English for `es`), the name, one month of use, 8 due + 30 known words, a path on step 5 and today's story. `capture_run.py <lang>` writes `/tmp/droword-marketing/run.json`, then the UI test `MarketingScreenshots/testCaptureScreens` (skipped without that file) saves home / progress / path / story / dictionary / lesson; `compose_v3.py` turns them into posters for every locale and device. The Add word button is `addword.submit`. Shared pure logic is compiled into the extensions through target membership exceptions: `Helpers/ShareRouting.swift` (Share: passage vs word, the `droword://add?word=` link that keeps `&` / `+` / `#`) and `Domain/WordDue.swift` (widget due count and language filter). `IncomingLink.parse` routes every URL the app opens. Run with the Droword scheme. Worker tests: `cd droword-worker && npm test` (`test/run.mjs` bundles `test/*.test.ts` with esbuild and runs `node --test`; `test/support.ts` fakes Claude `fetch` and `caches.default`, so no network).
32. **Learning path** — beyond words. `LearningPathStore.shared` (per learning language, `AppStorageKeys.learningPath(for:)`) keeps a 12-step path from `POST /path` (grammar / phrases / listening / speaking, titles in the native language, regenerated when every step is done, or when the level changes before any step is done; a level change in the middle of a path (auto-level, level check, settings) waits for the next path; finished titles are sent back so steps don't repeat). Each step (`PathStepView`) is a micro lesson from `POST /step`, cached per step: short explanation + examples (tap to hear) → dialog for listening steps → 4 exercises (choice / word order / type) drawn like Practice: `QuizOptionButton` rows (shared with `QuizMultipleChoiceExercise`), a «___» blank shown as an accent pill that fills with the answer, `QuizSentenceBuildingExercise` for word order, a hint then «Show answer» on typing, shake, `QuizFeedbackBadge` (full width), «+1», streak flame / combo, `StarBurst` on a right answer, and a compact header with a segmented bar → one open question in the learning language checked by `POST /check-answer`. Mistakes are logged by label and show on «Your path» (`LearningPathView`) under «Work on it» (last 30 days); tapping one runs a fix drill (`fix-` step id, costs one free AI card, clears those mistakes). It opens from «Beyond words» on Home (and from path notifications); one new step per day free, unlimited with PRO. Words from a step can be added to the dictionary (enrichment fills the rest). «Level check» (`LevelCheckView`, `POST /level-check`, 2 questions per CEFR level, `LearningPathStore.estimateLevel`) is free once a month from 15 words and can switch `learningLevel`. While the check loads, `LevelCheckLoadingView` climbs A1 → C2 bars with a hopping star, twinkling `StickerStar`s, a `sparkleTick` per step, and the story shimmer line (still frame under Reduce Motion). For learning languages in another script (or CJK), the worker adds a Latin `reading` to examples, dialog lines, words and the question (`questionReading`), shown in italic `secondaryText` under the text in `PathStepView`; the path never plans alphabet / letter steps (old ones are rebuilt once, `alphabetCleared`); instead «Your path» shows an «Alphabet» row (`path.alphabet`) when `AlphabetChart.hasChart(for:)` (Russian, Ukrainian, Greek, Japanese gojūon, Korean, Arabic, Hebrew, Hindi, Thai) that opens `AlphabetView`: every letter in order with its Latin reading, tap speaks it with on-device `AVSpeechSynthesizer` (no quota); a reference, not a course; at A1–A2 such steps use only choice / order exercises, and `/check-answer` accepts romanized answers. The worker drops broken exercises (order answers too short to split, long type answers), alternates dialog speakers, and retries the model once on a bad reply. Finishing the last step counts the path (`completedPaths`, «Paths done» on «Your progress»), grants a free level check (`freeCheck`) and plays a milestone celebration once (`finishCelebrated`); the finish card offers the level check and «Next path» (`startNextPath`, keeps fix-drill content). The path plan uses `claude-sonnet-5-5` (Haiku fallback); titles must be correct, natural phrases. The path remembers its native language (`LearningPathState.native`); when the native language changes, the path and cached steps are rebuilt in it.
33. **App language** — `AppLanguage` (`Helpers/AppLanguage.swift`) switches the interface without a restart: `Bundle.main` is swapped to `OverridingBundle`, which answers every `localizedString…` selector (including the ones `String(localized:)` uses) from the chosen `.lproj`; the root view in `DrowordApp` rebuilds with `.id(languageCode)` plus `\.locale` / `\.layoutDirection`. The choice lives in `AppStorageKeys.appLanguage` (and `AppleLanguages`); it is dropped at launch if iOS Settings picked another language. `AppLanguage.locale` keeps the device region, so the first weekday does not move. Date formatters on the calendar, week strip, stats chart, and path use `AppLanguage.locale`. Onboarding follows the native language at once (the page survives the rebuild via `OnboardingView.resumePage`). In Settings → Language Pair, picking a native language that has an interface asks «Switch the app to X too?» → **Switch the app** / **Only the language I speak**; after switching, Settings reopens on Language Pair (`reopenSettings` → `openLanguagePair`). Word types stored in English show localized (`WordTypeLabel.display`).
34. **Card voice** — TTS takes the card's own `StoredWord.fromLanguage` (`TTSPlayer.play/beginHold/prefetch(language:)`, `AudioManager.clipLanguage`), so words keep their accent and voice after the learning language changes. Practice and the daily lesson only use words of the current language and keep the default.
20. **Word packs** — pack / scan / suggested cards are `WordCardView` via `SelectableWordCard` (dictionary look + waves + TTS cache). «Top 10 verbs» (`verbs`, 10 cards, `WordPackProgress.expectedSize(for:)`; worker asks for the 10 most frequent verbs in dictionary form, no built-in bank, online only) sits right after Basics. While a pack loads, `PackDealingView` deals five word cards onto a pile (back-out landing, a `sparkleTick` per card, the pack icon on the top card, then the pile clears and repeats) with twinkling `StickerStar`s and rotating shimmer lines; Reduce Motion shows a still pile. Adding a pack word tags it Basics / Food / Travel / Shopping / Daily life / Verbs and `ensureTag`s custom ones into `TagStore` (Travel stays built-in). Skip matches Cancel: `secondaryButtonBg` + `mainText`, no icon. A pack is done only when every one of its words is in the dictionary (`WordPackProgress`, no stored flag): Skip hides a word for this visit only, and the pack comes back with the skipped words. Pack rows show how many words are still left to add.

---

## Typical change map

| Task | Start here |
|------|------------|
| Dictionary / word card UI | `DictionaryView`, `WordCardView`, `EditWordView`, `AddWordView` |
| SRS / due logic | `SRSScheduler`, `WordDue`, `WordsStore` |
| Daily lesson (Home hero) | `DailyLessonBuilder`, `DailyLessonSessionView`, `DailyLessonCard` |
| Quiz / Practice | `PracticeView`, `QuizSessionManager`, `Components/Quiz/*` |
| Empty / Add CTAs | `EmptyListView`, `PracticeEmptyContent`, `QuizNotEnoughView`. Add / Add all plus is `AddPlusIcon` (SF `plus`, 14 bold) — do not let the label font restyle it |
| Scan / capture / dedup | `ScanWordsView`, `ClaudeExtractWords`, Share extension, `SharedScanInbox`, `DrowordApp` deep links |
| iCloud sync | `WordsICloudSync`, `DictionarySettingsView`, `Droword.entitlements` |
| CSV import/export | `DictionaryCSV`, `DictionarySettingsView` |
| Badges / celebrations | `BadgeStore`, `HomeView`, `MilestoneCelebrationView`, `AchievementsView` |
| AI translate/suggest | `Claude/*.swift` + worker handlers |
| Paywall / limits | `PremiumView`, `DailyLimitsManager`, `StoreKitManager` |
| Onboarding | `Onboarding/*` — one intro slide (Bring your words) → languages → level → name (optional; Home header falls back to «Hi there!»). `OnboardingReplayView` keeps the three-slide tour |
| Settings | `SettingsView`, `AppStorageKeys` |
| Voice preview | `VoiceAndSpeechSettingsView` + `TTSVoices` + `VoicePickerView` + `VoicePreviewCopy` — native Azure voices for the learning language, each previews a line in that language |
| Notifications | `NotificationManager`, `NotificationCopy` (voice + placeholders), `DrowordApp` (tap → dictionary search) |
| Themes / Duo chrome | `ThemeStore`, `ThemePickerView`, `PageCapsules`, `DuoButtonStyle`, `TagBadge`, `DesignTokens` |
| Home soft covers | `HomeSoftCover`, `HomeView` queue (`enqueueSoftCover`) |
| App Store review prompt | `ReviewPrompt`, `HomeView.considerReviewPrompt` |
| First words starters | `StarterWordBank`, `FirstWordsView` — after onboarding, an empty dictionary offers the starter cards, a page scan, or Add. Every pair has 5 starters so the first daily lesson (`minWords = 4`) unlocks right away. Coach marks wait until at least one word is saved |
| Haptics copy | `HapticFeel`, `HapticSettingsView`, `Localizable.xcstrings` |
| Share word image | `ShareWordCardView` / `ShareWordPosterView` — header with flag + «Español → Русский» and the `droword` wordmark, a clean card (word, transcription, type, translation, one highlighted example; no tag or reaction), then an accent footer «Add this word to your dictionary» with the Main icon and a QR code. Share sends the image, «word — translation», and a link `https://droword-api.droword.workers.dev/w/<base64url JSON>` (`SharedWordLink`; the QR uses the compact form without example / explanation / forms). The link is a universal link (`applinks:` in `Droword.entitlements`, AASA served by the worker); without the app the worker shows a web card with **Add to my dictionary** (`droword://word/<token>`) and the App Store button (`APP_STORE_URL` var, falls back to App Store search). In the app it opens `SharedWordPage` from Home: same learning + native language adds the card as is (no AI quota unless the example is missing); same learning but another native language saves the word and lets enrichment translate it; another learning language still lets you keep it. Words already saved show «already in your dictionary» |
| Reading story | `StoryView` — title, body, quiz left-aligned |
| Language pair / flags | `LanguageCatalog`, `LanguageFlagView`, `LanguageCube` |
| App icons | `AppIconStyle.customizationCases`, `AppCustomizationView` |
| Seasonal | `SeasonalOverlayView`, season components |
| Worker API | `droword-worker/src/index.ts`, `guard.ts` |

---

## Dev commands

```bash
# iOS: open Droword.xcodeproj in Xcode, run the Droword scheme
# Signing: paid Apple Developer team; iCloud.com.droword on App ID + entitlements

cd droword-worker && npm install && npm run dev    # http://localhost:8787
cd droword-worker && npm test                      # worker handlers and routes (worker.test.ts, routes.test.ts), faked Claude / Azure / OpenAI
cd droword-worker && npm run deploy                # after wrangler secrets
```

---

## Agent working agreements

- Keep diffs focused; no drive-by refactors or unrelated markdown.
- Prefer existing helpers/stores over new parallel state.
- When adding user-facing strings, update `Localizable.xcstrings` for every locale and plural form (see `.cursor/rules/localization.mdc`).
- Commit only when the user asks; never force-push or rewrite git history.
- Before a push the user asked for: update this file and `README.md` if behavior or the map changed, remove code comments from the diff, then push. Do not push with comments left in source. Keep iCloud entitlement keys in `Droword.entitlements` (do not re-comment them for Personal Team unless the user asks).
- After substantive edits, follow `.cursor/rules/self-review.mdc`: re-read the diff, fix issues, and for larger changes spawn a review agent. Bugbot only when the user asks.
- If unsure where a feature lives, search `Droword/` and this map before creating new top-level folders.
