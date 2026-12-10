#!/usr/bin/env python3
"""Build lib/i18n_full.dart from the base maps plus the reviewed language data.

The app keeps its English text in `kEn` (lib/i18n.dart, keyed by the Arabic
source string) and its older per-language maps in `kMore` (lib/i18n_more.dart,
keyed by the English string).  This script adds a complete map for each of the
languages we support properly: it takes the existing map as the base and
overrides it with the reviewed data in tool/i18n_data/<code>.json, then checks
that every language really covers every key.

Run it after changing tool/i18n_data/:

    python3 tool/gen_i18n_full.py

`test/i18n_langs_test.dart` re-checks the generated file on every CI run.
"""

import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA = os.path.join(ROOT, 'tool', 'i18n_data')

# Languages that get a complete map, in the order the picker shows them.
CODES = ['es', 'pt_BR', 'pt_PT', 'ru', 'id', 'ms', 'ur', 'uk', 'nb',
         'tr', 'fr', 'de', 'fa', 'hi', 'bn', 'zh', 'ja', 'sw', 'ha', 'it',
         'ko', 'nl']

# Where a language starts from before its own data is applied.
BASE = {'pt_BR': 'pt', 'pt_PT': 'pt', 'nb': 'no'}

# Languages written in Arabic script.
ARABIC_SCRIPT = {'ar', 'fa', 'ur'}

# Text that is correctly identical to the English in that language: proper
# nouns, brand names and loanwords the country itself uses.
SAME_OK = {
    # The tasmee section's own name: it is Arabic, and every language keeps it.
    'Tasmee',
    # Prayer names, schools and country names that a language writes the same way.
    'Fajr',
    'Dhuhr',
    'Asr',
    'Maghrib',
    'Isha',
    'Madhab',
    'Manual',
    "Shafi'i",
    'Hanafi',
    'Tunisia',
    'Algeria',
    '?', 'OK', 'Sakin', 'Quran', 'Surah', 'Adhan', 'Bio', 'Audio', 'Version',
    'Name', 'Page', 'Home', 'Egypt', 'Kuwait', 'Qatar', 'Makkah', 'Madinah',
    'UAE', 'Saudi Arabia', 'Turquoise', 'clip', 'Reels',
}

# Same, but only where that language really uses the word.
SAME_OK_BY_LANG = {
    ('id', 'Surah {name}'),   # "surah" is the Indonesian word
    ('ms', 'Surah {name}'),   # "surah" is the Malay word
}

ESC = {'n': '\n', 't': '\t', 'r': '\r', '\\': '\\', "'": "'", '"': '"',
       '$': '$', '0': '\0'}


def read(path):
    with open(path, encoding='utf-8') as fh:
        return fh.read()


def unescape(text):
    out, i = [], 0
    while i < len(text):
        if text[i] == '\\' and i + 1 < len(text):
            c = text[i + 1]
            if c == 'u' and i + 5 < len(text):
                try:
                    out.append(chr(int(text[i + 2:i + 6], 16)))
                    i += 6
                    continue
                except ValueError:
                    pass
            out.append(ESC.get(c, c))
            i += 2
            continue
        out.append(text[i])
        i += 1
    return ''.join(out)


def tokens(src):
    """Yield ('s', string) and ('c', brace-or-colon) skipping comments."""
    i, n, out = 0, len(src), []
    while i < n:
        c = src[i]
        if c == '/' and i + 1 < n and src[i + 1] == '/':
            while i < n and src[i] != '\n':
                i += 1
            continue
        if c in "'\"":
            quote, i, buf = c, i + 1, []
            while i < n:
                ch = src[i]
                if ch == '\\':
                    buf.append(src[i:i + 2])
                    i += 2
                    continue
                if ch == quote:
                    i += 1
                    break
                buf.append(ch)
                i += 1
            out.append(('s', unescape(''.join(buf))))
            continue
        if c in '{}:,':
            out.append(('c', c))
        i += 1
    return out


def flat_map(src, start):
    depth, res, key = 0, {}, None
    for kind, value in tokens(src[start:]):
        if kind == 's':
            if depth == 1 and key is None:
                key = value
            elif depth == 1:
                res[key] = value
                key = None
        else:
            if value == '{':
                depth += 1
            elif value == '}':
                depth -= 1
                if depth == 0:
                    break
    return res


def nested_map(src, start):
    depth, res, code, inner, key = 0, {}, None, {}, None
    for kind, value in tokens(src[start:]):
        if kind == 's':
            if depth == 1 and code is None:
                code = value
            elif depth == 2 and key is None:
                key = value
            elif depth == 2:
                inner[key] = value
                key = None
        else:
            if value == '{':
                depth += 1
            elif value == '}':
                if depth == 2:
                    if code is not None:
                        res[code] = inner
                    code, inner, key = None, {}, None
                depth -= 1
                if depth == 0:
                    break
    return res


def placeholders(text):
    return set(re.findall(r'\{(\w+)\}', text))


def dart_str(text):
    out = (text.replace('\\', '\\\\').replace("'", "\\'")
               .replace('$', '\\$').replace('\n', '\\n')
               .replace('\r', '\\r').replace('\t', '\\t'))
    return "'" + out + "'"


def main():
    i18n = read(os.path.join(ROOT, 'lib', 'i18n.dart'))
    more = read(os.path.join(ROOT, 'lib', 'i18n_more.dart'))
    k_en = flat_map(i18n, i18n.index('const Map<String, String> kEn'))
    k_more = nested_map(more, more.index(
        'const Map<String, Map<String, String>> kMore'))

    with open(os.path.join(DATA, '_newkeys.json'), encoding='utf-8') as fh:
        new_keys = json.load(fh)
    keys = set(k_en.values()) | set(new_keys.values())

    problems = []
    built = {}
    for code in CODES:
        base = dict(k_more.get(BASE.get(code, code), {}))
        with open(os.path.join(DATA, code + '.json'), encoding='utf-8') as fh:
            data = json.load(fh)
        for k, v in data.items():
            if v.strip():
                base[k] = v
        for k in sorted(keys):
            v = (base.get(k) or '').strip()
            if not v:
                problems.append('%s: missing %r' % (code, k))
                continue
            if code not in ARABIC_SCRIPT and re.search(r'[\u0600-\u06FF]', v):
                problems.append('%s: Arabic letters in %r' % (code, v))
            if v == k and k not in SAME_OK and (code, k) not in SAME_OK_BY_LANG:
                problems.append('%s: still English %r' % (code, k))
            if placeholders(v) != placeholders(k):
                problems.append('%s: placeholders differ for %r -> %r'
                                % (code, k, v))
        built[code] = {k: base[k] for k in sorted(keys) if (base.get(k) or '').strip()}

    if problems:
        print('i18n data problems (%d):' % len(problems))
        for p in problems:
            print('  ' + p)
        if '--force' not in sys.argv:
            sys.exit(1)

    lines = ['// GENERATED by tool/gen_i18n_full.py - do not edit by hand.',
             '//',
             '// A complete translation for every language the app supports',
             '// properly. Looked up before kMore in i18n.dart, so these maps win.',
             '',
             'const Map<String, Map<String, String>> kFull =',
             '    <String, Map<String, String>>{']
    for code in CODES:
        lines.append("  '%s': <String, String>{" % code)
        for k in sorted(built[code]):
            lines.append('    %s: %s,' % (dart_str(k), dart_str(built[code][k])))
        lines.append('  },')
    lines.append('};')
    lines.append('')
    out_path = os.path.join(ROOT, 'lib', 'i18n_full.dart')
    with open(out_path, 'w', encoding='utf-8') as fh:
        fh.write('\n'.join(lines))
    print('wrote %s: %d languages x %d keys' % (out_path, len(CODES), len(keys)))


if __name__ == '__main__':
    main()
