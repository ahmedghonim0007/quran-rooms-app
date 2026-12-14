"""Turn a fetched book into what the reader loads: a small index the chapter
list draws at once, and numbered chunks of text it opens as he reads.

Usage: python3 tool/split_library.py
"""
import gzip, json, os, glob, re, sys

SRC = os.path.expanduser('~/dev/quran_rooms/assets/library')
RAW = '/tmp/books'          # the fetched books, before splitting

DIA = re.compile('[\u064B-\u0652\u0670\u0640]')
PER_CHUNK = 60

GENERIC = {'فصل', 'حكاية', 'حكاية أخرى', 'باب', 'تنبيه', 'مسألة', 'الباب', 'الفصل', 'قصة', 'ذكر'}


def norm(s):
    return re.sub(r'\s+', ' ', DIA.sub('', s or '')).strip()


def clean(secs):
    """One chapter per heading.

    A heading that repeats the one before it is the same chapter carried over a
    page break, so the two are joined. A heading that says only «فصل» or «حكاية»
    takes its name from the first sentence under it, and when that name is the
    chapter already open, its text joins that chapter.
    """
    out = []
    for sec in secs:
        paras = [p for p in sec['p'] if p.strip()]
        if not paras:
            continue
        title = (sec['t'] or '').strip()
        # Some books carry the page's own title line («ج1 - ص9 - كتاب ... - الباب»)
        # because the crawl could not split it; the chapter is what follows the
        # book name.
        if re.match(r'^(ج\d+\s*-\s*)?ص\d+\s*-\s*كتاب', title):
            title = title.rsplit(' - ', 1)[-1].strip()
        elif title.startswith('كتاب ') and ' - ' in title:
            title = title.rsplit(' - ', 1)[-1].strip()
        t = norm(title)
        if not t or t in GENERIC:
            # A heading of «فصل» takes the opening words of the text under it,
            # cut at a word boundary and kept short enough to read as a title.
            first = norm(paras[0])
            words = re.split(r'[.،:؛]', first)[0].split()
            head = ''
            for w in words[:9]:
                if len(head) + len(w) + 1 > 48:
                    break
                head = (head + ' ' + w).strip()
            if len(head) >= 12:
                title, t = head, norm(head)
            elif out:
                seen = out[-1]['_seen']
                for p2 in paras:
                    if norm(p2) not in seen:
                        out[-1]['p'].append(p2)
                        seen.add(norm(p2))
                continue
        if t and out and t == out[-1]['_t']:
            seen = out[-1]['_seen']
            for p in paras:
                if norm(p) not in seen:
                    out[-1]['p'].append(p)
                    seen.add(norm(p))
            continue
        out.append({'t': title, '_t': t, 'p': paras, '_seen': {norm(p) for p in paras}})
    for o in out:
        o.pop('_t', None)
        o.pop('_seen', None)
    return out


def main():
    manifest = []
    for f in sorted(glob.glob(os.path.join(RAW, '*.json.gz'))):
        bid = os.path.basename(f).split('.')[0]
        if bid.isdigit() is False:
            continue
        data = json.loads(gzip.open(f).read())
        before = data.get('sections', [])
        if not before:
            continue
        secs = clean(before)
        print('CLEAN\t%s\t%s\t%d -> %d' % (bid, data.get('title', '')[:40], len(before), len(secs)))
        out = os.path.join(SRC, bid)
        os.makedirs(out, exist_ok=True)
        chunks, index = [], []
        for i in range(0, len(secs), PER_CHUNK):
            part = secs[i:i + PER_CHUNK]
            n = len(chunks)
            raw = json.dumps(part, ensure_ascii=False).encode()
            path = os.path.join(out, 'c%d.json.gz' % n)
            open(path, 'wb').write(gzip.compress(raw, 9))
            for s in part:
                index.append({'t': s['t'], 'c': n, 'n': len(s['p'])})
            chunks.append(os.path.getsize(path))
        json.dump(index, open(os.path.join(out, 'index.json'), 'w'), ensure_ascii=False)
        manifest.append({
            'id': bid,
            'title': data.get('title', '').split(' - ')[0].replace('كتاب ', '').strip(),
            'meta': data.get('meta', {}),
            'sections': len(secs),
            'sections_before': len(before),
            'chunks': len(chunks),
            'bytes': sum(chunks) + os.path.getsize(os.path.join(out, 'index.json')),
        })
        print(json.dumps(manifest[-1], ensure_ascii=False)[:200])
    json.dump(manifest, open(os.path.join(SRC, 'manifest.json'), 'w'), ensure_ascii=False, indent=1)
    print('books', len(manifest), 'bytes', sum(m['bytes'] for m in manifest))


if __name__ == '__main__':
    main()
