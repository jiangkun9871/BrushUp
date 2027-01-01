<div align="center">

<a href="https://jiangkun9871.github.io/BrushUp/en/">
  <img src="docs/images/banner.svg" alt="BrushUp (刷百遍): a spaced-repetition vocabulary app for iPhone and Mac" width="100%">
</a>

<a href="https://jiangkun9871.github.io/BrushUp/en/"><img src="docs/images/site.svg" alt="Visit the website" height="84"></a>

<picture><img src="docs/images/lang-en-on.svg" alt="English" height="50"></picture>
&nbsp;
<a href="../../tree/zh-Hans#readme"><img src="docs/images/lang-zh-hans.svg" alt="简体中文" height="50"></a>
&nbsp;
<a href="../../tree/zh-Hant#readme"><img src="docs/images/lang-zh-hant.svg" alt="繁體中文" height="50"></a>

![Swift 5](https://img.shields.io/badge/Swift-5-1E2D6B)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-1E2D6B)
![Mac Catalyst](https://img.shields.io/badge/Mac-Catalyst-1E2D6B)
![No dependencies](https://img.shields.io/badge/dependencies-none-1E2D6B)
[![Licence: PolyForm Noncommercial](https://img.shields.io/badge/licence-PolyForm%20NC-1E2D6B)](LICENSE.md)

[News](#news) &nbsp;|&nbsp; [Quick start](#quick-start) &nbsp;|&nbsp; [Features](#features) &nbsp;|&nbsp; [Method](#method) &nbsp;|&nbsp; [Architecture](#architecture) &nbsp;|&nbsp; [Build from source](#build-from-source) &nbsp;|&nbsp; [Changelog](CHANGELOG.md)

</div>

## News

- **1 Jan 2027 · 1.14** On the iPhone, by ear, spelling and cross off sit next to the progress bar on the study page. The Mac app works as before.
- **1 Jan 2027 · 1.13** On the iPhone the word on the study page is back at its earlier height, higher up. The Mac app works as before.
- **31 Dec 2026 · 1.12** The home page in cards, with reviews in blue and new words in yellow. Check-ins count over all word books, so changing books keeps the day streak.
- **31 Dec 2026 · 1.11** A new home page that fills the window: today's words, hard words and the last 14 days on the left, the check-in calendar and your progress through the book on the right.
- **31 Dec 2026 · 1.10** Examples with Chinese translations and recordings of words, from Youdao Dictionary, in every book. Examples saved before are replaced as their words come up.
- **31 Dec 2026 · 1.9** The key for word look-ups can sync between iPhone and Mac through iCloud Keychain: enter it once, end-to-end encrypted.
- **28 Dec 2026 · 1.8.1** A [privacy policy](https://jiangkun9871.github.io/BrushUp/en/privacy.html), and the app asks before it sends a word to an AI service.
- **28 Dec 2026 · 1.8** Word books to download inside the app: eight lists with Chinese meanings, from Zhongkao to IELTS, TOEFL and GRE.
- **28 Dec 2026 · 1.7.1** The Mac app is now notarised by Apple: it opens without a trip to System Settings, and comes as a disk image.
- **28 Dec 2026 · 1.7** Faster syncing: each session sends only your progress, and one file held up in iCloud no longer holds it up. Hard words are red again.
- **28 Dec 2026 · 1.6** The Mac app can be [downloaded](https://github.com/jiangkun9871/BrushUp/releases/latest), no Xcode needed, or installed with [Homebrew](#quick-start).
- **28 Dec 2026 · 1.6** A calmer study page on iPhone: one ⋯ menu in the top row, and answers that open with just the meanings and the example. Reduce Motion is respected.
- **28 Dec 2026 · 1.6** Missed a few days? Set a daily limit and the reviews that piled up are spread over the next days, the most easily forgotten first.
- **28 Dec 2026 · 1.6** Marked words are looked up inside the app, with your own key for DeepSeek or a similar service.
- **23 Dec 2026 · 1.4, 1.5** A notebook for words to read closely, and better groups of words that look or sound alike.

Every version is in the [changelog](CHANGELOG.md).

## Overview

BrushUp (刷百遍) turns a word book into a daily plan. It decides which words to review, on which day and in which order, and tests each one by sight, by ear and by spelling. Progress moves between iPhone and Mac through a folder in iCloud Drive, so there is no account and no server.

A sample book of 60 words is included, with meanings and examples written for this project. Eight more, for exams from Zhongkao to IELTS, TOEFL and GRE, can be downloaded in the app, with Chinese meanings. Or import your own word books from Excel, CSV or TXT; the app then finds words in them that look alike, sound alike or have similar meanings by itself.

## Quick start

The Mac app needs macOS 14 or later and runs on Apple silicon and Intel.

**Download it**

Click **Download for Mac** on the [website](https://jiangkun9871.github.io/BrushUp/en/), or get `BrushUp-….dmg` from [Releases](https://github.com/jiangkun9871/BrushUp/releases/latest), open it and drag the app to Applications.

**The first time you open it**

The app is signed and notarised by Apple. macOS may ask whether to open an app downloaded from the Internet: click **Open**.

**Or install with Homebrew**

```bash
brew tap jiangkun9871/brushup https://github.com/jiangkun9871/BrushUp
brew install --cask jiangkun9871/brushup/brushup
```

**Update or remove (Homebrew)**

```bash
brew upgrade --cask brushup      # Update to the newest version
brew uninstall --cask brushup    # Remove the app; your progress stays
```

The iPhone version is being prepared and is not in this repository.

## Features

<table>
  <tr>
    <td width="34%"><picture><img src="docs/images/demo.svg" alt="Studying on the phone: a word that is not known, one that is, and spelling it" width="100%"></picture></td>
    <td><b>Don't know it?</b><br>Tap the card. The answer opens with all meanings, an example and related words, and the word comes back a few cards later.<br><br><b>Know it?</b><br>Swipe left. The answer opens so you can check yourself. Tap the card if you were wrong.<br><br><b>Now spell it.</b><br>Words that have passed are spelled from their meaning and sound. <i>Baggage</i> means the same as <i>luggage</i>, so it isn't marked wrong: the page says how the word it wants begins.</td>
  </tr>
</table>

<table>
  <tr>
    <td width="25%"><img src="docs/images/study.webp" alt="Study card showing the word quite"></td>
    <td width="25%"><img src="docs/images/answer.webp" alt="Back of the card with the meaning and an example, look-alikes folded into one line"></td>
    <td width="25%"><img src="docs/images/listening.webp" alt="Listening card with the word hidden"></td>
    <td width="25%"><img src="docs/images/spelling.webp" alt="Spelling page with the word luggage half typed"></td>
  </tr>
  <tr valign="top">
    <td><b>Study</b><br>Swipe left if you know the word, or tap the card if you don't.</td>
    <td><b>Answer</b><br>All meanings, an example, and related words from the same book.</td>
    <td><b>Listening</b><br>Hear the word before you see it, then hear it in a sentence.</td>
    <td><b>Spelling</b><br>Spell words in small groups after they pass.</td>
  </tr>
  <tr>
    <td><img src="docs/images/compare.webp" alt="Look-alike words in groups with different letters in red"></td>
    <td><img src="docs/images/stats.webp" alt="Study history and review forecast"></td>
    <td><img src="docs/images/check-in.webp" alt="Calendar of checked-in days"></td>
    <td><img src="docs/images/dark.webp" alt="Answer page in dark mode"></td>
  </tr>
  <tr valign="top">
    <td><b>Compare</b><br>Words that look, sound or mean much the same, side by side, with quizzes. Words you know well leave by themselves. A notebook keeps the ones to read closely.</td>
    <td><b>Stats</b><br>Study history, recognition rate and a review forecast.</td>
    <td><b>Check-in</b><br>A day counts once its reviews and new words are done. A daily limit spreads the reviews left from missed days.</td>
    <td><b>Dark mode</b><br>Its own set of colours, not an inverted copy.</td>
  </tr>
</table>

The Mac version adds a sidebar and full keyboard control, and has the same progress as the phone. The interface is available in English and Chinese.

<img src="docs/images/mac.webp" alt="BrushUp on a Mac and an iPhone, showing the same numbers for today" width="100%">

## Method

### 1. Levels

Each word sits on one of seven levels, and the level sets the number of days until its next review. Only the first answer of the day changes the level. Missed words come back a few cards later until they are recognised.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/levels-dark.svg">
  <img src="docs/images/levels-light.svg" alt="Seven levels with intervals of 1, 2, 4, 7, 15, 30 and 60 days" width="100%">
</picture>

### 2. Load smoothing

Words learned on the same day would all come due on the same day. When a word passes, its next review moves to the lightest day within a small window around the planned date $d$:

```math
d^{*} = \underset{|x - d| \le w_\ell}{\arg\min} \; \mathrm{load}(x)
```

If several days are equally light, the one closest to $d$ wins. The window $w_\ell$ grows with the interval, so short intervals stay exact:

| Level $\ell$ | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
| :-- | :-: | :-: | :-: | :-: | :-: | :-: | :-: |
| Interval (days) | 1 | 2 | 4 | 7 | 15 | 30 | 60 |
| Window (± days) | 0 | 0 | 1 | 1 | 2 | 4 | 7 |

The figure shows (a) how a day is chosen and (b) one simulated learner who adds 16 new words on weekdays and 100 on weekend days.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/load-dark.svg">
  <img src="docs/images/load-light.svg" alt="Left: a review moves to the lightest day in its window. Right: reviews per day with and without load smoothing" width="100%">
</picture>

Over 200 simulated learners, the average change from one day to the next falls from 54 reviews to 29, and as much is remembered as before (see part 5).

The simulation compiles together with the app's own rules and can be run from the command line:

```sh
swiftc -O BrushUp/Core.swift tools/load-simulation/main.swift -o /tmp/load
/tmp/load
```

### 3. Review order

Reviews start with the words most likely to be forgotten. If a session is cut short, the words left over are the safest ones to postpone. Each word gets a risk score:

```math
r = \frac{\Delta + 1}{I_\ell} + 0.1 \cdot \min(f, 5)
```

Here $\Delta$ is the number of days since the last review, $I_\ell$ is the interval of the current level, and $f$ is the number of times the word has been forgotten. The sorted list is then shuffled in blocks of 40, so the order gives nothing away.

### 4. Hard words

Words that take more effort than usual are collected for extra practice. The difficulty of a word at level $\ell$ after $n$ reviews is

```math
D = \max(0, n - (\ell - 1)) + 2f + 2s
```

where $s$ is the number of slow answers (over five seconds by default). A word joins the list at $D \ge 6$. It leaves after being recognised at first sight on three different days.

### 5. Comparison with SM-2 and FSRS

200 simulated learners study for 120 days, with 16 new words on weekdays and 100 on weekend days, half of them known at first sight. Their memory follows [FSRS-4.5](https://github.com/open-spaced-repetition/awesome-fsrs/wiki/The-Algorithm) with its default parameters: the longer a word waits, the more likely it is forgotten. The busiest day and the change from day to day cover days 30 to 75.

| Schedule | Reviews in 120 days | Busiest day | Change from day to day | Recognised in reviews | Remembered after 120 days |
|---|---:|---:|---:|---:|---:|
| **BrushUp** | 19,751 | 317 | **29** | 91.7% | 96.3% |
| BrushUp without smoothing | 20,008 | 343 | 54 | 92.0% | 95.9% |
| [SM-2](https://super-memory.org/english/ol/sm2.htm) | 14,861 | 364 | 77 | 87.2% | 94.3% |
| FSRS-4.5, 90% target | 15,770 | 279 | 37 | 89.0% | 95.3% |
| FSRS-4.5, 93% target | 19,605 | 320 | 44 | 91.8% | 96.5% |

- **Smoothing costs almost no memory.** The change from one day to the next falls by almost half. Recognition in reviews is 0.3 points lower, and as much is remembered at the end.
- **Fixed intervals hold up.** At the same recognition rate, FSRS-4.5 needs about as many reviews as BrushUp. SM-2 and FSRS-4.5 with its usual 90% target need 20 to 25% fewer, but more words are forgotten along the way.
- **It doesn't hinge on one kind of memory.** The comparison was repeated with weaker and stronger memories, with memories that differ from learner to learner, and with exponential forgetting, none of which match what FSRS assumes. Smoothing still takes 40 to 50% off the change from day to day and costs 0.2 to 0.5 points of recognition, and FSRS still needs about as many reviews at a similar recognition rate.
- **Limits.** This is a simulation, not a study with real learners, and it assumes that every day's reviews get done. SM-2 only hears "recognised" or "not recognised" here, so its ease factor never changes. How even the days are with FSRS depends heavily on the exact target: the change from day to day is anywhere from 25 to 68 for targets between 92 and 94%, so the 44 above doesn't rank the two. Anki has had [a load balancer of its own](<https://forums.ankiweb.net/t/native-implementation-of-load-balance/46007>) since version 24.11; SM-2 and FSRS run without one here.

## Architecture

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/architecture-dark.svg">
  <img src="docs/images/architecture-light.svg" alt="Views use Session and Similar, which use Core and Store. Sync and Backup connect Store to iCloud Drive." width="100%">
</picture>

`Core` holds the scheduling rules as plain functions, with no interface or storage code. The app, the forecast and the simulation above all share them.

**Sync without conflicts.** Each device writes only its own file and reads the files of the others, so two devices never edit the same file. Progress is merged word by word, and the later change wins. Where no time is recorded, both devices apply the same fixed comparison and reach the same result. Study logs are kept per device and added up for display, so nothing is counted twice.

## Build from source

**Requirements:** a Mac with Xcode. This repository holds the Mac version.

Get the code first: **Code → Download ZIP** at the top of this page, or clone the repository. Then open `BrushUp.xcodeproj` in Xcode.

Choose **My Mac (Mac Catalyst)** as the destination and press **Run**.

The app works offline: the system voice reads the words, and the sample book brings its own examples. Online, examples with translations and recordings of words come from Youdao Dictionary the first time a word appears and are then stored on the device. If Youdao can't be reached, a word that hasn't been looked up yet shows no example.

## Project layout

```text
BrushUp/
├── Core.swift                 Data model, levels, smoothing and review order
├── Store.swift                Saving, statistics and forecast
├── Session.swift              Study sessions and audio
├── Dictionary.swift           Sample examples, look-ups
├── Youdao.swift               Examples and translations from Youdao
├── StudyView.swift            Study card and listening mode
├── Spelling.swift             Spelling groups
├── Similar.swift              Words that look alike and similar meanings
├── Alike.swift                How alike two words are in sound and spelling
├── Notebook.swift             The meaning notebook
├── Explain.swift              What a word look-up sends and gets back
├── ExplainView.swift          Looking words up, and its settings
├── MixQuiz.swift              Comparison quizzes
├── StatsView.swift            Charts
├── Backup.swift, Sync.swift   iCloud Drive backup and merging
├── BookImport.swift           Excel, CSV and TXT import
├── Mac.swift                  Sidebar, keyboard and window
└── Theme.swift, Flat.swift    Colours, type and controls
tools/
├── tests/                     Checks for the daily review limit
├── sync-tests/                Checks for merging between devices
└── load-simulation/           Simulation behind the load smoothing figures
```

## Licence

The code is **source-available**, under the [PolyForm Noncommercial License 1.0.0](LICENSE.md): personal use, study, research and other noncommercial purposes are free. For commercial use, please open an issue to ask for a separate licence.

Other parts have their own terms:

- `words.json` and `examples.json` were written for this project and are covered by the same licence. Word books you import stay yours; please check that you may use them.
- The word books to download (`docs/books`) are adapted from [ECDICT](https://github.com/skywind3000/ECDICT), under the [MIT License](licenses/ECDICT.txt). They are not official exam lists.
- Examples, translations and recordings looked up online come from [Youdao Dictionary](https://dict.youdao.com) and belong to their owners; this project's licence does not cover them. Some definitions come from [Wiktionary](https://en.wiktionary.org), under CC BY-SA 4.0.
- The bundled Chinese typeface is a subset of Noto Serif SC, also used on the website, under the [SIL Open Font License 1.1](licenses/OFL-1.1.txt). The English wordmark is drawn from Nunito, under the same licence.
