# Writes the website (docs/index.html and docs/en/index.html).
# After a release: python3 tools/site.py 1.7.1
import os, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'docs'))
V=sys.argv[1]; G='https://github.com/jiangkun9871/BrushUp'; U='https://jiangkun9871.github.io/BrushUp/'
D=f'{G}/releases/download/{V}/BrushUp-{V}.dmg'
zh=dict(lang='zh-Hans',r='',url=U,other='en/',otherlang='en',othername='English',title='刷百遍：iPhone 和 Mac 上的背单词应用',
 desc='刷百遍把一本词书变成每天的计划，从认、听、拼三方面来考。Mac 版可以直接下载，不用注册账号。',name='刷百遍',get='下载',
 h1='把一本词书，<wbr>变成<em>每天的计划</em>',lead='今天该复习哪些词，刷百遍替你排好，再从认、听、拼三方面来考。',
 b1='下载 Mac 版',req=f'版本 {V}，需要 macOS 14 或更高版本，Apple 芯片和 Intel 都能用',
 macalt='Mac 和 iPhone 上的刷百遍，两边显示同样的今日复习数、新词数和连续天数',
 demoalt='在手机上背单词：点开一个不认识的词，左滑一个认识的词，再把它拼出来',demoh='每个词，三种动作',
 steps=[('不认识，点一下','答案打开，有释义、例句和相关的词。过几张卡片，它还会再出现。'),('认识，往左滑','答案会打开让你核对。记错了，再点一下卡片。'),('过关了，拼一遍','看意思、听发音，把它拼出来。拼成意思一样的另一个词，不算错。')],
 lh='记得越牢，隔得越久',ll='每个词有七个等级，等级决定隔几天再复习。同一天学的词会错开到期，不会都挤在一天。',unit='天',
 ph='容易混的、听不出的，都有地方练',pl='界面有中文和英文两种，随时可以在设置里切换。',
 phones=[('listening','听音卡片，单词被盖住','听音认词','先听出是哪个词，再听它在句子里怎么用。'),('compare','成组的形近词，不同的字母标红','辨析本','形近、音近、意近的词放在一起对照，还能做题。'),('stats','学习记录和复习预测','统计','看认识率，也看未来几天要复习多少。'),('check-in','打卡日历','打卡','当天的复习和新词都背完才算。漏了几天，积压的复习可以按每天上限分摊。')],
 im='.zh-Hans',nav=('功能','常见问题'),facts=('非商业用途免费','不用注册','没有广告','不联网也能背'),
 fh='常见问题',faq=[('漏背了几天，会怎么样？','没背的复习会留着，下次打开时，最容易忘的词先出来。积压太多的话，可以在设置里定一个每天最多复习的数量，剩下的会分摊到后面几天。'),
  ('有现成的词书吗？','有。在“设置 → 词书 → 下载词书”里，有中考、高考、四六级、考研、雅思、托福和 GRE 八本，带中文释义，从常用到少见排好。它们整理自开源词库 ECDICT，不是官方词表。'),
  ('怎么导入自己的词书？','在设置里选“导入 Excel 词书”，支持 .xlsx、CSV 和 TXT。单词单独放一列就行，最好第一行写上“单词”“释义”“单元”这样的表头，没有也能认。'),
  ('手机和电脑怎么同步？','两边登录同一个 Apple 账户，打开 iCloud 云盘，再用同一个备份文件夹。两边背的会自动合并，一般几秒到几分钟对上。'),
  ('换手机或者重装，进度会丢吗？','打开了自动备份就不会。词书、进度、难词和学习记录都存在你的 iCloud 云盘里，保留最近 10 天。在新手机上装好以后，选回同一个位置就能恢复。'),
  ('不联网能用吗？','能。没有网时，发音用系统语音，示例词书用自带的例句。有网时，例句和单词录音来自有道词典，取到后存在设备上；导入的词书里还没查过的词，要联网才有例句。'),
  ('要花钱吗？','Mac 版用于个人学习和其他非商业用途是免费的，没有广告，也没有内购。需要商用，请先联系作者取得授权。'),
  ('iPhone 版什么时候有？',f'正在准备，时间还没定。')],
 dh='词书和进度都是你的',pair=[('用自己的词书','从 Excel、CSV 或 TXT 导入，应用会自动找出形近、音近和意近的词。也可以在应用里下载中考到 GRE 的词书。'),('不用注册账号','没有账号，也没有服务器。进度通过你自己的 iCloud 云盘，在 iPhone 和 Mac 之间合并。')],
 ih='安装 Mac 版',ol=['双击打开下载的 DMG 文件','把“刷百遍”拖进“应用程序”','从“应用程序”里打开它。系统询问时，点“打开”'],i2='也可以用 Homebrew 安装',i2p='在终端里运行：',i2q='以后更新，运行：',
 soon='iPhone 版', soon2='即将推出',
 iphone='iPhone 版正在准备，还没有上架 App Store。',
 lic='© 2026 Kun Jiang，非商业用途可免费使用',fl=[('源代码',G+'/tree/zh-Hans'),('更新记录（英文）',G+'/blob/main/CHANGELOG.md'),('反馈问题',G+'/issues'),('许可（英文）',G+'/blob/main/LICENSE.md'),('隐私政策','privacy.html')])
en=dict(lang='en',r='../',url=U+'en/',other='../',otherlang='zh-Hans',othername='中文',title='BrushUp: vocabulary for iPhone and Mac',
 desc='BrushUp turns a word book into a daily plan and tests each word by sight, by ear and by spelling. Download it for Mac; no account needed.',name='BrushUp',get='Download',
 h1='Turn a word book into a <em>daily plan</em>',lead='BrushUp works out which words are due today, then tests them by sight, by ear and by spelling.',
 b1='Download for Mac',req=f'Version {V}, for macOS 14 or later on Apple silicon and Intel',
 macalt='BrushUp on Mac and iPhone, showing the same reviews, new words and day streak',
 demoalt='Studying on the phone: tapping a word that is not known, swiping one that is, then spelling it',demoh='Three moves for every word',
 steps=[("Don't know it? Tap.",'The answer opens with the meanings, an example and related words. The word comes back a few cards later.'),('Know it? Swipe left.','The answer opens so you can check yourself. Tap the card if you were wrong.'),('Passed? Spell it.',"Type it from its meaning and sound. Another word with the same meaning isn't marked wrong.")],
 lh='The better you know it, the longer it waits',ll="Each word is at one of seven levels, which decide how many days pass before its next review. Words learned on the same day are spread out, so they don't all come due together.",unit='days',
 ph='Practice for the words you mix up or mishear',pl='The app is in English and Chinese.',
 phones=[('listening','A listening card with the word covered','Listening','Work out the word by ear, then hear it in a sentence.'),('compare','Look-alike words in a group, differing letters in red','Compare words','Words that look, sound or mean alike, side by side, with questions.'),('stats','Study history and review forecast','Stats','How many words you know, and how many reviews are coming.'),('check-in','Check-in calendar','Check-in',"A day counts when its reviews and new words are done. After missed days, a daily limit spreads out what piled up.")],
 im='',nav=('Features','FAQ'),facts=('Free for noncommercial use','No account','No ads','Works offline'),
 fh='Common questions',faq=[('What happens if I miss a few days?','The reviews wait for you, and the words you are most likely to forget come first. If too many pile up, set a daily limit in Settings and the rest move to the following days.'),
  ('Are there ready-made word books?','Yes. Settings → Word books → Download word books has eight lists with Chinese meanings: Zhongkao, Gaokao, CET-4, CET-6, the postgraduate entrance exam, IELTS, TOEFL and GRE, sorted from common to rare. They are adapted from the open-source ECDICT and are not official lists.'),
  ('How do I import my own word book?','Choose “Import a word book (Excel)” in Settings. It reads .xlsx, CSV and TXT. Put the words in their own column, ideally under headers such as Word, Meaning and Unit; files without headers work too.'),
  ('How do iPhone and Mac stay in sync?','Sign in to the same Apple Account on both, turn on iCloud Drive and use the same backup folder. What you study on each is merged automatically, usually within seconds to minutes.'),
  ('Will I lose my progress on a new phone?','Not if automatic backup is on. Your word books, progress, hard words and study log are kept in your iCloud Drive for the last 10 days of use. Install the app on the new phone and choose the same place to restore.'),
  ('Does it work offline?','Yes. Offline, the system voice reads the words and the sample book shows its own examples. Online, examples and recordings of words come from Youdao Dictionary and are then kept on the device; in books you import, a word not looked up yet has no example until you are online.'),
  ('Does it cost anything?','The Mac app is free for personal use, study and other noncommercial purposes, with no ads and no in-app purchases. For commercial use, please ask for a licence first.'),
  ('When is the iPhone version coming?',f'It is being prepared, and there is no date yet.')],
 dh='Your word books, your progress',pair=[('Bring your own books','Import from Excel, CSV or TXT, and the app finds words that look, sound or mean alike. Lists for exams up to GRE can be downloaded in the app.'),('No account','There is no sign-up and no server. Progress moves between iPhone and Mac through your own iCloud Drive.')],
 ih='Install on a Mac',ol=['Double-click the DMG file to open it','Drag the app, 刷百遍, to Applications','Open it from Applications. If macOS asks, click Open'],i2='Or install with Homebrew',i2p='Run in Terminal:',i2q='To update later:',
 soon='iPhone', soon2='Coming soon',
 iphone="The iPhone version is being prepared and isn't on the App Store yet.",
 lic='© 2026 Kun Jiang. Free for noncommercial use',fl=[('Source code',G),('Changelog',G+'/blob/main/CHANGELOG.md'),('Report a problem',G+'/issues'),('Licence',G+'/blob/main/LICENSE.md'),('Privacy','privacy.html')])
ICON = '<svg viewBox="0 0 28 24" width="28" height="24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">%s</svg>'
MAC = ICON % '<rect x="5" y="4" width="18" height="12.5" rx="2"/><path d="M2 20h24"/>'
PHONE = ICON.replace('0 0 28 24', '6 0 16 24').replace('width="28"', 'width="16"') % '<rect x="8" y="2" width="12" height="20" rx="3"/><path d="M12.5 5h3"/>'


def page(t):
    r=t['r']; im=r+'images/'
    alt=[('zh-Hans',U),('en',U+'en/'),('x-default',U)]
    return f'''<!DOCTYPE html>
<html lang="{t['lang']}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{t['title']}</title>
<meta name="description" content="{t['desc']}">
<link rel="canonical" href="{t['url']}">
{chr(10).join(f'<link rel="alternate" hreflang="{a}" href="{b}">' for a,b in alt)}
<meta property="og:type" content="website">
<meta property="og:title" content="{t['title']}">
<meta property="og:description" content="{t['desc']}">
<meta property="og:url" content="{t['url']}">
<meta property="og:image" content="{U}images/share{t["im"]}.jpg">
<meta name="twitter:card" content="summary_large_image">
<link rel="icon" href="{im}icon.png">
<link rel="apple-touch-icon" href="{im}icon.png">
<link rel="stylesheet" href="{r}site.css">
</head>
<body>
<header><div class="wrap">
<a class="name" href="./"><img src="{im}icon.png" alt="" width="36" height="36">{t['name']}</a>
<a class="wide" href="#features">{t['nav'][0]}</a>
<a href="#faq">{t['nav'][1]}</a>
<a href="{t['other']}" lang="{t['otherlang']}" hreflang="{t['otherlang']}">{t['othername']}</a>
<a class="wide" href="{G}">GitHub</a>
<a class="go" href="#install">{t['get']}</a>
</div></header>
<div class="top">
<div class="wrap hero">
<h1>{t['h1']}</h1>
<p class="lead">{t['lead']}</p>
<div class="act"><a class="btn" href="{D}">{MAC}{t['b1']}</a><span class="btn soon">{PHONE}<span>{t['soon']}</span> <small>{t['soon2']}</small></span></div>
<p class="small">{t['req']}</p>
<ul class="facts">{''.join(f'<li>{x}</li>' for x in t['facts'])}</ul>
<img class="shot" src="{im}mac{t["im"]}.webp" width="1676" height="985" alt="{t['macalt']}">
</div>
</div>
<main>
<section class="wrap demo" id="features">
<img src="{im}demo{t["im"]}.svg" width="438" height="906" alt="{t['demoalt']}">
<div><h2>{t['demoh']}</h2>
<ul class="steps">
{chr(10).join(f'<li><h3>{a}</h3><p>{b}</p></li>' for a,b in t['steps'])}
</ul></div>
</section>
<section class="wrap">
<h2>{t['lh']}</h2>
<p class="lead">{t['ll']}</p>
<ol class="levels">
{chr(10).join(f'<li><span class="dots" aria-hidden="true">{"<u></u>"*n}{"<s></s>"*(7-n)}</span><span><b>{d}</b>{"day" if d==1 and t["lang"]=="en" else t["unit"]}</span><i style="--d:{d}"></i></li>' for n,d in enumerate((1,2,4,7,15,30,60),1))}
</ol>
</section>
<section class="wrap">
<h2>{t['ph']}</h2>
<p class="lead">{t['pl']}</p>
<div class="phones">
{chr(10).join(f'<div><img src="{im}{i}{t["im"]}.webp" width="546" height="1134" loading="lazy" alt="{a}"><h3>{h}</h3><p>{p}</p></div>' for i,a,h,p in t['phones'])}
</div>
</section>
<section class="wrap">
<h2>{t['dh']}</h2>
<div class="pair">
{chr(10).join(f'<div><h3>{h}</h3><p>{p}</p></div>' for h,p in t['pair'])}
</div>
</section>
<section class="wrap" id="faq">
<h2>{t['fh']}</h2>
<div class="faq">
{chr(10).join(f'<details><summary>{q}</summary><p>{a}</p></details>' for q,a in t['faq'])}
</div>
</section>
</main>
<div class="end">
<section class="wrap" id="install">
<h2>{t['ih']}</h2>
<ol class="how">{''.join(f'<li>{x}</li>' for x in t['ol'])}</ol>
<a class="btn" href="{D}">{MAC}{t['b1']}</a>
<details><summary>{t['i2']}</summary>
<p class="small">{t['i2p']}</p>
<pre><code>brew tap jiangkun9871/brushup {G}
brew install --cask jiangkun9871/brushup/brushup</code></pre>
<p class="small">{t['i2q']}</p>
<pre><code>brew upgrade --cask brushup</code></pre>
</details>
<p class="phone-note">{t['iphone']}</p>
</section>
<footer><div class="wrap"><span>{t['lic']}</span>
{chr(10).join(f'<a href="{b}">{a}</a>' for a,b in t['fl'])}
</div></footer>
</div>
</body>
</html>
'''
open('index.html','w').write(page(zh)); open('en/index.html','w').write(page(en))

# The privacy policy; the app shows the same points in PrivacyPage (BrushUp/SettingsPages.swift): change them together
PRIVACY = dict(zh=dict(title='隐私政策', back='回首页', date='2026 年 12 月 31 日起生效', parts=[
  ('我们不收集你的数据', '刷百遍没有账号，没有广告，也没有统计或跟踪。作者没有服务器，看不到你的词书、进度和设置。'),
  ('数据存在哪里', '词书、进度和设置存在你的设备上。打开自动备份后，也会存进你选的文件夹，比如你自己的 iCloud 云盘，用来备份和在 iPhone、Mac 之间同步。iCloud 云盘由 Apple 按它的隐私政策管理。<br>AI 查词的密钥存在系统的钥匙串里，不进备份。打开“用 iCloud 钥匙串同步密钥”后，它会端到端加密，传到你登录同一个 Apple 账户的其他设备。第一次填写密钥时，这一项默认打开，可以在“设置 → 查词”里关掉；以前填过的密钥，你打开之前不会同步。'),
  ('什么时候联网', '<b>查例句和释义：</b>把单词发给有道词典，没有译文的例句也发给它翻译。没有释义的词查不到时，再把单词发给维基词典（Wiktionary）查释义。<br><b>发音：</b>把要读的单词发给有道词典，取回录音后存在设备上。例句用系统语音读，不发出。<br><b>下载词书：</b>从放在 GitHub 上的本网站下载，不发出你的内容。<br><b>AI 查词：</b>默认关闭。只有你填了自己的密钥，并且同意之后，才会把要查的单词、它在词书上的意思和密钥发给你选的服务（默认是 DeepSeek）。用 DeepSeek 时，点「余额」会用密钥问它账户里还剩多少。学习进度不会发出。<br>和访问任何网站一样，这些服务能看到你的 IP 地址，怎样处理以它们的隐私政策为准：有道、<a href="https://foundation.wikimedia.org/wiki/Policy:Privacy_policy">维基媒体</a>、<a href="https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement">GitHub</a>，AI 服务请看你所选的那一家。'),
  ('通知', '学习提醒由手机自己安排，不经过任何服务器。'),
  ('测试版', '如果你通过 TestFlight 安装，Apple 会把崩溃记录、使用次数和你主动提交的反馈提供给作者，只用来改进应用。'),
  ('怎样删除', '删掉应用，设备上的词书和进度就没了。备份在你选的文件夹里，需要自己删除。不想再用 AI 查词，在“设置 → 查词”里删掉密钥，同意也一并撤回；同步过的密钥会从你所有设备上删掉。'),
  ('联系和变更', f'有问题请<a href="{G}/issues">在 GitHub 上提出</a>，那里的内容是公开的，请不要写个人信息。政策有变化时会更新这一页和上面的日期。')]),
 en=dict(title='Privacy policy', back='Home', date='In effect from 31 December 2026', parts=[
  ('We collect no data', 'BrushUp has no account, no advertising, and no analytics or tracking. The author runs no server and can’t see your word books, progress or settings.'),
  ('Where your data is kept', 'Word books, progress and settings are stored on your device. With automatic backup on, they are also saved in the folder you choose, such as your own iCloud Drive, for backup and for syncing between iPhone and Mac. Apple runs iCloud Drive under its own privacy policy.<br>The key for AI look-up is kept in the system keychain and never in backups. With “Sync the key with iCloud Keychain” on, it reaches your other devices with the same Apple Account, end-to-end encrypted. This is on when you first enter a key and can be turned off in Settings → Word look-up; a key entered in an earlier version is not synced until you turn it on.'),
  ('When the app goes online', '<b>Examples and definitions:</b> the word, and an example without a translation, are sent to Youdao Dictionary. Words without a meaning are also sent to Wiktionary for a definition.<br><b>Pronunciation:</b> the word to be read is sent to Youdao Dictionary, and the recording is kept on the device. Examples are read by the system voice and not sent for this.<br><b>Downloading word books:</b> they come from this website, which is hosted on GitHub. Nothing of yours is sent.<br><b>AI look-up:</b> off by default. Only after you enter your own key and agree are the word, its meaning in the book and the key sent to the service you chose (DeepSeek unless you change it). With DeepSeek, tapping Balance sends it the key to ask how much is left. Your progress is never sent.<br>As with any website, these services see your IP address and handle it under their own policies: Youdao, <a href="https://foundation.wikimedia.org/wiki/Policy:Privacy_policy">Wikimedia</a>, <a href="https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement">GitHub</a>, and that of the AI service you chose.'),
  ('Notifications', 'Study reminders are scheduled by the phone itself and pass through no server.'),
  ('Test versions', 'If you install through TestFlight, Apple gives the author crash reports, usage counts and any feedback you send. They are used only to improve the app.'),
  ('Deleting your data', 'Deleting the app removes the word books and progress on that device. Backups stay in the folder you chose until you delete them. To stop using AI look-up, remove the key in Settings → Word look-up; that also withdraws your agreement, and a synced key is removed from all your devices.'),
  ('Contact and changes', f'Please <a href="{G}/issues">ask on GitHub</a>. What you write there is public, so leave out personal details. If this policy changes, this page and the date above are updated.')]))


def privacy(t, p, other):
    r = t['r']
    return f'''<!DOCTYPE html>
<html lang="{t['lang']}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{p['title']} · {t['name']}</title>
<link rel="canonical" href="{t['url']}privacy.html">
<link rel="icon" href="{r}images/icon.png">
<link rel="stylesheet" href="{r}site.css">
</head>
<body>
<header><div class="wrap">
<a class="name" href="./"><img src="{r}images/icon.png" alt="" width="36" height="36">{t['name']}</a>
<a href="{other}" lang="{t['otherlang']}" hreflang="{t['otherlang']}">{t['othername']}</a>
<a href="./">{p['back']}</a>
</div></header>
<main>
<section class="wrap text">
<h1>{p['title']}</h1>
<p class="lead">{p['date']}</p>
{chr(10).join(f'<h2>{h}</h2><p>{b}</p>' for h, b in p['parts'])}
</section>
</main>
</body>
</html>
'''


open('privacy.html', 'w').write(privacy(zh, PRIVACY['zh'], 'en/privacy.html')); open('en/privacy.html', 'w').write(privacy(en, PRIVACY['en'], '../privacy.html'))

# The app's own Chinese typeface (Noto Serif SC, licenses/OFL-1.1.txt), cut down to the characters
# on the pages. Needed only when the text has new characters: pip install fonttools brotli
try:
    from fontTools import subset
    from fontTools.ttLib import TTFont
except ImportError:
    print('fonttools is missing: docs/fonts left as they were')
else:
    os.makedirs('fonts', exist_ok=True)
    seen = {ord(c) for p in ('index.html', 'en/index.html', 'privacy.html', 'en/privacy.html') for c in open(p, encoding='utf-8').read() if ord(c) > 0x2000}
    for weight in ('Medium', 'Bold'):
        font = TTFont(f'../BrushUp/BrushUpSong-{weight}.ttf', recalcTimestamp=False)
        o = subset.Options(); o.flavor = 'woff2'; o.layout_features = ['kern', 'liga', 'lnum', 'locl']; o.name_IDs = ['*']
        s = subset.Subsetter(o); s.populate(unicodes=seen); s.subset(font)
        font.flavor = 'woff2'; font.save(f'fonts/zh-{weight.lower()}.woff2')

# Browsers keep old copies for a while: a new address for each change keeps page, style and fonts in step
import hashlib, re
tag = lambda p: hashlib.sha256(open(p, 'rb').read()).hexdigest()[:8]
css = open('site.css', encoding='utf-8').read()
css = re.sub(r'(fonts/[\w-]+\.woff2)(\?\w+)?', lambda m: f'{m[1]}?{tag(m[1])}', css)
open('site.css', 'w', encoding='utf-8').write(css)
for p in ('index.html', 'en/index.html', 'privacy.html', 'en/privacy.html'):
    html = open(p, encoding='utf-8').read()
    html, n = re.subn(r'site\.css(\?\w+)?"', f'site.css?{tag("site.css")}"', html)
    assert n == 1, p
    open(p, 'w', encoding='utf-8').write(html)
