"""يبني كتاب «الأحاديث القدسية» من بيانات الكتب الستة المضمَّنة في التطبيق.

كل حديث هنا مأخوذ نصًّا من open-hadith-data (CC BY 4.0): الإسناد يُطرح ويبقى كلام
الله وحده، والمصدر يُكتب تحته: البخاري برقمه، ومسلم بكتابه وبابه (نسخة مسلم في
البيانات ترقّم داخل كل كتاب، فأرقامها لا تطابق النسخ المتداولة).

قاعدة الاختيار: البخاري ومسلم فقط، وصيغة صريحة أن النبي ﷺ يرويه عن ربه، وكلام الله
هو متن الحديث من أوله لآخره — لا قصة فيها جملة لله، ولا آية قرآنية، ولا فتوى.

    python3 tool/build_qudsi.py
"""
import gzip
import json
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, 'assets', 'hadith')
OUT = os.path.join(DATA, 'qudsi.json.gz')

# صيغة صريحة أن النبي ﷺ يرويه عن ربه، في الكلام الذي يسبق كلام الله مباشرة.
FORMULA = re.compile(
    r'(?:قال\s+الله|يقول\s+الله|إن\s+الله\s+قال|إن\s+الله\s+يقول|فيما\s+يرويه\s+عن\s+ربه|'
    r'فيما\s+يروي\s+عن\s+ربه|فيما\s+روى\s+عن\s+الله|يرويه\s+عن\s+ربه|عن\s+ربه)'
)

# البخاري برقمه (أرقامه معروفة)، ومسلم بعبارة من متنه لأن نسخته في البيانات
# ترقّم داخل كل كتاب ولا تطابق النسخ المتداولة.
PICK_BUKHARI = [
    (3193, 'التوحيد والرحمة'),
    (4826, 'التوحيد والرحمة'),
    (7559, 'التوحيد والرحمة'),
    (6424, 'التوحيد والرحمة'),
    (1904, 'الصيام'),
    (5352, 'الصدقة والإنفاق'),
    (7405, 'الذكر والقرب'),
    (7536, 'الذكر والقرب'),
    (7504, 'الذكر والقرب'),
    (6502, 'الذكر والقرب'),
    (6491, 'الحساب والجزاء'),
    (7501, 'الحساب والجزاء'),
    (4780, 'الحساب والجزاء'),
    (2270, 'الحساب والجزاء'),
]

PICK_MUSLIM = [
    ('سبقت رحمتي غضبي', 'التوحيد والرحمة'),
    ('أين المتحابون بجلالي', 'التوحيد والرحمة'),
    ('إن أمتك لا يزالون يقولون', 'التوحيد والرحمة'),
    ('يا عبادي إني حرمت الظلم على نفسي', 'الحساب والجزاء'),
    ('إذا هم عبدي بحسنة ولم يعملها', 'الحساب والجزاء'),
    ('من جاء بالحسنة فله عشر أمثالها وأزيد', 'الحساب والجزاء'),
    ('أنا أغنى الشركاء عن الشرك', 'الحساب والجزاء'),
]

AR = '٠١٢٣٤٥٦٧٨٩'


def ar(n):
    return ''.join(AR[int(c)] for c in str(n))


def matn_of(text, phrase=None):
    """كلام الله وحده: القوس الذي يحتوي العبارة (أو الذي تسبقه الصيغة)، بلا إسناد.

    وشرط: الصيغة الصريحة في الكلام الذي يسبق القوس، أو في أوله، وإلا فليس هذا
    موضع حديث قدسي.
    """
    t = re.sub(r'\s+', ' ', text or '')
    at = t.find(phrase) if phrase else 0
    if at < 0:
        return None
    starts = [m.start() for m in re.finditer('«', t)]
    for open_at in reversed([x for x in starts if x <= max(at, 0)] or starts[:1]):
        close_at = t.find('»', open_at)
        if close_at < 0:
            continue
        before = t[max(0, open_at - 70):open_at]
        inside = t[open_at + 1:open_at + 60]
        if FORMULA.search(before) or FORMULA.search(inside):
            return t[open_at + 1:close_at].strip()
    return None


def source_of(book, row):
    num, kitab, bab, _ = row
    kitab = (kitab or '').strip().rstrip('.')
    bab = (bab or '').strip().rstrip('.')
    if book == 'bukhari':
        return f'البخاري {ar(num)} — {kitab}'
    return f'مسلم — {kitab}، {bab}'


def main():
    books = {}
    for b in ('bukhari', 'muslim'):
        with gzip.open(os.path.join(DATA, f'{b}.json.gz'), 'rt') as f:
            books[b] = json.load(f)['hadiths']

    picked = []  # (book, row, section)
    for num, section in PICK_BUKHARI:
        row = next((r for r in books['bukhari'] if r[0] == num), None)
        if row is None:
            raise SystemExit(f'لا يوجد حديث بهذا الرقم في البخاري: {num}')
        picked.append(('bukhari', row, section, None))
    for phrase, section in PICK_MUSLIM:
        picked.append(('muslim', None, section, phrase))

    rows = []
    missing = []
    for book, row, section, phrase in picked:
        if book == 'muslim':
            row = None
            body = None
            for cand in books['muslim']:
                if phrase not in (cand[3] or ''):
                    continue
                # الصيغة الصريحة شرط، وقد يكون الحديث نفسه مرويًا مرة بدونها.
                body = matn_of(cand[3], phrase)
                if body:
                    row = cand
                    break
            if row is None:
                missing.append(phrase)
                continue
        else:
            body = matn_of(row[3], None)
            if not body:
                # البخاري: نبحث عن رواية أخرى بنفس الرقم تحمل الصيغة الصريحة.
                body = None
                for cand in books['bukhari']:
                    if cand[0] != row[0]:
                        continue
                    body = matn_of(cand[3], None)
                    if body:
                        row = cand
                        break
                if not body:
                    missing.append(f'bukhari {row[0]}')
                    continue
        rows.append([len(rows) + 1, section, source_of(book, row), body])

    if missing:
        raise SystemExit('ناقص: ' + ' | '.join(missing))
    if len(rows) != len(PICK_BUKHARI) + len(PICK_MUSLIM):
        raise SystemExit('عدد الأحاديث مش مطابق')
    with gzip.open(OUT, 'wt', encoding='utf-8', compresslevel=9) as f:
        json.dump({'hadiths': rows}, f, ensure_ascii=False)
    print('كتبت', len(rows), 'حديثًا في', OUT, os.path.getsize(OUT), 'بايت')


if __name__ == '__main__':
    main()
