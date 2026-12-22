<div align="center">

<a name="en"></a><picture>
  <img src="docs/images/banner.svg" alt="BrushUp (刷百遍): a spaced-repetition vocabulary app for iPhone and Mac" width="100%">
</picture>

<picture><img src="docs/images/lang-en-on.svg" alt="English" height="50"></picture>
&nbsp;
<a href="#zh-hans"><img src="docs/images/lang-zh-hans.svg" alt="简体中文" height="50"></a>
&nbsp;
<a href="#zh-hant"><img src="docs/images/lang-zh-hant.svg" alt="繁體中文" height="50"></a>

![Swift 5](https://img.shields.io/badge/Swift-5-1E2D6B)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-1E2D6B)
![Mac Catalyst](https://img.shields.io/badge/Mac-Catalyst-1E2D6B)
![No dependencies](https://img.shields.io/badge/dependencies-none-1E2D6B)
[![Licence: PolyForm Noncommercial](https://img.shields.io/badge/licence-PolyForm%20NC-1E2D6B)](LICENSE.md)

[Features](#features) &nbsp;|&nbsp; [Method](#method) &nbsp;|&nbsp; [Architecture](#architecture) &nbsp;|&nbsp; [Getting started](#getting-started) &nbsp;|&nbsp; [Changelog](CHANGELOG.md)

</div>

## Overview

BrushUp (刷百遍) turns a word book into a daily plan. It decides which words to review, on which day and in which order, and tests each one by sight, by ear and by spelling. Progress moves between iPhone and Mac through a folder in iCloud Drive, so there is no account and no server.

A sample book of 60 words is included, with meanings and examples written for this project. Import your own word books from Excel, CSV or TXT; the app then finds look-alikes and words with similar meanings in them by itself.

## Features

<table>
  <tr>
    <td width="34%"><picture><img src="docs/images/demo.svg" alt="Studying on the phone: a word that is not known, one that is, and spelling it" width="100%"></picture></td>
    <td><b>Don't know it?</b><br>Tap the card. The answer opens with all meanings, an example and related words, and the word comes back a few cards later.<br><br><b>Know it?</b><br>Swipe left. The answer opens so you can check yourself. Tap the card if you were wrong.<br><br><b>Now spell it.</b><br>Words that have passed are spelled from their meaning and sound. <i>Baggage</i> means the same as <i>luggage</i>, so it isn't marked wrong: the page says how the word it wants begins.</td>
  </tr>
</table>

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

<br>

---

<br>

<div align="center">

<a name="zh-hans"></a><picture>
  <img src="docs/images/banner.svg" alt="刷百遍（BrushUp）：iPhone 和 Mac 上的间隔重复背单词应用" width="100%">
</picture>

<a href="#en"><img src="docs/images/lang-en.svg" alt="English" height="50"></a>
&nbsp;
<picture><img src="docs/images/lang-zh-hans-on.svg" alt="简体中文" height="50"></picture>
&nbsp;
<a href="#zh-hant"><img src="docs/images/lang-zh-hant.svg" alt="繁體中文" height="50"></a>

![Swift 5](https://img.shields.io/badge/Swift-5-1E2D6B)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-1E2D6B)
![Mac Catalyst](https://img.shields.io/badge/Mac-Catalyst-1E2D6B)
![No dependencies](https://img.shields.io/badge/dependencies-none-1E2D6B)
[![Licence: PolyForm Noncommercial](https://img.shields.io/badge/licence-PolyForm%20NC-1E2D6B)](LICENSE.md)

[功能](#zh-hans-features) &nbsp;|&nbsp; [方法](#zh-hans-method) &nbsp;|&nbsp; [架构](#zh-hans-architecture) &nbsp;|&nbsp; [开始使用](#zh-hans-start) &nbsp;|&nbsp; [更新记录（英文）](CHANGELOG.md)

</div>

## 简介

刷百遍（BrushUp）把一本词书变成每天的计划。它决定每天复习哪些词、按什么顺序复习，再从认、听、拼三方面来考。进度通过 iCloud 云盘里的一个文件夹在 iPhone 和 Mac 之间合并，不用注册账号，也没有服务器。

自带一本 60 个词的示例词书，释义和例句都是为这个项目写的。你自己的词书可以从 Excel、CSV 或 TXT 导入，应用会自动从里面找出形近词和意近词。

<a name="zh-hans-features"></a>

## 功能

<table>
  <tr>
    <td width="34%"><picture><img src="docs/images/demo.svg" alt="在手机上背单词：一个不认识的词，一个认识的词，再把它拼出来" width="100%"></picture></td>
    <td><b>不认识？</b><br>点一下卡片。答案打开，有全部释义、例句和相关的词，过几张卡片它还会再出现。<br><br><b>认识？</b><br>往左滑。答案会打开让你核对，记错了就点一下卡片。<br><br><b>再拼一遍。</b><br>过关的词，看意思、听发音把它拼出来。<i>baggage</i> 和 <i>luggage</i> 意思一样，拼成它不算错，页面会提示要拼的词以什么开头。</td>
  </tr>
</table>

<table>
  <tr>
    <td width="25%"><img src="docs/images/study.webp" alt="背诵卡片，单词是 curious"></td>
    <td width="25%"><img src="docs/images/answer.webp" alt="卡片背面，有释义和例句"></td>
    <td width="25%"><img src="docs/images/listening.webp" alt="听音卡片，单词被盖住"></td>
    <td width="25%"><img src="docs/images/spelling.webp" alt="拼写页和字母键盘"></td>
  </tr>
  <tr valign="top">
    <td><b>背诵</b><br>认识就左滑，不认识就点一下卡片。</td>
    <td><b>答案</b><br>全部释义、例句，还有同一本书里的相关词。</td>
    <td><b>听音认词</b><br>先听出是哪个词，再听它在句子里怎么用。</td>
    <td><b>拼写</b><br>过关的词攒够一组，再集中拼一遍。</td>
  </tr>
  <tr>
    <td><img src="docs/images/compare.webp" alt="成组的形近词，不同的字母标红"></td>
    <td><img src="docs/images/stats.webp" alt="学习记录和复习预测"></td>
    <td><img src="docs/images/check-in.webp" alt="打卡日历"></td>
    <td><img src="docs/images/dark.webp" alt="深色模式下的答案页"></td>
  </tr>
  <tr valign="top">
    <td><b>辨析本</b><br>形近词、意近词放在一起对照，还能做题。</td>
    <td><b>统计</b><br>学习记录、认识率和未来的复习量。</td>
    <td><b>打卡</b><br>当天的复习和新词都背完才算。</td>
    <td><b>深色模式</b><br>单独配色，不是简单反色。</td>
  </tr>
</table>

Mac 版多了侧边栏，可以全程用键盘操作，进度和手机上的一样。界面有中文和英文两种（截图为英文界面）。

<img src="docs/images/mac.webp" alt="Mac 和 iPhone 上的刷百遍，今天的数字一样" width="100%">

<a name="zh-hans-method"></a>

## 方法

### 1. 等级

每个词处在七个等级中的一级，等级决定隔几天再复习。只有当天第一次作答会改变等级。没认出来的词，过几张卡片会再出现，直到认出来为止。

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/levels-dark.zh-Hans.svg">
  <img src="docs/images/levels-light.zh-Hans.svg" alt="七个等级，间隔依次是 1、2、4、7、15、30、60 天" width="100%">
</picture>

### 2. 错开高峰

同一天学的词，本来会在同一天到期。一个词过关时，下次复习会排到原定日期 $d$ 前后几天里最空的一天：

```math
d^{*} = \underset{|x - d| \le w_\ell}{\arg\min} \; \mathrm{load}(x)
```

如果有几天一样空，就选离 $d$ 最近的那天。间隔越长，可以挪动的范围 $w_\ell$ 越大，短间隔则保持不变：

| 等级 $\ell$ | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
| :-- | :-: | :-: | :-: | :-: | :-: | :-: | :-: |
| 间隔（天） | 1 | 2 | 4 | 7 | 15 | 30 | 60 |
| 可挪动（± 天） | 0 | 0 | 1 | 1 | 2 | 4 | 7 |

下图左边是怎么挑日子，右边模拟一个人：工作日每天学 16 个新词，周末每天学 100 个。

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/load-dark.zh-Hans.svg">
  <img src="docs/images/load-light.zh-Hans.svg" alt="左：复习挪到前后几天里最空的一天。右：错开高峰前后，每天的复习量" width="100%">
</picture>

模拟 200 个人，相邻两天的复习量平均相差从 54 个降到 29 个，记住的词没有变少（见第 5 节）。

模拟程序直接使用应用自己的规则，可以在命令行里重跑：

```sh
swiftc -O BrushUp/Core.swift tools/load-simulation/main.swift -o /tmp/load
/tmp/load
```

### 3. 复习顺序

最容易忘的词先出。中途停下来的话，剩下的都是晚一点背也最稳的词。每个词有一个风险分：

```math
r = \frac{\Delta + 1}{I_\ell} + 0.1 \cdot \min(f, 5)
```

其中 $\Delta$ 是距离上次复习的天数，间隔 $I_\ell$ 由当前等级决定，次数 $f$ 是一共忘过几回。排好以后每 40 个词内部打乱，免得靠前后顺序猜出来。

### 4. 难词本

比一般词更费劲的词会自动收进难词本，另外加练。一个词处在第 $\ell$ 级、复习过 $n$ 次时，难度是

```math
D = \max(0, n - (\ell - 1)) + 2f + 2s
```

其中 $s$ 是反应慢的次数（默认超过 5 秒算慢）。难度 $D \ge 6$ 就收进来；在三个不同的日子都第一眼认出来，就移出去。

### 5. 和 SM-2、FSRS 对比

让 200 个模拟的人各学 120 天：工作日每天 16 个新词，周末每天 100 个，其中一半第一眼就认识。他们的记忆按 [FSRS-4.5](https://github.com/open-spaced-repetition/awesome-fsrs/wiki/The-Algorithm) 的默认参数计算，隔得越久越容易忘。「最忙一天」和「相邻两天相差」取第 30 到 75 天。

| 复习安排 | 120 天总复习次数 | 最忙一天 | 相邻两天相差 | 复习时认识 | 120 天后还记得 |
|---|---:|---:|---:|---:|---:|
| **刷百遍** | 19,751 | 317 | **29** | 91.7% | 96.3% |
| 刷百遍，不错开高峰 | 20,008 | 343 | 54 | 92.0% | 95.9% |
| [SM-2](https://super-memory.org/english/ol/sm2.htm) | 14,861 | 364 | 77 | 87.2% | 94.3% |
| FSRS-4.5，目标 90% | 15,770 | 279 | 37 | 89.0% | 95.3% |
| FSRS-4.5，目标 93% | 19,605 | 320 | 44 | 91.8% | 96.5% |

- **错开高峰几乎不影响记忆。** 相邻两天的差距少了将近一半，复习时的认识率只低 0.3 个百分点，最后记住的一样多。
- **固定间隔不吃亏。** 认识率相同时，FSRS-4.5 要复习的次数和刷百遍差不多。SM-2 和目标 90% 的 FSRS-4.5 能少复习 20%～25%，但中途忘掉的词更多。
- **换一种记忆，结论不变。** 又用记性更差、记性更好、每个人都不一样、按指数曲线遗忘这几种记忆各测了一遍，它们都和 FSRS 假设的不一样。错开高峰仍然让相邻两天的差距减少 40%～50%，认识率低 0.2～0.5 个百分点；认识率相近时，FSRS 要复习的次数仍然和刷百遍差不多。
- **局限。** 这是模拟，没有真人数据，而且假设每天的复习都背完。这里的 SM-2 只分「认识」和「不认识」，它的难度系数一直不变。FSRS 每天平不平稳，和目标定多少关系很大：目标在 92% 到 94% 之间时，相邻两天的差距从 25 到 68 都有，所以表里的 44 不能说明谁更平稳。Anki 从 24.11 版起也自带[类似的负载均衡](<https://forums.ankiweb.net/t/native-implementation-of-load-balance/46007>)，这里的 SM-2 和 FSRS 都没有加。

<a name="zh-hans-architecture"></a>

## 架构

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/architecture-dark.zh-Hans.svg">
  <img src="docs/images/architecture-light.zh-Hans.svg" alt="界面使用 Session 和 Similar，它们再使用 Core 和 Store；Sync 和 Backup 把 Store 接到 iCloud 云盘" width="100%">
</picture>

`Core` 里全是排期规则，写成普通函数，不含界面和存储的代码。应用本身、复习预测和上面的模拟用的是同一套规则。

**同步不会冲突。** 每台设备只写自己的文件，再读取其他设备的文件，所以不会有两台设备抢着改同一个文件。进度按词合并，以后改的为准。没有记录时间的，两边用同一套固定的比较规则，结果一定相同。学习记录每台设备各记各的，显示时再相加，不会重复计算。

<a name="zh-hans-start"></a>

## 开始使用

**需要：** 一台装有 Xcode 的 Mac；iPhone 版需要 iOS 17 或更高版本。

1. 克隆仓库，打开 `BrushUp.xcodeproj`。
2. 在 **Signing & Capabilities** 里选择自己的开发团队，并改一个自己的 Bundle Identifier。
3. 选择 iPhone 或 **My Mac (Mac Catalyst)**，点 **Run**。

不联网也能用：发音用系统语音，示例词书自带例句。导入的词书，每个词第一次出现时会到维基词典（Wiktionary）查一条例句，查到后存在设备上。连不上维基词典时，卡片上就没有例句。

## 项目结构

```text
BrushUp/
├── Core.swift                 数据模型、等级、错开高峰、复习顺序
├── Store.swift                存储、统计和预测
├── Session.swift              背诵流程和发音
├── Dictionary.swift           示例词书的例句、维基词典查词
├── StudyView.swift            背诵卡片和听音认词
├── Spelling.swift             分组拼写和字母键盘
├── Similar.swift              形近词和意近词
├── MixQuiz.swift              辨析练习
├── StatsView.swift            图表
├── Backup.swift, Sync.swift   iCloud 云盘备份与合并
├── BookImport.swift           导入 Excel、CSV 和 TXT
├── Mac.swift                  侧边栏、键盘和窗口
└── Theme.swift, Flat.swift    颜色、字体和控件
tools/
└── load-simulation/           错开高峰的模拟程序
```

## 授权

代码采用 [PolyForm Noncommercial License 1.0.0](LICENSE.md)，属于**源码公开**：个人使用、学习、研究和其他非商业用途免费。需要商用，请提 issue 单独取得授权。

其他部分各有授权：

- `words.json` 和 `examples.json` 是为这个项目写的，授权与代码相同。你导入的词书仍然属于原来的权利人，请确认自己可以使用。
- 联网查到的例句和释义来自[维基词典](https://en.wiktionary.org)，采用 CC BY-SA 4.0。
- 自带的中文字体是思源宋体（Noto Serif SC）的子集，采用 [SIL Open Font License 1.1](licenses/OFL-1.1.txt)。英文字标由 Nunito 字体改成，授权相同。

<br>

---

<br>

<div align="center">

<a name="zh-hant"></a><picture>
  <img src="docs/images/banner.svg" alt="刷百遍（BrushUp）：iPhone 和 Mac 上的間隔重複背單字應用程式" width="100%">
</picture>

<a href="#en"><img src="docs/images/lang-en.svg" alt="English" height="50"></a>
&nbsp;
<a href="#zh-hans"><img src="docs/images/lang-zh-hans.svg" alt="简体中文" height="50"></a>
&nbsp;
<picture><img src="docs/images/lang-zh-hant-on.svg" alt="繁體中文" height="50"></picture>

![Swift 5](https://img.shields.io/badge/Swift-5-1E2D6B)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-1E2D6B)
![Mac Catalyst](https://img.shields.io/badge/Mac-Catalyst-1E2D6B)
![No dependencies](https://img.shields.io/badge/dependencies-none-1E2D6B)
[![Licence: PolyForm Noncommercial](https://img.shields.io/badge/licence-PolyForm%20NC-1E2D6B)](LICENSE.md)

[功能](#zh-hant-features) &nbsp;|&nbsp; [方法](#zh-hant-method) &nbsp;|&nbsp; [架構](#zh-hant-architecture) &nbsp;|&nbsp; [開始使用](#zh-hant-start) &nbsp;|&nbsp; [更新紀錄（英文）](CHANGELOG.md)

</div>

## 簡介

BrushUp（刷百遍）把一本單字書變成每天的計畫。它決定每天複習哪些詞、按什麼順序複習，再從認、聽、拼三方面來考。進度透過 iCloud 雲碟裡的一個資料夾在 iPhone 和 Mac 之間合併，不用註冊帳號，也沒有伺服器。

內建一本 60 個詞的範例單字書，釋義和例句都是為這個專案寫的。你自己的單字書可以從 Excel、CSV 或 TXT 匯入，應用程式會自動從裡面找出形近詞和意近詞。

<a name="zh-hant-features"></a>

## 功能

<table>
  <tr>
    <td width="34%"><picture><img src="docs/images/demo.svg" alt="在手機上背單字：一個不認識的詞，一個認識的詞，再把它拼出來" width="100%"></picture></td>
    <td><b>不認識？</b><br>點一下卡片。答案打開，有全部釋義、例句和相關的詞，過幾張卡片它還會再出現。<br><br><b>認識？</b><br>往左滑。答案會打開讓你核對，記錯了就點一下卡片。<br><br><b>再拼一遍。</b><br>過關的詞，看意思、聽發音把它拼出來。<i>baggage</i> 和 <i>luggage</i> 意思一樣，拼成它不算錯，頁面會提示要拼的詞以什麼開頭。</td>
  </tr>
</table>

<table>
  <tr>
    <td width="25%"><img src="docs/images/study.webp" alt="背誦卡片，單字是 curious"></td>
    <td width="25%"><img src="docs/images/answer.webp" alt="卡片背面，有釋義和例句"></td>
    <td width="25%"><img src="docs/images/listening.webp" alt="聽音卡片，單字被蓋住"></td>
    <td width="25%"><img src="docs/images/spelling.webp" alt="拼寫頁，字母鍵盤"></td>
  </tr>
  <tr valign="top">
    <td><b>背誦</b><br>認識就向左滑，不認識就點一下卡片。</td>
    <td><b>答案</b><br>全部釋義、例句，還有同一本書裡的相關詞。</td>
    <td><b>聽音認詞</b><br>先聽出是哪個詞，再聽它在句子裡怎麼用。</td>
    <td><b>拼寫</b><br>過關的詞湊滿一組，再集中拼一遍。</td>
  </tr>
  <tr>
    <td><img src="docs/images/compare.webp" alt="成組的形近詞，不同的字母標紅"></td>
    <td><img src="docs/images/stats.webp" alt="學習紀錄和複習預測"></td>
    <td><img src="docs/images/check-in.webp" alt="打卡日曆"></td>
    <td><img src="docs/images/dark.webp" alt="深色模式下的答案頁"></td>
  </tr>
  <tr valign="top">
    <td><b>辨析本</b><br>形近詞、意近詞放在一起對照，還能做題。</td>
    <td><b>統計</b><br>學習紀錄、認識率和未來的複習量。</td>
    <td><b>打卡</b><br>當天的複習和新詞都背完才算。</td>
    <td><b>深色模式</b><br>單獨配色，不是簡單反色。</td>
  </tr>
</table>

Mac 版多了側邊欄，可以全程用鍵盤操作，進度和手機上的一樣。介面有簡體中文和英文兩種（截圖為英文介面）。

<img src="docs/images/mac.webp" alt="Mac 和 iPhone 上的刷百遍，今天的數字一樣" width="100%">

<a name="zh-hant-method"></a>

## 方法

### 1. 等級

每個詞處在七個等級中的一級，等級決定隔幾天再複習。只有當天第一次作答會改變等級。沒認出來的詞，過幾張卡片會再出現，直到認出來為止。

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/levels-dark.zh-Hant.svg">
  <img src="docs/images/levels-light.zh-Hant.svg" alt="七個等級，間隔依序是 1、2、4、7、15、30、60 天" width="100%">
</picture>

### 2. 錯開高峰

同一天學的詞，本來會在同一天到期。一個詞過關時，下次複習會排到原定日期 $d$ 前後幾天裡最空的一天：

```math
d^{*} = \underset{|x - d| \le w_\ell}{\arg\min} \; \mathrm{load}(x)
```

如果有幾天一樣空，就選離 $d$ 最近的那天。間隔越長，可以挪動的範圍 $w_\ell$ 越大，短間隔則保持不變：

| 等級 $\ell$ | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
| :-- | :-: | :-: | :-: | :-: | :-: | :-: | :-: |
| 間隔（天） | 1 | 2 | 4 | 7 | 15 | 30 | 60 |
| 可挪動（± 天） | 0 | 0 | 1 | 1 | 2 | 4 | 7 |

下圖左邊是怎麼挑日子，右邊模擬一個人：平日每天學 16 個新詞，週末每天學 100 個。

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/load-dark.zh-Hant.svg">
  <img src="docs/images/load-light.zh-Hant.svg" alt="左：複習挪到前後幾天裡最空的一天。右：錯開高峰前後，每天的複習量" width="100%">
</picture>

模擬 200 個人，相鄰兩天的複習量平均相差從 54 個降到 29 個，記住的詞沒有變少（見第 5 節）。

模擬程式直接使用應用程式自己的規則，可以在命令列裡重跑：

```sh
swiftc -O BrushUp/Core.swift tools/load-simulation/main.swift -o /tmp/load
/tmp/load
```

### 3. 複習順序

最容易忘的詞先出。中途停下來的話，剩下的都是晚一點背也最穩的詞。每個詞有一個風險分數：

```math
r = \frac{\Delta + 1}{I_\ell} + 0.1 \cdot \min(f, 5)
```

其中 $\Delta$ 是距離上次複習的天數，間隔 $I_\ell$ 由目前等級決定，次數 $f$ 是總共忘過幾回。排好以後每 40 個詞內部打亂，免得靠前後順序猜出來。

### 4. 難詞本

比一般詞更費力的詞會自動收進難詞本，另外加練。一個詞處在第 $\ell$ 級、複習過 $n$ 次時，難度是

```math
D = \max(0, n - (\ell - 1)) + 2f + 2s
```

其中 $s$ 是反應慢的次數（預設超過 5 秒算慢）。難度 $D \ge 6$ 就收進來；在三個不同的日子都第一眼認出來，就移出去。

### 5. 和 SM-2、FSRS 比較

讓 200 個模擬的人各學 120 天：平日每天 16 個新詞，週末每天 100 個，其中一半第一眼就認識。他們的記憶按 [FSRS-4.5](https://github.com/open-spaced-repetition/awesome-fsrs/wiki/The-Algorithm) 的預設參數計算，隔得越久越容易忘。「最忙一天」和「相鄰兩天相差」取第 30 到 75 天。

| 複習安排 | 120 天總複習次數 | 最忙一天 | 相鄰兩天相差 | 複習時認識 | 120 天後還記得 |
|---|---:|---:|---:|---:|---:|
| **刷百遍** | 19,751 | 317 | **29** | 91.7% | 96.3% |
| 刷百遍，不錯開高峰 | 20,008 | 343 | 54 | 92.0% | 95.9% |
| [SM-2](https://super-memory.org/english/ol/sm2.htm) | 14,861 | 364 | 77 | 87.2% | 94.3% |
| FSRS-4.5，目標 90% | 15,770 | 279 | 37 | 89.0% | 95.3% |
| FSRS-4.5，目標 93% | 19,605 | 320 | 44 | 91.8% | 96.5% |

- **錯開高峰幾乎不影響記憶。** 相鄰兩天的差距少了將近一半，複習時的認識率只低 0.3 個百分點，最後記住的一樣多。
- **固定間隔不吃虧。** 認識率相同時，FSRS-4.5 要複習的次數和刷百遍差不多。SM-2 和目標 90% 的 FSRS-4.5 能少複習 20%～25%，但中途忘掉的詞更多。
- **換一種記憶，結論不變。** 又用記性更差、記性更好、每個人都不一樣、按指數曲線遺忘這幾種記憶各測了一遍，它們都和 FSRS 假設的不一樣。錯開高峰仍然讓相鄰兩天的差距減少 40%～50%，認識率低 0.2～0.5 個百分點；認識率相近時，FSRS 要複習的次數仍然和刷百遍差不多。
- **侷限。** 這是模擬，沒有真人資料，而且假設每天的複習都背完。這裡的 SM-2 只分「認識」和「不認識」，它的難度係數一直不變。FSRS 每天平不平穩，和目標定多少關係很大：目標在 92% 到 94% 之間時，相鄰兩天的差距從 25 到 68 都有，所以表裡的 44 不能說明誰更平穩。Anki 從 24.11 版起也內建[類似的負載平衡](<https://forums.ankiweb.net/t/native-implementation-of-load-balance/46007>)，這裡的 SM-2 和 FSRS 都沒有加。

<a name="zh-hant-architecture"></a>

## 架構

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/architecture-dark.zh-Hant.svg">
  <img src="docs/images/architecture-light.zh-Hant.svg" alt="介面使用 Session 和 Similar，它們再使用 Core 和 Store；Sync 和 Backup 把 Store 接到 iCloud 雲碟" width="100%">
</picture>

`Core` 裡全是排程規則，寫成一般函式，不含介面和儲存的程式碼。應用程式本身、複習預測和上面的模擬用的是同一套規則。

**同步不會衝突。** 每台裝置只寫自己的檔案，再讀取其他裝置的檔案，所以不會有兩台裝置搶著改同一個檔案。進度按詞合併，以後改的為準。沒有記錄時間的，兩邊用同一套固定的比較規則，結果一定相同。學習紀錄每台裝置各記各的，顯示時再相加，不會重複計算。

<a name="zh-hant-start"></a>

## 開始使用

**需要：** 一台裝有 Xcode 的 Mac；iPhone 版需要 iOS 17 或更新版本。

1. 複製儲存庫（clone），打開 `BrushUp.xcodeproj`。
2. 在 **Signing & Capabilities** 裡選擇自己的開發團隊，並改一個自己的 Bundle Identifier。
3. 選擇 iPhone 或 **My Mac (Mac Catalyst)**，按 **Run**。

不連網也能用：發音用系統語音，範例單字書自帶例句。匯入的單字書，每個詞第一次出現時會到維基詞典（Wiktionary）查一條例句，查到後存在裝置上。連不上維基詞典時，卡片上就沒有例句。

## 專案結構

```text
BrushUp/
├── Core.swift                 資料模型、等級、錯開高峰、複習順序
├── Store.swift                儲存、統計和預測
├── Session.swift              背誦流程和發音
├── Dictionary.swift           範例單字書的例句、維基詞典查詞
├── StudyView.swift            背誦卡片和聽音認詞
├── Spelling.swift             分組拼寫和字母鍵盤
├── Similar.swift              形近詞和意近詞
├── MixQuiz.swift              辨析練習
├── StatsView.swift            圖表
├── Backup.swift, Sync.swift   iCloud 雲碟備份與合併
├── BookImport.swift           匯入 Excel、CSV 和 TXT
├── Mac.swift                  側邊欄、鍵盤和視窗
└── Theme.swift, Flat.swift    顏色、字型和控制項
tools/
└── load-simulation/           錯開高峰的模擬程式
```

## 授權

程式碼採用 [PolyForm Noncommercial License 1.0.0](LICENSE.md)，屬於**原始碼公開**：個人使用、學習、研究和其他非商業用途免費。需要商用，請提 issue 另外取得授權。

其他部分各有授權：

- `words.json` 和 `examples.json` 是為這個專案寫的，授權與程式碼相同。你匯入的單字書仍然屬於原來的權利人，請確認自己可以使用。
- 連網查到的例句和釋義來自[維基詞典](https://en.wiktionary.org)，採用 CC BY-SA 4.0。
- 內建的中文字型是思源宋體（Noto Serif SC）的子集，採用 [SIL Open Font License 1.1](licenses/OFL-1.1.txt)。英文標誌由 Nunito 字型改成，授權相同。
