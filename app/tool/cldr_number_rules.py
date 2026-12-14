# Makes lib/src/natural/number_rules.dart from CLDR's number spelling rules
# (RBNF), so the natural voices can say numbers written in digits (ST-29 D2).
#
# Usage: python -I tool/cldr_number_rules.py <folder with CLDR rbnf/*.xml>
# The files come from https://github.com/unicode-org/cldr, common/rbnf/.
# Only %spellout-numbering and the rule sets it uses are kept.
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

sys.stdout.reconfigure(encoding='utf-8')

LANGS = ['bn', 'kn', 'ml', 'mr', 'pa', 'ta', 'te']
KEEP_FROM = '%spellout-numbering'


def rule_sets(text):
    """Rule set name -> its lines, in order."""
    sets = {}
    name = None
    for line in text.splitlines():
        line = line.strip()
        if not line:
            continue
        m = re.fullmatch(r'(%%?[\w-]+):', line)
        if m:
            name = m.group(1)
            sets[name] = []
        elif name:
            sets[name].append(line)
    return sets


def used(sets, start):
    """The rule sets [start] needs, itself first."""
    out = []
    todo = [start]
    while todo:
        n = todo.pop(0)
        if n in out:
            continue
        out.append(n)
        for line in sets[n]:
            for ref in re.findall(r'(%%?[\w-]+)', line.split(':', 1)[1]):
                if ref in sets and ref not in out:
                    todo.append(ref)
    return out


def main():
    src = Path(sys.argv[1])
    out = [
        '// Number spelling rules from CLDR (RBNF), for the natural voices',
        '// (ST-29 D2). Made by tool/cldr_number_rules.py; do not edit.',
        '//',
        '// Copyright © 2001-2026 Unicode, Inc. CLDR data is used under the',
        '// Unicode License v3 (assets/licenses/Unicode-CLDR.txt).',
        '',
        '/// Language code -> the rules of %spellout-numbering and the rule',
        '/// sets it uses.',
        'const numberRules = <String, String>{',
    ]
    for lang in LANGS:
        root = ET.parse(src / f'{lang}.xml').getroot()
        text = root.find('.//rbnfRules').text
        sets = rule_sets(text)
        names = used(sets, KEEP_FROM)
        body = []
        for n in names:
            body.append(f'{n}:')
            body.extend(sets[n])
        joined = '\n'.join(body)
        assert "'''" not in joined
        out.append(f"  '{lang}': r'''\n{joined}\n''',")
        print(lang, len(names), 'rule sets:', ' '.join(names))
    out.append('};')
    dest = Path(__file__).parent.parent / 'lib/src/natural/number_rules.dart'
    dest.write_text('\n'.join(out) + '\n', encoding='utf-8')


main()
