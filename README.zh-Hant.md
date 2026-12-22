<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/logo-dark.svg">
  <img src="docs/images/logo-light.svg" alt="BrushUp：圖示變成英文標誌，再變成中文名稱「刷百遍」" width="500">
</picture>

**iPhone 和 Mac 上的間隔重複背單字應用程式**

[English](README.md) &nbsp;|&nbsp; [简体中文](README.zh-Hans.md) &nbsp;|&nbsp; **繁體中文**

![Swift 5](https://img.shields.io/badge/Swift-5-1E2D6B)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-1E2D6B)
![Mac Catalyst](https://img.shields.io/badge/Mac-Catalyst-1E2D6B)
![無第三方套件](https://img.shields.io/badge/%E7%AC%AC%E4%B8%89%E6%96%B9%E5%A5%97%E4%BB%B6-%E7%84%A1-1E2D6B)
[![PolyForm Noncommercial](https://img.shields.io/badge/授權-PolyForm%20NC-1E2D6B)](LICENSE.md)

[功能](#功能) &nbsp;|&nbsp; [方法](#方法) &nbsp;|&nbsp; [架構](#架構) &nbsp;|&nbsp; [開始使用](#開始使用) &nbsp;|&nbsp; [更新紀錄（英文）](CHANGELOG.md)

<img src="docs/images/hero.webp" alt="BrushUp 的背誦卡片、答案頁和深色模式的首頁" width="100%">

</div>

## 簡介

BrushUp（刷百遍）把一本單字書變成每天的計畫。它決定每天複習哪些詞、按什麼順序複習，再從認、聽、拼三方面來考。進度透過 iCloud 雲碟裡的一個資料夾在 iPhone 和 Mac 之間合併，不用註冊帳號，也沒有伺服器。

內建一本 60 個詞的範例單字書，釋義和例句都是為這個專案寫的。你自己的單字書可以從 Excel、CSV 或 TXT 匯入，應用程式會自動從裡面找出形近詞和意近詞。

## 功能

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

Mac 版多了側邊欄，可以全程用鍵盤操作。介面有簡體中文和英文兩種（截圖為英文介面）。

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

下圖左邊是怎麼挑日子，右邊模擬一個人：平日每天學 16 個新詞，週末每天學 100 個，複習時有 87% 能認出來。

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/load-dark.zh-Hant.svg">
  <img src="docs/images/load-light.zh-Hant.svg" alt="左：複習挪到前後幾天裡最空的一天。右：錯開高峰前後，每天的複習量" width="100%">
</picture>

模擬 200 次，取第 30 到 75 天的平均值：

| 每天複習的詞數 | 平均 | 最忙的一天 | 標準差 | 相鄰兩天相差 |
| :-- | --: | --: | --: | --: |
| 不錯開 | 271 | 394 | 72 | 56 |
| 錯開高峰 | **260** | **360** | **45** | **29** |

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

## 架構

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/architecture-dark.zh-Hant.svg">
  <img src="docs/images/architecture-light.zh-Hant.svg" alt="介面使用 Session 和 Similar，它們再使用 Core 和 Store；Sync 和 Backup 把 Store 接到 iCloud 雲碟" width="100%">
</picture>

`Core` 裡全是排程規則，寫成一般函式，不含介面和儲存的程式碼。應用程式本身、複習預測和上面的模擬用的是同一套規則。

**同步不會衝突。** 每台裝置只寫自己的檔案，再讀取其他裝置的檔案，所以不會有兩台裝置搶著改同一個檔案。進度按詞合併，以後改的為準。沒有記錄時間的，兩邊用同一套固定的比較規則，結果一定相同。學習紀錄每台裝置各記各的，顯示時再相加，不會重複計算。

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
