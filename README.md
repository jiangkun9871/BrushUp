<div align="center">

<a href="https://jiangkun9871.github.io/BrushUp/">
  <img src="docs/images/banner.svg" alt="刷百遍（BrushUp）：iPhone 和 Mac 上的间隔重复背单词应用" width="100%">
</a>

<a href="https://jiangkun9871.github.io/BrushUp/"><img src="docs/images/site.zh-Hans.svg" alt="打开官方网站" height="84"></a>

<a href="../../#readme"><img src="docs/images/lang-en.svg" alt="English" height="50"></a>
&nbsp;
<picture><img src="docs/images/lang-zh-hans-on.svg" alt="简体中文" height="50"></picture>
&nbsp;
<a href="../../tree/zh-Hant#readme"><img src="docs/images/lang-zh-hant.svg" alt="繁體中文" height="50"></a>

![Swift 5](https://img.shields.io/badge/Swift-5-1E2D6B)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-1E2D6B)
![Mac Catalyst](https://img.shields.io/badge/Mac-Catalyst-1E2D6B)
![No dependencies](https://img.shields.io/badge/dependencies-none-1E2D6B)
[![Licence: PolyForm Noncommercial](https://img.shields.io/badge/licence-PolyForm%20NC-1E2D6B)](LICENSE.md)

[最新动态](#zh-hans-news) &nbsp;|&nbsp; [快速开始](#zh-hans-start) &nbsp;|&nbsp; [功能](#zh-hans-features) &nbsp;|&nbsp; [方法](#zh-hans-method) &nbsp;|&nbsp; [架构](#zh-hans-architecture) &nbsp;|&nbsp; [从源码安装](#zh-hans-build) &nbsp;|&nbsp; [更新记录（英文）](CHANGELOG.md)

</div>

<a name="zh-hans-news"></a>

## 最新动态

- **2027-01-01 · 1.14** iPhone 背词页的听音、拼写、划掉移到进度条旁边，答案页能多显示一些。Mac 版功能不变。
- **2027-01-01 · 1.13** iPhone 背词页的单词回到原来的高度，不再偏下。Mac 版功能不变。
- **2026-12-31 · 1.12** 首页改成卡片，复习用蓝色，新词用黄色。打卡按所有词书一起算，换词书不会断掉连续天数。
- **2026-12-31 · 1.11** 首页重新设计，铺满整个窗口：左边是今天的任务、难词本和最近 14 天，右边是打卡日历和这本书的进度。
- **2026-12-31 · 1.10** 所有词书都有了有道词典的例句、译文和单词录音。以前存下的例句，背到那个词时会换成新的。
- **2026-12-31 · 1.9** AI 查词的密钥可以用 iCloud 钥匙串在 iPhone 和 Mac 之间同步，填一次就行，端到端加密。
- **2026-12-28 · 1.8.1** 新增[隐私政策](https://jiangkun9871.github.io/BrushUp/privacy.html)；第一次把单词发给 AI 服务前会先问你。
- **2026-12-28 · 1.8** 应用里可以直接下载词书：中考到雅思、托福、GRE 共八本，带中文释义。
- **2026-12-28 · 1.7.1** Mac 版通过了苹果公证，第一次打开不用再去系统设置里放行；下载包改成 DMG。
- **2026-12-28 · 1.7** 同步更快：每次只传学习进度，iCloud 卡住其中一个文件时，进度照样能到。难词改回红色。
- **2026-12-28 · 1.6** Mac 版可以[直接下载](https://github.com/jiangkun9871/BrushUp/releases/latest)，也可以[用 Homebrew 安装](#zh-hans-start)，不用 Xcode。
- **2026-12-28 · 1.6** iPhone 的背诵页更清爽：顶栏只留一个 ⋯ 菜单，答案先只显示释义和例句。系统打开“减弱动态效果”时，动画改为淡入淡出。
- **2026-12-28 · 1.6** 漏背了几天？设一个每天最多复习的数量，积压的复习会分摊到后面几天，最容易忘的先背。
- **2026-12-28 · 1.6** 标记的词直接在应用里查，用自己的 DeepSeek 或同类服务的密钥。
- **2026-12-23 · 1.4、1.5** 新增词义本，收想细看的词；形近、音近的词分组更准。

全部版本见[更新记录（英文）](CHANGELOG.md)。

## 简介

刷百遍（BrushUp）把一本词书变成每天的计划。它决定每天复习哪些词、按什么顺序复习，再从认、听、拼三方面来考。进度通过 iCloud 云盘里的一个文件夹在 iPhone 和 Mac 之间合并，不用注册账号，也没有服务器。

自带一本 60 个词的示例词书，释义和例句都是为这个项目写的。应用里还能下载中考到雅思、托福、GRE 的八本词书，带中文释义。你自己的词书可以从 Excel、CSV 或 TXT 导入，应用会自动从里面找出形近、音近和意近的词。

<a name="zh-hans-start"></a>

## 快速开始

Mac 版需要 macOS 14 或更高版本，Apple 芯片和 Intel 都能用。

**直接下载**

在[官方网站](https://jiangkun9871.github.io/BrushUp/)点 **下载 Mac 版**，或者到 [Releases](https://github.com/jiangkun9871/BrushUp/releases/latest) 下载 `BrushUp-….dmg`，打开后把应用拖进“应用程序”。

**第一次打开**

应用已经过苹果签名和公证。系统可能会问是否打开从互联网下载的应用，点 **打开** 就行。

**也可以用 Homebrew 安装**

```bash
brew tap jiangkun9871/brushup https://github.com/jiangkun9871/BrushUp
brew install --cask jiangkun9871/brushup/brushup
```

**更新和卸载（Homebrew）**

```bash
brew upgrade --cask brushup      # 更新到最新版本
brew uninstall --cask brushup    # 卸载应用，学习进度会保留
```

iPhone 版正在准备，代码不在这个仓库里。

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
    <td width="25%"><img src="docs/images/study.webp" alt="背诵卡片，单词是 quite"></td>
    <td width="25%"><img src="docs/images/answer.webp" alt="卡片背面，有释义和例句，形近词收成一行"></td>
    <td width="25%"><img src="docs/images/listening.webp" alt="听音卡片，单词被盖住"></td>
    <td width="25%"><img src="docs/images/spelling.webp" alt="拼写页，luggage 打了一半"></td>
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
    <td><b>辨析本</b><br>形近、音近、意近的词放在一起对照，还能做题；背熟的词会自己离开，想细看的词收进词义本。</td>
    <td><b>统计</b><br>学习记录、认识率和未来的复习量。</td>
    <td><b>打卡</b><br>当天的复习和新词都背完才算。漏背几天积压的复习，可以按每天上限分摊。</td>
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

<a name="zh-hans-build"></a>

## 从源码安装

**需要：** 一台装有 Xcode 的 Mac。这个仓库只有 Mac 版。

先拿到代码：点这个页面顶部的 **Code → Download ZIP**，或者克隆仓库，再用 Xcode 打开 `BrushUp.xcodeproj`。

**装到 Mac：** 运行目标选 **My Mac (Mac Catalyst)**，点 **Run**。

不联网也能用：发音用系统语音，示例词书自带例句。联网时，每个词第一次出现会从有道词典取例句、译文和录音，取到后存在设备上。连不上有道词典时，还没查过的词就没有例句。

## 项目结构

```text
BrushUp/
├── Core.swift                 数据模型、等级、错开高峰、复习顺序
├── Store.swift                存储、统计和预测
├── Session.swift              背诵流程和发音
├── Dictionary.swift           示例词书的例句、联网查词
├── Youdao.swift               有道词典的例句和译文
├── StudyView.swift            背诵卡片和听音认词
├── Spelling.swift             分组拼写和字母键盘
├── Similar.swift              形近词和意近词
├── Alike.swift                按读音和拼写比较两个词有多像
├── Notebook.swift             词义本
├── Explain.swift              查词时发出去和收回来的内容
├── ExplainView.swift          查词和它的设置
├── MixQuiz.swift              辨析练习
├── StatsView.swift            图表
├── Backup.swift, Sync.swift   iCloud 云盘备份与合并
├── BookImport.swift           导入 Excel、CSV 和 TXT
├── Mac.swift                  侧边栏、键盘和窗口
└── Theme.swift, Flat.swift    颜色、字体和控件
tools/
├── tests/                     每日复习上限的测试
├── sync-tests/                设备之间合并进度的测试
└── load-simulation/           错开高峰的模拟程序
```

## 授权

代码采用 [PolyForm Noncommercial License 1.0.0](LICENSE.md)，属于**源码公开**：个人使用、学习、研究和其他非商业用途免费。需要商用，请提 issue 单独取得授权。

其他部分各有授权：

- `words.json` 和 `examples.json` 是为这个项目写的，授权与代码相同。你导入的词书仍然属于原来的权利人，请确认自己可以使用。
- 可下载的词书（`docs/books`）整理自 [ECDICT](https://github.com/skywind3000/ECDICT)，采用 [MIT 许可](licenses/ECDICT.txt)，不是官方词表。
- 联网查到的例句、译文和录音来自[有道词典](https://dict.youdao.com)，权利归原权利人所有，不在本项目许可证的范围内。部分释义来自[维基词典](https://en.wiktionary.org)，采用 CC BY-SA 4.0。
- 自带的中文字体是思源宋体（Noto Serif SC）的子集，采用 [SIL Open Font License 1.1](licenses/OFL-1.1.txt)。英文字标由 Nunito 字体改成，授权相同。
