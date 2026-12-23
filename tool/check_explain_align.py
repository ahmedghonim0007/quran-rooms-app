# -*- coding: utf-8 -*-
"""يتأكد أن شرح كل حديث مربوط بمكانه الصحيح في الكتاب.

الشرح مخزّن بمفتاح «i:<فهرس الحديث في الملف>» والفهرس يبدأ من صفر، لأن
البرنامج يقرأ em['i:$i'] وi هو موضع الحديث في القائمة. أي إزاحة بواحد تعني
أن كل حديث يعرض شرح الحديث الذي قبله، وهو خطأ لا يظهر في أي اختبار آخر.

الطريقة: نأخذ أول عبارة بين «» من كل شرح ونسأل: هل هي موجودة في نص الحديث
صاحب المفتاح أم في نص الحديث الذي قبله؟ الأغلبية تقول أي الإزاحتين صحيحة.

    python3 tool/check_explain_align.py [book ...]
"""
import gzip
import json
import re
import sys

BOOKS = ['bukhari', 'muslim', 'nasai', 'abudawud', 'tirmidhi', 'ibnmajah',
         'nawawi', 'riyadsalihin']


def norm(s):
    s = re.sub('[\u064B-\u0652\u0670\u0640]', '', s)
    s = s.replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا')
    s = s.replace('ى', 'ي').replace('ة', 'ه')
    s = re.sub(r'[^\w\u0621-\u064A ]', ' ', s)
    return re.sub(r'\s+', ' ', s).strip()


def check(book):
    try:
        hadiths = json.load(gzip.open('assets/hadith/%s.json.gz' % book))['hadiths']
        expl = json.load(gzip.open('assets/hadith/%s.explain.json.gz' % book))
    except FileNotFoundError:
        return None
    texts = [norm(r[3] or '') for r in hadiths]
    same = other = 0
    for key, val in expl.items():
        if not key.startswith('i:') or not isinstance(val, str):
            continue
        n = int(key[2:])
        m = re.search(r'«([^»]{12,60})', val)
        if not m:
            continue
        frag = norm(m.group(1))[:25]
        if len(frag) < 12:
            continue
        here = frag in texts[n] if n < len(texts) else False
        before = frag in texts[n - 1] if n > 0 else False
        if here and not before:
            same += 1
        elif before and not here:
            other += 1
    return same, other


def main(argv):
    bad = []
    for book in (argv or BOOKS):
        r = check(book)
        if r is None:
            continue
        same, other = r
        total = same + other
        if total == 0:
            print('%-14s لا عبارات مقتبسة كافية للفحص' % book)
            continue
        pct = 100.0 * same / total
        print('%-14s صحيح %d / %d = %.0f%%  (إزاحة %d)' % (book, same, total, pct, other))
        if pct < 80:
            bad.append(book)
    if bad:
        print('خطأ: الشروح مزاحة في: %s' % '، '.join(bad))
        return 1
    print('كل الشروح مربوطة بمكانها الصحيح')
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
