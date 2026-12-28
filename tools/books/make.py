#!/usr/bin/env python3
"""Makes the word books offered for download (docs/books) from ECDICT's ecdict.csv.

    python3 tools/books/make.py path/to/ecdict.csv

ECDICT: https://github.com/skywind3000/ECDICT, MIT License (licenses/ECDICT.txt).
Words are sorted from common to rare, in groups of 100. The same input always gives the same files.
"""
import csv, hashlib, io, json, pathlib, re, sys

OUT = pathlib.Path(__file__).resolve().parents[2] / 'docs/books'
BOOKS = [  # tag, id, Chinese name, English name
    ('zk', 'zhongkao', '中考词汇', 'Zhongkao (junior high)'),
    ('gk', 'gaokao', '高考词汇', 'Gaokao (senior high)'),
    ('cet4', 'cet4', '大学英语四级词汇', 'CET-4'),
    ('cet6', 'cet6', '大学英语六级词汇', 'CET-6'),
    ('ky', 'kaoyan', '考研英语词汇', 'Postgraduate entrance exam'),
    ('ielts', 'ielts', '雅思词汇', 'IELTS'),
    ('toefl', 'toefl', '托福词汇', 'TOEFL'),
    ('gre', 'gre', 'GRE 词汇', 'GRE'),
]
WORD = re.compile(r"^[A-Za-z][A-Za-z'\-. ]*$")
FIELD = re.compile(r'^\s*\[[^\]]{1,4}\]')                     # [医], [计], [网络]: senses of one trade, usually crowding out the common one
POS = re.compile(r'^\s*(n|v|vt|vi|a|adj|ad|adv|prep|pron|conj|num|int|interj|art|aux|abbr|pl|pref|suf|det)\.\s*')
FULL = {'a': 'adj', 'ad': 'adv', 'interj': 'int'}
KEEP = {'hamburger', 'customs', 'mechanics', 'gazetteer'}
PLACE = re.compile(r'(城市|港市|海港|港口|首府|首都|人名|姓氏|男子名|女子名|地名|郡)')


def senses(text):
    """Cuts at commas and semicolons that are not inside brackets"""
    out, cur, deep = [], '', 0
    for c in text:
        if c in '(（[<《': deep += 1
        if c in ')）]>》': deep = max(0, deep - 1)
        if c in ',，;；' and not deep:
            out.append(cur); cur = ''
        else:
            cur += c
    return [s.strip() for s in out + [cur] if s.strip()]


def meaning(raw):
    lines = [l.strip() for l in raw.replace('\\r', '').split('\\n') if l.strip()]
    common = [l for l in lines if not FIELD.match(l)] or [FIELD.sub('', l) for l in lines[:1]]
    parts, seen = [], set()
    for l in common:
        m = POS.match(l)
        pos, rest = (FULL.get(m[1], m[1]), l[m.end():]) if m else ('', l)
        keep = []
        for s in senses(rest):
            s = re.sub(r'\.{2,}|…+|。{2,}', '……', s).rstrip('。. ')
            if s and (pos[:1], s) not in seen:
                seen.add((pos[:1], s)); keep.append(s)
        if keep:
            if len(keep) > 1:
                keep = [s for s in keep if not re.search(r'[（(].*' + PLACE.pattern, s)] or keep
            parts.append((pos + '. ' if pos else '') + '，'.join(keep[:4]))
    return ' '.join(parts)


def rank(r):
    f, b = int(r['frq'] or 0), int(r['bnc'] or 0)
    return (f or b or 10 ** 9, r['word'].lower())


def main():
    rows = [r for r in csv.DictReader(open(sys.argv[1], encoding='utf8', newline='')) if r['tag'].strip()]
    OUT.mkdir(parents=True, exist_ok=True)
    books = []
    for tag, bid, name, en in BOOKS:
        mine = [r for r in rows if tag in r['tag'].split() and WORD.match(r['word']) and len(r['word']) <= 40]
        have = {r['word'].lower() for r in mine}
        def plural(r):  # plurals listed by mistake (whales, words): no frequency of their own, and the singular is in the book
            return (not int(r['frq'] or 0) and not int(r['bnc'] or 0) and r['word'].endswith('s') and not r['word'].endswith('ss')
                    and (r['word'][:-1].lower() in have or re.sub('ies$', 'y', r['word']).lower() in have - {r['word'].lower()}))
        def place(r):  # names of towns and people that slipped into the lists
            lines = [l for l in r['translation'].split('\\n') if not FIELD.match(l)]
            return len(lines) == 1 and bool(re.search(r'[（(\[].*' + PLACE.pattern, lines[0]) or re.match(r'\s*(n\.)?\s*(人名|地名)', lines[0]))
        gone = [r['word'] for r in mine if r['word'] not in KEEP and (plural(r) or place(r))]
        mine = sorted((r for r in mine if r['word'] not in set(gone)), key=rank)
        s = io.StringIO()
        w = csv.writer(s, lineterminator='\n')
        w.writerow(['组', '单词', '释义'])
        n = 0
        for r in mine:
            m = meaning(r['translation'])
            if not m: continue
            w.writerow([f'第{n // 100 + 1}组', r['word'], m]); n += 1
        raw = s.getvalue().encode()
        (OUT / f'{bid}.csv').write_bytes(raw)
        books.append(dict(id=bid, name=name, en=en, count=n, note='从常用到少见', noteEn='common to rare', file=f'{bid}.csv', sha256=hashlib.sha256(raw).hexdigest()))
        print(f'{name}\t{n}\t{len(raw) // 1024} KB\tleft out {len(gone)}: {" ".join(gone)}')
    index = dict(v=1, source='单词和释义整理自开源词库 ECDICT（MIT 许可），不是考试机构的官方词表。',
                 sourceEn='Words and Chinese meanings adapted from the open-source ECDICT (MIT License). Not official exam lists.', books=books)
    (OUT / 'index.json').write_text(json.dumps(index, ensure_ascii=False, indent=1) + '\n', encoding='utf8')


main()
