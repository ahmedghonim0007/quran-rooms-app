"""Pull a book's text from المكتبة الشاملة and pack it for the app.

Usage: python3 tool/fetch_book.py <book_id> <out.json.gz> [max_pages]

The book page (https://shamela.ws/book/<id>) carries the bibliographic card and
an index of page ids; each page then links to the next one with data-next-id.
A page that has no next link falls back to id+1, which is how the last page of
an indexed section continues.
"""
import json, os, re, sys, html, time, urllib.request, gzip

UA = {"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/120 Safari/537.36"}
BASE = "https://shamela.ws/book/"
CACHE = "/tmp/shamela"
os.makedirs(CACHE, exist_ok=True)


def get(url):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.read().decode("utf-8", "replace")


def meta(book_id):
    t = get(BASE + str(book_id))
    ids = sorted({int(m) for m in re.findall(r'/book/%d/(\d+)' % int(book_id), t)})
    betaka = re.search(r'<div class="nass betaka"[^>]*>(.*?)</div>\s*<p class="page-sub"', t, re.S)
    info = {}
    if betaka:
        txt = re.sub(r"<br\s*/?>", "\n", betaka.group(1))
        txt = html.unescape(re.sub(r"<[^>]+>", "", txt))
        for line in txt.split("\n"):
            if ":" in line or "：" in line:
                k, _, v = re.split(r"([:：])", line, maxsplit=1) + ["", ""] if False else (line.partition(":") if ":" in line else line.partition("："))
                info[k.strip()] = v.strip()
        info["_raw"] = txt.strip()
    title = re.search(r"<title>(.*?)</title>", t, re.S)
    info["_title"] = html.unescape(title.group(1)).strip() if title else ""
    return info, ids


def chapter_of(t):
    """The chapter a page belongs to, from the page title:
    «ص9 - كتاب الكبائر للذهبي - الكبيرة الأولى الشرك بالله - المكتبة الشاملة».
    A page with no chapter carries a text snippet there instead, so anything
    long is treated as no chapter at all."""
    m = re.search(r"<title>(.*?)</title>", t, re.S)
    if not m:
        return ""
    parts = [html.unescape(x).strip() for x in m.group(1).split(" - ")]
    parts = [x for x in parts if x and x != "المكتبة الشاملة"]
    if parts and re.match(r"^(ص|ج)\d+$", parts[0]):
        parts = parts[1:]
    if len(parts) >= 2:
        chap = " - ".join(parts[1:]).strip()
        return chap if 0 < len(chap) <= 120 else ""
    return ""


def parse(t):
    m = re.search(r'<div class="nass"[^>]*data-page-id="(\d+)"[^>]*data-page-num="(\d+)"[^>]*>(.*?)</div>\s*(?:<div class="nass"|<div id="appended_pages"|$)', t, re.S)
    if not m:
        return None, None, [], None, ""
    pid, pnum, body = int(m.group(1)), int(m.group(2)), m.group(3)
    paras = []
    for pm in re.finditer(r"<p[^>]*>(.*?)</p>", body, re.S):
        s = pm.group(1)
        s = re.sub(r'<a href="#[^"]*" class="btn_tag.*?</a>', "", s, flags=re.S)
        s = re.sub(r'<span[^>]*class="anchor"[^>]*></span>', "", s)
        s = re.sub(r"<[^>]+>", "", s)
        s = html.unescape(s).strip()
        if s:
            paras.append(s)
    nxt = re.search(r'data-next-id="(\d+)"', t)
    return pid, pnum, paras, (int(nxt.group(1)) if nxt else None), chapter_of(t)


def crawl(book_id, limit=None):
    cache = os.path.join(CACHE, "%s.jsonl" % book_id)
    rows = []
    if os.path.exists(cache):
        rows = [json.loads(l) for l in open(cache)]
        if rows and rows[-1].get("end"):
            return rows
    info, ids = meta(book_id)
    pid = (rows[-1]["id"] + 1) if rows else (ids[0] if ids else 1)
    top = (max(ids) if ids else 10 ** 9) + 40
    f = open(cache, "a")
    n = miss = 0
    while pid and pid <= top:
        try:
            t = get(BASE + "%d/%d" % (book_id, pid))
        except Exception:
            time.sleep(1)
            try:
                t = get(BASE + "%d/%d" % (book_id, pid))
            except Exception:
                miss += 1
                if miss >= 3:
                    break
                pid += 1
                continue
        page_id, pnum, paras, nxt, chap = parse(t)
        if pnum is None and not paras:
            miss += 1
            if miss >= 3:
                break
        else:
            miss = 0
            f.write(json.dumps({"id": pid, "page": pnum, "chap": chap, "paras": paras}, ensure_ascii=False) + "\n")
            f.flush()
        n += 1
        if limit and n >= limit:
            break
        pid = nxt if nxt else pid + 1
    if not pid or pid > top or (limit and n >= limit):
        pass
    else:
        f.write(json.dumps({"end": True}, ensure_ascii=False) + "\n")
    f.close()
    rows = [json.loads(l) for l in open(cache)]
    return rows


HEAD = re.compile(r'^(كتاب|باب|فصل|الباب|الفصل|تنبيه|مقدمة|المقدمة|خاتمة|الخاتمة|المجلد|القسم)\b')


def build(rows):
    sections, cur = [], {"t": "", "p": []}
    for r in rows:
        if r.get("end") or r.get("page") is None:
            continue
        chap = (r.get("chap") or "").strip()
        if chap and chap != cur["t"] and (not cur["p"] or len(chap) < 120):
            if cur["p"]:
                sections.append(cur)
            cur = {"t": chap, "p": []}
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
    book_id = int(sys.argv[1])
    out = sys.argv[2]
    limit = int(sys.argv[3]) if len(sys.argv) > 3 else None
    info, ids = meta(book_id)
    rows = crawl(book_id, limit)
    secs = build(rows)
    chars = sum(len("".join(s["p"])) for s in secs)
    data = {"meta": {k: v for k, v in info.items() if not k.startswith("_")},
            "title": info.get("_title", ""), "sections": secs}
    raw = json.dumps(data, ensure_ascii=False).encode()
    gz = gzip.compress(raw, 9)
    os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
    open(out, "wb").write(gz)
    print(json.dumps({"book": book_id, "index_pages": len(ids),
                      "pages": len([r for r in rows if not r.get("end")]),
                      "sections": len(secs), "chars": chars, "raw": len(raw), "gz": len(gz)},
                     ensure_ascii=False))
