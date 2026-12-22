<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/logo-dark.svg">
  <img src="docs/images/logo-light.svg" alt="刷百遍：图标变成英文字标 BrushUp，再变成中文名" width="500">
</picture>

**iPhone 和 Mac 上的间隔重复背单词应用**

[English](README.md) &nbsp;|&nbsp; **简体中文** &nbsp;|&nbsp; [繁體中文](README.zh-Hant.md)

![Swift 5](https://img.shields.io/badge/Swift-5-1E2D6B)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-1E2D6B)
![Mac Catalyst](https://img.shields.io/badge/Mac-Catalyst-1E2D6B)
![无第三方依赖](https://img.shields.io/badge/%E7%AC%AC%E4%B8%89%E6%96%B9%E4%BE%9D%E8%B5%96-%E6%97%A0-1E2D6B)
[![PolyForm Noncommercial](https://img.shields.io/badge/授权-PolyForm%20NC-1E2D6B)](LICENSE.md)

[功能](#功能) &nbsp;|&nbsp; [方法](#方法) &nbsp;|&nbsp; [架构](#架构) &nbsp;|&nbsp; [开始使用](#开始使用) &nbsp;|&nbsp; [更新记录（英文）](CHANGELOG.md)

<img src="docs/images/hero.webp" alt="刷百遍的背诵卡片、答案页和深色模式的首页" width="100%">

</div>

## 简介

刷百遍（BrushUp）把一本词书变成每天的计划。它决定每天复习哪些词、按什么顺序复习，再从认、听、拼三方面来考。进度通过 iCloud 云盘里的一个文件夹在 iPhone 和 Mac 之间合并，不用注册账号，也没有服务器。

自带一本 60 个词的示例词书，释义和例句都是为这个项目写的。你自己的词书可以从 Excel、CSV 或 TXT 导入，应用会自动从里面找出形近词和意近词。

## 功能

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

Mac 版多了侧边栏，可以全程用键盘操作。界面有中文和英文两种（截图为英文界面）。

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

下图左边是怎么挑日子，右边模拟一个人：工作日每天学 16 个新词，周末每天学 100 个，复习时有 87% 能认出来。

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/load-dark.zh-Hans.svg">
  <img src="docs/images/load-light.zh-Hans.svg" alt="左：复习挪到前后几天里最空的一天。右：错开高峰前后，每天的复习量" width="100%">
</picture>

模拟 200 次，取第 30 到 75 天的平均值：

| 每天复习的词数 | 平均 | 最忙的一天 | 标准差 | 相邻两天相差 |
| :-- | --: | --: | --: | --: |
| 不错开 | 271 | 394 | 72 | 56 |
| 错开高峰 | **260** | **360** | **45** | **29** |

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

## 架构

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/architecture-dark.zh-Hans.svg">
  <img src="docs/images/architecture-light.zh-Hans.svg" alt="界面使用 Session 和 Similar，它们再使用 Core 和 Store；Sync 和 Backup 把 Store 接到 iCloud 云盘" width="100%">
</picture>

`Core` 里全是排期规则，写成普通函数，不含界面和存储的代码。应用本身、复习预测和上面的模拟用的是同一套规则。

**同步不会冲突。** 每台设备只写自己的文件，再读取其他设备的文件，所以不会有两台设备抢着改同一个文件。进度按词合并，以后改的为准。没有记录时间的，两边用同一套固定的比较规则，结果一定相同。学习记录每台设备各记各的，显示时再相加，不会重复计算。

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
