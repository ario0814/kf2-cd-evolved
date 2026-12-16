"""Export the strings a language is missing, and merge translations back in.

  python -I -X utf8 tools/loc_missing.py export <LANG> <out.json> [--ref <LANG>]
  python -I -X utf8 tools/loc_missing.py import <LANG> <in.json> [--prune]

export writes, for every package, the INT lines of each key the language does
not have (and, with --ref, the same key in a reference language, e.g. CHT when
translating CHN).  A translator replaces the text inside the quotes of "lines"
and keeps everything else.

import puts the translated lines into the language's files in INT order
(creating the file or the section when needed), keeping the files UTF-16LE
with BOM and their line endings.  --prune also removes keys INT no longer has.

Keys are compared as section|key, case-insensitive, without [n] indexes, the
same way tools/Check-Localization.ps1 does.
"""
import json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOC = os.path.join(ROOT, 'Localization')
PACKAGES = ['CDEvolved', 'CDEvolvedContent', 'CDEvolvedWeb']


def find_file(lang, pkg):
    d = os.path.join(LOC, lang)
    if os.path.isdir(d):
        for f in os.listdir(d):
            if os.path.splitext(f)[0].lower() == pkg.lower():
                return os.path.join(d, f)
    return None


def read(path):
    raw = open(path, 'rb').read()
    # language files are UTF-16LE with BOM; INT ones may be plain ASCII
    t = raw.decode('utf-16') if raw[:2] == b'\xff\xfe' else raw.decode('utf-8-sig')
    nl = '\r\n' if t.count('\r\n') > t.count('\n') / 2 else '\n'
    return t.split(nl), nl


def write(path, lines, nl):
    open(path, 'wb').write(nl.join(lines).encode('utf-16'))


def key_of(line):
    s = line.strip()
    if not s or s.startswith(';') or s.startswith('['):
        return None
    m = re.match(r'^([^=\s]+)\s*=', s)
    if not m:
        return None
    return re.sub(r'\[\d+\]$', '', m.group(1)).lower()


def parse(lines):
    """[(section, [(key, [line indexes])])] in file order"""
    out, sec, keys = [], None, None
    for i, l in enumerate(lines):
        s = l.strip()
        m = re.match(r'^\[(.+)\]$', s)
        if m:
            sec = m.group(1).strip()
            keys = []
            out.append((sec, keys))
            continue
        k = key_of(l)
        if k is None or keys is None:
            continue
        if keys and keys[-1][0] == k:
            keys[-1][1].append(i)
        else:
            found = [x for x in keys if x[0] == k]
            if found:
                found[0][1].append(i)
            else:
                keys.append((k, [i]))
    return out


def index(parsed):
    return {(s.lower(), k) for s, ks in parsed for k, _ in ks}


def export(lang, out, ref=None):
    items = []
    for pkg in PACKAGES:
        ip = find_file('INT', pkg)
        if not ip:
            continue
        il, _ = read(ip)
        ipar = parse(il)
        lp = find_file(lang, pkg)
        have = index(parse(read(lp)[0])) if lp else set()
        rl = rpar = None
        rp = find_file(ref, pkg) if ref else None
        if rp:
            rl, _ = read(rp)
            rpar = {(s.lower(), k): idx for s, ks in parse(rl) for k, idx in ks}
        for sec, ks in ipar:
            for k, idx in ks:
                if (sec.lower(), k) in have:
                    continue
                it = {'package': pkg, 'section': sec, 'key': k, 'lines': [il[i].strip() for i in idx]}
                if rpar is not None and (sec.lower(), k) in rpar:
                    it['ref'] = [rl[i].strip() for i in rpar[(sec.lower(), k)]]
                items.append(it)
    json.dump(items, open(out, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print(f'{lang}: {len(items)} missing keys -> {out}')


def ext_for(lang):
    for pkg in PACKAGES:
        p = find_file(lang, pkg)
        if p:
            return os.path.splitext(p)[1]
    return '.' + lang.lower()


def do_import(lang, src, prune=False):
    items = json.load(open(src, encoding='utf-8'))
    by_pkg = {}
    for it in items:
        by_pkg.setdefault(it['package'], []).append(it)
    for pkg in PACKAGES:
        todo = by_pkg.get(pkg, [])
        if not todo and not prune:
            continue
        ip = find_file('INT', pkg)
        il, _ = read(ip)
        ipar = parse(il)
        int_keys = index(ipar)
        lp = find_file(lang, pkg)
        if lp:
            lines, nl = read(lp)
        else:
            lp = os.path.join(LOC, lang, pkg + ext_for(lang))
            lines, nl = [], read(ip)[1]
        if prune:
            par = parse(lines)
            drop = set()
            for sec, ks in par:
                for k, idx in ks:
                    if (sec.lower(), k) not in int_keys:
                        drop.update(idx)
            if drop:
                print(f'{lang} {pkg}: pruned {len(drop)} lines')
                lines = [l for i, l in enumerate(lines) if i not in drop]
        want = {(it['section'].lower(), it['key'].lower()): it for it in todo}
        added = 0
        for sec, ks in ipar:
            sl = sec.lower()
            for n, (k, _) in enumerate(ks):
                it = want.get((sl, k))
                if not it:
                    continue
                par = parse(lines)
                secs = [x for x in par if x[0].lower() == sl]
                if not secs:
                    while lines and lines[-1].strip() == '':
                        lines.pop()
                    lines += ['', '[' + sec + ']'] + it['lines'] + ['']
                    added += 1
                    continue
                have = dict(secs[0][1])
                if k in have:
                    continue
                # after the nearest earlier INT key that the section has, else after the header
                pos = None
                for pk, _ in reversed(ks[:n]):
                    if pk in have:
                        pos = max(have[pk]) + 1
                        break
                if pos is None:
                    hdr = next(i for i, l in enumerate(lines) if l.strip().lower() == '[' + sl + ']')
                    pos = hdr + 1
                lines[pos:pos] = it['lines']
                added += 1
        if added or prune:
            if lines and lines[-1] != '':
                lines.append('')
            write(lp, lines, nl)
            print(f'{lang} {pkg}: added {added} keys -> {os.path.relpath(lp, ROOT)}')


if __name__ == '__main__':
    a = sys.argv[1:]
    if len(a) >= 3 and a[0] == 'export':
        export(a[1], a[2], a[a.index('--ref') + 1] if '--ref' in a else None)
    elif len(a) >= 3 and a[0] == 'import':
        do_import(a[1], a[2], '--prune' in a)
    else:
        print(__doc__)
        sys.exit(1)
