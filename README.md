<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/logo-dark.svg">
  <img src="docs/images/logo-light.svg" alt="BrushUp: the app icon turns into the English wordmark, then into the Chinese name 刷百遍" width="500">
</picture>

**A spaced-repetition vocabulary app for iPhone and Mac**

**English** &nbsp;|&nbsp; [简体中文](README.zh-Hans.md) &nbsp;|&nbsp; [繁體中文](README.zh-Hant.md)

![Swift 5](https://img.shields.io/badge/Swift-5-1E2D6B)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-1E2D6B)
![Mac Catalyst](https://img.shields.io/badge/Mac-Catalyst-1E2D6B)
![No dependencies](https://img.shields.io/badge/dependencies-none-1E2D6B)
[![Licence: PolyForm Noncommercial](https://img.shields.io/badge/licence-PolyForm%20NC-1E2D6B)](LICENSE.md)

[Features](#features) &nbsp;|&nbsp; [Method](#method) &nbsp;|&nbsp; [Architecture](#architecture) &nbsp;|&nbsp; [Getting started](#getting-started) &nbsp;|&nbsp; [Changelog](CHANGELOG.md)

<img src="docs/images/hero.webp" alt="BrushUp on three iPhones: a study card, its answer, and the home page in dark mode" width="100%">

</div>

## Overview

BrushUp (刷百遍) turns a word book into a daily plan. It decides which words to review, on which day and in which order, and tests each one by sight, by ear and by spelling. Progress moves between iPhone and Mac through a folder in iCloud Drive, so there is no account and no server.

A sample book of 60 words is included, with meanings and examples written for this project. Import your own word books from Excel, CSV or TXT; the app then finds look-alikes and words with similar meanings in them by itself.

## Features

<table>
  <tr>
    <td width="25%"><img src="docs/images/study.webp" alt="Study card showing the word curious"></td>
    <td width="25%"><img src="docs/images/answer.webp" alt="Back of the card with meanings and an example"></td>
    <td width="25%"><img src="docs/images/listening.webp" alt="Listening card with the word hidden"></td>
    <td width="25%"><img src="docs/images/spelling.webp" alt="Spelling page with an on-screen letter keypad"></td>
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
    <td><b>Compare</b><br>Look-alikes and similar meanings side by side, with quizzes.</td>
    <td><b>Stats</b><br>Study history, recognition rate and a review forecast.</td>
    <td><b>Check-in</b><br>A day counts once its reviews and new words are done.</td>
    <td><b>Dark mode</b><br>Its own set of colours, not an inverted copy.</td>
  </tr>
</table>

The Mac version adds a sidebar and full keyboard control. The interface is available in English and Chinese.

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

The figure shows (a) how a day is chosen and (b) one simulated learner who adds 16 new words on weekdays and 100 on weekend days, and recognises 87% of reviews.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/load-dark.svg">
  <img src="docs/images/load-light.svg" alt="Left: a review moves to the lightest day in its window. Right: reviews per day with and without load smoothing" width="100%">
</picture>

Averages over 200 simulated learners, days 30 to 75:

| Reviews per day | Mean | Busiest day | Standard deviation | Change from day to day |
| :-- | --: | --: | --: | --: |
| Without smoothing | 271 | 394 | 72 | 56 |
| With smoothing | **260** | **360** | **45** | **29** |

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

## Architecture

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/architecture-dark.svg">
  <img src="docs/images/architecture-light.svg" alt="Views use Session and Similar, which use Core and Store. Sync and Backup connect Store to iCloud Drive." width="100%">
</picture>

`Core` holds the scheduling rules as plain functions, with no interface or storage code. The app, the forecast and the simulation above all share them.

**Sync without conflicts.** Each device writes only its own file and reads the files of the others, so two devices never edit the same file. Progress is merged word by word, and the later change wins. Where no time is recorded, both devices apply the same fixed comparison and reach the same result. Study logs are kept per device and added up for display, so nothing is counted twice.

## Getting started

**Requirements:** a Mac with Xcode, and iOS 17 or later for the iPhone version.

1. Clone the repository and open `BrushUp.xcodeproj`.
2. Under **Signing & Capabilities**, choose your own development team and change the bundle identifier.
3. Choose an iPhone or **My Mac (Mac Catalyst)**, then press **Run**.

The app works offline: words are read aloud by the system voice, and the sample book brings its own examples. For imported books, an example is looked up in Wiktionary the first time a word appears and then stored on the device. If Wiktionary can't be reached, the card simply shows no example.

## Project layout

```text
BrushUp/
├── Core.swift                 Data model, levels, smoothing and review order
├── Store.swift                Saving, statistics and forecast
├── Session.swift              Study sessions and audio
├── Dictionary.swift           Sample examples and Wiktionary look-ups
├── StudyView.swift            Study card and listening mode
├── Spelling.swift             Spelling groups and keypad
├── Similar.swift              Look-alikes and similar meanings
├── MixQuiz.swift              Comparison quizzes
├── StatsView.swift            Charts
├── Backup.swift, Sync.swift   iCloud Drive backup and merging
├── BookImport.swift           Excel, CSV and TXT import
├── Mac.swift                  Sidebar, keyboard and window
└── Theme.swift, Flat.swift    Colours, type and controls
tools/
└── load-simulation/           Simulation behind the load smoothing figures
```

## Licence

The code is **source-available**, under the [PolyForm Noncommercial License 1.0.0](LICENSE.md): personal use, study, research and other noncommercial purposes are free. For commercial use, please open an issue to ask for a separate licence.

Other parts have their own terms:

- `words.json` and `examples.json` were written for this project and are covered by the same licence. Word books you import stay yours; please check that you may use them.
- Examples and definitions looked up online come from [Wiktionary](https://en.wiktionary.org), under CC BY-SA 4.0.
- The bundled Chinese typeface is a subset of Noto Serif SC, under the [SIL Open Font License 1.1](licenses/OFL-1.1.txt). The English wordmark is drawn from Nunito, under the same licence.
