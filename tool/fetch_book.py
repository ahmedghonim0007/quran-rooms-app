import json, os, re, sys, html, time, urllib.request, gzip

UA = {"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/120 Safari/537.36"}
BASE = "https://shamela.ws/book/"
CACHE = "/tmp/shamela"
os.makedirs(CACHE, exist_ok=True)


def get(pid):
    req = urllib.request.Request(BASE + str(pid), headers=UA)
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.read().decode("utf-8", "replace")


def parse(t):
    m = re.search(r'<div class="nass"[^>]*data-page-num="(\d+)"[^>]*>(.*?)</div>\s*(?:<div class="nass"|</div>\s*</div>|$)', t, re.S)
    if not m:
        nxt = re.search(r'data-next-id="(\d+)"', t)
        return None, [], (int(nxt.group(1)) if nxt else None)
    body = m.group(2)
    paras = []
    for pm in re.finditer(r"<p>(.*?)</p>", body, re.S):
        s = pm.group(1)
        s = re.sub(r'<a href="#[^"]*" class="btn_tag.*?</a>', "", s, flags=re.S)
        s = re.sub(r'<span id="p\d+" class="anchor"></span>', "", s)
        s = re.sub(r"<[^>]+>", "", s)
        s = html.unescape(s).strip()
        if s:
            paras.append(s)
    nxt = re.search(r'data-next-id="(\d+)"', t)
    return int(m.group(1)), paras, (int(nxt.group(1)) if nxt else None)


def crawl(book_id, limit=None):
    cache = os.path.join(CACHE, f"{book_id}.jsonl")
    if os.path.exists(cache):
        rows = [json.loads(l) for l in open(cache)]
        if rows and rows[-1].get("end"):
            return rows
    rows = [json.loads(l) for l in open(cache)] if os.path.exists(cache) else []
    pid = (rows[-1]["id"] + 1) if rows else 1
    f = open(cache, "a")
    n = 0
    while pid:
        try:
            t = get(pid)
        except Exception:
            time.sleep(1)
            try:
                t = get(pid)
            except Exception:
                break
        page, paras, nxt = parse(t)
        f.write(json.dumps({"id": pid, "page": page, "paras": paras}, ensure_ascii=False) + "\n")
        f.flush()
        n += 1
        if limit and n >= limit:
            break
        pid = nxt
        time.sleep(0.12)
    if not pid:
        f.write(json.dumps({"end": True}, ensure_ascii=False) + "\n")
    f.close()
    return [json.loads(l) for l in open(cache)]


HEAD = re.compile(r'^(كتاب|باب|فصل|الباب|الفصل|تنبيه|مقدمة|المقدمة|خاتمة|الخاتمة)\b')


def build(rows):
    sections = []
    cur = {"t": "", "p": []}
    for r in rows:
        if r.get("end") or r.get("page") is None:
            continue
        for p in r["paras"]:
            if len(p) < 90 and HEAD.match(p):
                if cur["p"]:
                    sections.append(cur)
                cur = {"t": p, "p": []}
            else:
                cur["p"].append(p)
    if cur["p"]:
        sections.append(cur)
    return [s for s in sections if s["p"]]


if __name__ == "__main__":
    book_id = sys.argv[1]
    out = sys.argv[2]
    limit = int(sys.argv[3]) if len(sys.argv) > 3 else None
    rows = crawl(book_id, limit)
    secs = build(rows)
    data = {"sections": secs}
    raw = json.dumps(data, ensure_ascii=False).encode()
    gz = gzip.compress(raw, 9)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    open(out, "wb").write(gz)
    print(json.dumps({"book": book_id, "pages": len([r for r in rows if not r.get('end')]),
                      "sections": len(secs), "chars": len(raw), "gz": len(gz)}, ensure_ascii=False))
