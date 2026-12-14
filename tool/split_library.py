"""Turn a fetched book into what the reader loads: a small index the chapter
list draws at once, and numbered chunks of text it opens as he reads.

Usage: python3 tool/split_library.py
"""
import gzip, json, os, glob

SRC = os.path.expanduser('~/dev/quran_rooms/assets/library')
PER_CHUNK = 60          # sections in one chunk


def main():
    manifest = []
    for f in sorted(glob.glob(os.path.join(SRC, '*.json.gz'))):
        bid = os.path.basename(f).split('.')[0]
        if bid.isdigit() is False:
            continue
        data = json.loads(gzip.open(f).read())
        secs = data.get('sections', [])
        if not secs:
            continue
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
            'chunks': len(chunks),
            'bytes': sum(chunks) + os.path.getsize(os.path.join(out, 'index.json')),
        })
        print(json.dumps(manifest[-1], ensure_ascii=False)[:200])
    json.dump(manifest, open(os.path.join(SRC, 'manifest.json'), 'w'), ensure_ascii=False, indent=1)
    print('books', len(manifest), 'bytes', sum(m['bytes'] for m in manifest))


if __name__ == '__main__':
    main()
