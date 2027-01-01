<div align="center">

<a href="https://jiangkun9871.github.io/BrushUp/">
  <img src="docs/images/banner.svg" alt="刷百遍（BrushUp）：iPhone 和 Mac 上的間隔重複背單字應用程式" width="100%">
</a>

<a href="https://jiangkun9871.github.io/BrushUp/"><img src="docs/images/site.zh-Hant.svg" alt="打開官方網站" height="84"></a>

<a href="../../#readme"><img src="docs/images/lang-en.svg" alt="English" height="50"></a>
&nbsp;
<a href="../../tree/zh-Hans#readme"><img src="docs/images/lang-zh-hans.svg" alt="简体中文" height="50"></a>
&nbsp;
<picture><img src="docs/images/lang-zh-hant-on.svg" alt="繁體中文" height="50"></picture>

![Swift 5](https://img.shields.io/badge/Swift-5-1E2D6B)
![iOS 17+](https://img.shields.io/badge/iOS-17%2B-1E2D6B)
![Mac Catalyst](https://img.shields.io/badge/Mac-Catalyst-1E2D6B)
![No dependencies](https://img.shields.io/badge/dependencies-none-1E2D6B)
[![Licence: PolyForm Noncommercial](https://img.shields.io/badge/licence-PolyForm%20NC-1E2D6B)](LICENSE.md)

[最新動態](#zh-hant-news) &nbsp;|&nbsp; [快速開始](#zh-hant-start) &nbsp;|&nbsp; [功能](#zh-hant-features) &nbsp;|&nbsp; [方法](#zh-hant-method) &nbsp;|&nbsp; [架構](#zh-hant-architecture) &nbsp;|&nbsp; [從原始碼安裝](#zh-hant-build) &nbsp;|&nbsp; [更新紀錄（英文）](CHANGELOG.md)

</div>

<a name="zh-hant-news"></a>

## 最新動態

- **2027-01-01 · 1.14** iPhone 背詞頁的聽音、拼寫、劃掉移到進度條旁邊，答案頁能多顯示一些。Mac 版功能不變。
- **2027-01-01 · 1.13** iPhone 背詞頁的單詞回到原來的高度，不再偏下。Mac 版功能不變。
- **2026-12-31 · 1.12** 首頁改成卡片，複習用藍色，新詞用黃色。打卡按所有詞書一起算，換詞書不會斷掉連續天數。
- **2026-12-31 · 1.11** 首頁重新設計，鋪滿整個視窗：左邊是今天的任務、難詞本和最近 14 天，右邊是打卡日曆和這本書的進度。
- **2026-12-31 · 1.10** 所有單字書都有了有道詞典的例句、譯文（簡體中文）和單字錄音。以前存下的例句，背到那個詞時會換成新的。
- **2026-12-31 · 1.9** AI 查詞的金鑰可以用 iCloud 鑰匙圈在 iPhone 和 Mac 之間同步，填一次就行，端對端加密。
- **2026-12-28 · 1.8.1** 新增[隱私權政策（簡體中文）](https://jiangkun9871.github.io/BrushUp/privacy.html)；第一次把單字傳給 AI 服務前會先問你。
- **2026-12-28 · 1.8** 應用程式裡可以直接下載單字書：從中國的中考、高考到雅思、托福、GRE 共八本，附簡體中文釋義。
- **2026-12-28 · 1.7.1** Mac 版通過了 Apple 公證，第一次打開不用再去系統設定裡放行；下載檔改成 DMG。
- **2026-12-28 · 1.7** 同步更快：每次只傳學習進度，iCloud 卡住其中一個檔案時，進度照樣能到。難詞改回紅色。
- **2026-12-28 · 1.6** Mac 版可以[直接下載](https://github.com/jiangkun9871/BrushUp/releases/latest)，也可以[用 Homebrew 安裝](#zh-hant-start)，不用 Xcode。
- **2026-12-28 · 1.6** iPhone 的背誦頁更清爽：頂列只留一個 ⋯ 選單，答案先只顯示釋義和例句。系統打開「減少動態效果」時，動畫改為淡入淡出。
- **2026-12-28 · 1.6** 漏背了幾天？設一個每天最多複習的數量，積壓的複習會分攤到後面幾天，最容易忘的先背。
- **2026-12-28 · 1.6** 標記的詞直接在應用程式裡查，用自己的 DeepSeek 或同類服務的金鑰。
- **2026-12-23 · 1.4、1.5** 新增詞義本，收想細看的詞；形近、音近的詞分組更準。

全部版本見[更新紀錄（英文）](CHANGELOG.md)。

## 簡介

BrushUp（刷百遍）把一本單字書變成每天的計畫。它決定每天複習哪些詞、按什麼順序複習，再從認、聽、拼三方面來考。進度透過 iCloud 雲碟裡的一個資料夾在 iPhone 和 Mac 之間合併，不用註冊帳號，也沒有伺服器。

內建一本 60 個詞的範例單字書，釋義和例句都是為這個專案寫的。應用程式裡還能下載從中考到雅思、托福、GRE 的八本單字書，附簡體中文釋義。你自己的單字書可以從 Excel、CSV 或 TXT 匯入，應用程式會自動從裡面找出形近、音近和意近的詞。

<a name="zh-hant-start"></a>

## 快速開始

Mac 版需要 macOS 14 或更新版本，Apple 晶片和 Intel 都能用。

**直接下載**

在[官方網站（簡體中文）](https://jiangkun9871.github.io/BrushUp/)按 **下载 Mac 版**，或者到 [Releases](https://github.com/jiangkun9871/BrushUp/releases/latest) 下載 `BrushUp-….dmg`，打開後把應用程式拖進「應用程式」檔案夾。

**第一次打開**

應用程式已經過 Apple 簽署和公證。系統可能會問是否打開從網路下載的應用程式，按 **打開** 就行。

**也可以用 Homebrew 安裝**

```bash
brew tap jiangkun9871/brushup https://github.com/jiangkun9871/BrushUp
brew install --cask jiangkun9871/brushup/brushup
```

**更新和解除安裝（Homebrew）**

```bash
brew upgrade --cask brushup      # 更新到最新版本
brew uninstall --cask brushup    # 移除應用程式，學習進度會保留
```

iPhone 版正在準備，程式碼不在這個儲存庫裡。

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
    <td width="25%"><img src="docs/images/study.webp" alt="背誦卡片，單字是 quite"></td>
    <td width="25%"><img src="docs/images/answer.webp" alt="卡片背面，有釋義和例句，形近詞收成一行"></td>
    <td width="25%"><img src="docs/images/listening.webp" alt="聽音卡片，單字被蓋住"></td>
    <td width="25%"><img src="docs/images/spelling.webp" alt="拼寫頁，luggage 打了一半"></td>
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
    <td><b>辨析本</b><br>形近、音近、意近的詞放在一起對照，還能做題；背熟的詞會自己離開，想細看的詞收進詞義本。</td>
    <td><b>統計</b><br>學習紀錄、認識率和未來的複習量。</td>
    <td><b>打卡</b><br>當天的複習和新詞都背完才算。漏背幾天積壓的複習，可以按每天上限分攤。</td>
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

<a name="zh-hant-build"></a>

## 從原始碼安裝

**需要：** 一台裝有 Xcode 的 Mac。這個儲存庫只有 Mac 版。

先取得程式碼：按這個頁面頂部的 **Code → Download ZIP**，或者複製儲存庫（clone），再用 Xcode 打開 `BrushUp.xcodeproj`。

**裝到 Mac：** 執行目標選 **My Mac (Mac Catalyst)**，按 **Run**。

不連網也能用：發音用系統語音，範例單字書自帶例句。連網時，每個詞第一次出現會從有道詞典取例句、譯文和錄音，取到後存在裝置上。連不上有道詞典時，還沒查過的詞就沒有例句。

## 專案結構

```text
BrushUp/
├── Core.swift                 資料模型、等級、錯開高峰、複習順序
├── Store.swift                儲存、統計和預測
├── Session.swift              背誦流程和發音
├── Dictionary.swift           範例單字書的例句、連網查詞
├── Youdao.swift               有道詞典的例句和譯文
├── StudyView.swift            背誦卡片和聽音認詞
├── Spelling.swift             分組拼寫和字母鍵盤
├── Similar.swift              形近詞和意近詞
├── Alike.swift                按讀音和拼寫比較兩個詞有多像
├── Notebook.swift             詞義本
├── Explain.swift              查詞時發出去和收回來的內容
├── ExplainView.swift          查詞和它的設定
├── MixQuiz.swift              辨析練習
├── StatsView.swift            圖表
├── Backup.swift, Sync.swift   iCloud 雲碟備份與合併
├── BookImport.swift           匯入 Excel、CSV 和 TXT
├── Mac.swift                  側邊欄、鍵盤和視窗
└── Theme.swift, Flat.swift    顏色、字型和控制項
tools/
├── tests/                     每日複習上限的測試
├── sync-tests/                裝置之間合併進度的測試
└── load-simulation/           錯開高峰的模擬程式
```

## 授權

程式碼採用 [PolyForm Noncommercial License 1.0.0](LICENSE.md)，屬於**原始碼公開**：個人使用、學習、研究和其他非商業用途免費。需要商用，請提 issue 另外取得授權。

其他部分各有授權：

- `words.json` 和 `examples.json` 是為這個專案寫的，授權與程式碼相同。你匯入的單字書仍然屬於原來的權利人，請確認自己可以使用。
- 可下載的單字書（`docs/books`）整理自 [ECDICT](https://github.com/skywind3000/ECDICT)，採用 [MIT 授權](licenses/ECDICT.txt)，不是官方詞表。
- 連網查到的例句、譯文和錄音來自[有道詞典](https://dict.youdao.com)，權利歸原權利人所有，不在本專案授權條款的範圍內。部分釋義來自[維基詞典](https://en.wiktionary.org)，採用 CC BY-SA 4.0。
- 內建的中文字型是思源宋體（Noto Serif SC）的子集，採用 [SIL Open Font License 1.1](licenses/OFL-1.1.txt)。英文標誌由 Nunito 字型改成，授權相同。
