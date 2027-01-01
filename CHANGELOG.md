# Changelog

Newest first. The version is shown at the bottom of the Settings page.

## 1.14 (2027-01-01)

- iPhone: by ear, spelling and cross off now sit next to the progress bar on the study page, which leaves more room for the answer. The Mac app works as before.

## 1.13 (2027-01-01)

- iPhone: the word on the study page is back at its earlier height, higher up, and so is the speaker on listening cards. The Mac app works as before.

## 1.12 (2026-12-31)

- A new home page in cards. Reviews are blue and new words yellow, in the numbers and on the buttons. On the Mac: today, hard words and the last 7 days on the left, the check-in calendar and compare words on the right.
- iPhone: three entries in the bar at the bottom. Statistics open from the last 7 days on the home page.
- iPhone: by ear, spelling and cross off are small icons at the top of the study page; the small flame above the word marks it as hard.
- Check-ins count over all word books, so changing books no longer empties the calendar or the day streak.
- Statistics: tap or slide over the bars and lines to read each day.
- Settings → Word look-up is laid out more clearly and can show the balance of a DeepSeek account.
- Import a word book, on the home page, goes straight to the word books. Changing pages and scrolling long lists is smoother.

## 1.11 (2026-12-31)

- Mac: a new home page that fills the window. Today's words, hard words, compare words and the last 14 days on the left; the check-in calendar and what you remember of the book on the right.
- iPhone: the buttons on the study page are out in the open instead of in the ⋯ menu: cross off, hard, by ear and spelling, in a row at the bottom.
- iPhone: a new look for the home page, a floating bar at the bottom that you can tap or slide along, and livelier movement. Five words known in a row, and then every ten, get a word of praise.
- Cards are rounder on both, and the progress bar is a brush stroke that grows with every word.

## 1.10 (2026-12-31)

- Words are read with recordings from Youdao Dictionary, kept on the device once played. The system voice reads examples, and words without a recording or a connection.
- All examples now come from Youdao, with a Chinese translation, in every book including the sample one. Every example saved before is replaced when its word comes up. Offline, the sample book still shows its own examples until Youdao has been reached. Wiktionary only gives definitions, for words without a meaning.
- The privacy policy says what is sent to Youdao.

## 1.9 (2026-12-31)

- The key for word look-ups can sync between iPhone and Mac through iCloud Keychain, which is end-to-end encrypted: Settings → Word look-up. On for a newly entered key; a key entered earlier stays on its device until you turn it on. The address and model of the service travel with it. Each device still asks once before the first word is sent.
- Removing a synced key removes it from all devices. Turning syncing off keeps it on this device only.
- The Mac app from the website now has the signature that iCloud Keychain requires. A Mac build you make yourself without one keeps the key on that Mac, as before.

## 1.8.1 (2026-12-28)

- A privacy policy, in Settings and on the website. The app collects no data.
- Before the first word goes to an AI service, the app says what will be sent and where, and asks. Another service asks again; removing the key withdraws the agreement. Keys entered earlier are asked about once too.
- Added a privacy manifest and the declaration that only standard encryption is used, as Apple requires for uploads.
- Fixed: Remove the key only reacted to a tap on the words, not on the rest of the row.

## 1.8 (2026-12-28)

- Word books to download in the app: Settings → Word books → Download word books. Eight lists with Chinese meanings, for Zhongkao, Gaokao, CET-4, CET-6, the postgraduate entrance exam, IELTS, TOEFL and GRE, sorted from common to rare. They are adapted from the open-source dictionary ECDICT (MIT License) and are not official exam lists.
- The list and the books are files on the website (`docs/books`, made by `tools/books/make.py`), so they can be added to or corrected without a new version. Each download is checked before it is used. The same book on iPhone and Mac counts as one book when syncing.
- Fixed: words such as art and ad were skipped when importing a word book, because they look like parts of speech.
- Tests for downloading, in `tools/shop-tests`.

## 1.7.1 (2026-12-28)

- The Mac app is signed with a Developer ID and notarised by Apple, so macOS no longer blocks it the first time.
- The download is a disk image (`.dmg`): open it and drag the app to Applications. The app itself has not changed.

## 1.7 (2026-12-28)

- Syncing sends much less: examples, which are most of the data and rarely change, have a file of their own (`brushup-examples-…`), written only when it has changed and at most once an hour while studying. The sync file and the daily backup leave them out.
- Syncing no longer waits for one particular file. iCloud sometimes holds back the sync file, which is overwritten after every session, while the daily backup with the same content gets through. The app now reads whichever of the two is newer, and ignores an old one that arrives late.
- Restoring a backup puts the examples back. Backups from earlier versions restore as before, and a device still on an earlier version keeps syncing.
- Hard words, slow answers and words that come back are red again, as before 1.6.
- Tests for merging between devices, in `tools/sync-tests`.

## 1.6 (2026-12-28)

- A daily limit for reviews: Settings → Study → Most reviews per day. After missed days the words most easily forgotten come first and the rest move to the next days, instead of all landing on one. Finishing the day's share is enough to check in, and more can be reviewed after that. The forecast takes the limit into account. Without a limit nothing changes. The limit syncs between devices; both need this version. Tests for these rules are in `tools/tests`.
- iPhone: the top row of the study page has just Close, the progress and one ⋯ button. Hard word, cross off, spelling and listening are in its menu. A dot on it means spelling or listening is on, and a small flame on the card marks a hard word. The Mac has room and keeps its buttons.
- iPhone: the answer shows the meanings and the example. The explanation, look-alikes and similar words are folded into one line that says what is there; a tap opens them.
- Hard words, slow answers and words that come back are amber instead of red.
- Home: buttons that did nothing (“None left”, “All done”) are gone and the other one takes the whole row. “50 more”, “Learn 10 more new words” and the like now look like buttons.
- With Reduce Motion on, cards on the study page and questions on the practice page fade instead of sliding.
- Marked words are looked up inside the app, without a shortcut. Enter a key for DeepSeek, or another service with the same format, in Settings → Word look-up. Then a tap on the book brings the explanation to the back of the card and the notebook within seconds. The key stays on the device and is never backed up or synced. The two steps for the Shortcuts app are gone.
- While a card slides, the scroll bar no longer travels with it. It is hidden on the study page.
- Fixed: with a thousand or more reviews due, the numbers on the home page pushed it wider than the window. They now shrink to fit.

## 1.5 (2026-12-23)

- Words can be explained by a shortcut. While studying, the book next to a word just marks it. When the app is closed, a shortcut named “Word notes” (辨析 in Chinese) can take the marked words in the background and hand back a text for each, about that word alone: what it means at heart, how it is used, common phrases, an example, what to watch out for. The texts appear in the notebook, on the back of the card, and on the Mac. The app adds the two steps this needs to Shortcuts: Get words to explain, and Keep the explanations.
- The notebook is folded: the meaning and one line on what the word is about, and a tap opens the rest.
- Time spent in another app no longer counts as a slow answer.
- Fixed: on the practice page of the compare book, the old and the new question shared the height while they changed places, so the new one came in too low and jumped up. They now slide past each other, all the way across the window.
- The answers keep their size when the meanings appear, and the word glides up to make room. Another round slides in like the next question instead of closing the page and opening it again.

## 1.4 (2026-12-23)

- Meaning notebook: a small book button next to each word keeps it in a notebook of its own, where all its meanings, the example, look-alikes and differences are laid out to read. The button is on the study card, in the word list and in the hard words; the notebook is the first tab of the compare page and syncs between devices.
- Similar meanings go by the main meaning alone: the first sense in the book and in the dictionary, in the same part of speech. Words that only meet in a side meaning are gone, from the cards, the usage notes and the compare page (*pitch* no longer comes with *toss*).
- Look-alikes are now words that look or sound alike as a whole. Spelling and phonetics are compared together, so *vest* comes with *vase*, *phrase* with *phase* and *praise*, *acute* with *accuse*, *discard* with *disregard*. Before, only words a letter or two apart were found. The letters that differ are marked one by one.
- The compare page keeps itself up to date: words at level 4 and above, mastered or crossed off leave it, and a group goes once all of it is known. Forgotten words come back by themselves. The closest one or two known words stay beside a weak one, in grey. Search still finds everything.

## 1.3 (2026-12-22)

- Similar meanings: a word already shown as a look-alike is no longer repeated there, and synonyms from a dictionary have to share a meaning and a part of speech with the word.
- The recognition rate behind the review forecast no longer jumps after a few hundred answers.
- The iPhone version shows how long it still opens at the bottom of the Settings page, and sends a notification the evening before it has to be installed again.
- On first launch the interface follows the system language.
- Numbers from 1,000 up are written the same way everywhere, a day with one or two new words no longer shows as a hairline in the chart, and the compare page says what grey words are.

## 1.2 (2026-12-22)

- Every review is now kept: the day, and whether the word was known, unsure, forgotten or slow. The schedule doesn't change; the record makes it possible to test other schedules, such as FSRS, against real answers later. It is saved with the progress, synced and backed up.

## 1.1 (2026-12-22)

- Spelling: typing another word with the same meaning and length, such as baggage for luggage, no longer counts as a mistake. The page says how the word it wants begins and plays it again.
- The load simulation now uses a memory model that forgets (FSRS-4.5) instead of a fixed recognition rate, and compares the schedule with SM-2 and FSRS-4.5.
- Fixed: the English tip before spelling said "the 1 words" when there was only one.

## 1.0 (2026-12-22)

First public version.

- Seven review levels, with reviews spread out so words learned together don't all come due on the same day.
- Three ways to test a word: by sight, by ear and by spelling.
- Look-alikes and words with similar meanings, found automatically in the current book, with quizzes.
- Hard words are collected for extra practice.
- Statistics, a review forecast, check-ins and daily reminders.
- Word books imported from Excel, CSV or TXT, each with its own progress.
- iPhone and Mac versions that merge progress through iCloud Drive, in English and Chinese.
