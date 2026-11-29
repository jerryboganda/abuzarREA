"""Compare the window layouts recorded by run_menuwalk.ps1 -Layout for two programs (classic and rebuilt).

usage: python -I layout_compare.py <dir old> <dir new> [--show N] [--tolerance PIXELS]
Windows are matched in the order they are listed, by depth, class (without version digits) and caption.  Reported per
kind: windows only one program has, size differences, visibility and style bits.  Top-level positions are ignored
(Windows places them).
"""
import sys, os, re, difflib, collections

sys.stdout.reconfigure(encoding='utf-8')

# window style bits worth reporting
BITS = {0x10000000: 'visible', 0x08000000: 'disabled', 0x00C00000: 'caption', 0x00080000: 'sysmenu (control box)',
        0x00040000: 'thickframe (resizable)', 0x00020000: 'minbox/group', 0x00010000: 'maxbox/tabstop',
        0x00200000: 'vscroll', 0x00100000: 'hscroll', 0x00800000: 'border'}


def norm(cls):
    c = re.sub(r'[_]?\d+.*$', '', cls)
    return {'FNWNS': 'FNWND', 'FNWNDS': 'FNWND'}.get(c, c)


def load(path):
    rows, hidden = [], None
    for line in open(path, encoding='utf-8-sig', errors='replace').read().splitlines():
        f = line.split('\t')
        if len(f) < 9:
            continue
        depth, cls, text = int(f[0]), norm(f[1]), f[2].strip()
        if hidden is not None and depth > hidden:
            continue
        hidden = None
        if not int(f[7], 16) & 0x10000000:      # a hidden window and everything in it cannot be seen
            hidden = depth
            continue
        x, y, w, h = (int(v) for v in f[3:7])
        if depth == 0 or re.search(r'\d\d[/:]\d\d', text):
            text = re.sub(r'\d\d/\d\d/\d\d(\d\d)?( \d\d:\d\d(:\d\d)?)?', '<date>', text)
        rows.append(dict(depth=depth, cls=cls, text=text, x=x, y=y, w=w, h=h, style=int(f[7], 16)))
    return rows


def key(r):
    return (r['depth'], r['cls'], r['text'])


def frame_offsets(a, b, sm):
    """{index of a top-level window in a: (dx, dy)}: the shift its direct children have in common (the border of a
    window is wider or narrower under the newer runtime; what is inside stays where it was on the screen)"""
    found, top = collections.defaultdict(list), None
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag != 'equal':
            continue
        for k, (r, s) in enumerate(zip(a[i1:i2], b[j1:j2])):
            if not r['depth']:
                top = i1 + k
            elif r['depth'] == 1:
                found[top].append((s['x'] - r['x'], s['y'] - r['y']))
    return {t: collections.Counter(v).most_common(1)[0][0] for t, v in found.items()}


def main(old, new, show=6, tol=3):
    names = sorted(set(os.listdir(old)) & set(os.listdir(new)))
    stats = collections.Counter()
    kinds = collections.Counter()
    where = collections.defaultdict(list)

    def note(kind, name, detail):
        kinds[kind] += 1
        if name not in [w[0] for w in where[kind]] and len(where[kind]) < show:
            where[kind].append((name, detail))

    for n in names:
        a, b = load(os.path.join(old, n)), load(os.path.join(new, n))
        stats['compared'] += 1
        before = sum(kinds.values())
        sm = difflib.SequenceMatcher(None, [key(r) for r in a], [key(r) for r in b], autojunk=False)
        frame = frame_offsets(a, b, sm)
        top = None
        for tag, i1, i2, j1, j2 in sm.get_opcodes():
            if tag != 'equal':
                for r in a[i1:i2]:
                    note('only classic: %s' % r['cls'], n, (r['depth'], r['text'], r['w'], r['h']))
                for r in b[j1:j2]:
                    note('only rebuilt: %s' % r['cls'], n, (r['depth'], r['text'], r['w'], r['h']))
                continue
            for k, (r, s) in enumerate(zip(a[i1:i2], b[j1:j2])):
                if not r['depth']:
                    top = i1 + k
                dx, dy = frame.get(top, (0, 0))
                grow = (2 * dx, 2 * dy) if not r['depth'] else (0, 0)       # a wider window border on both sides
                if r['depth'] != 1:
                    dx = dy = 0
                if abs(s['w'] - r['w'] - grow[0]) > tol and abs(s['w'] - r['w']) > tol or                         abs(s['h'] - r['h'] - grow[1]) > tol and abs(s['h'] - r['h']) > tol:
                    note('size: %s depth %d' % (r['cls'], r['depth']), n, (r['text'], (r['w'], r['h']), (s['w'], s['h'])))
                elif r['depth'] and (abs(r['x'] + dx - s['x']) > tol or abs(r['y'] + dy - s['y']) > tol):
                    note('position: %s' % r['cls'], n, (r['text'], (r['x'], r['y']), (s['x'], s['y'])))
                diff = r['style'] ^ s['style']
                for bit, label in BITS.items():
                    if diff & bit:
                        note('style %s: %s %s' % (label, r['cls'], 'only classic' if r['style'] & bit else 'only rebuilt'),
                             n, (r['depth'], r['text'], '%08X' % r['style'], '%08X' % s['style']))
        stats['identical' if sum(kinds.values()) == before else 'different'] += 1
    print(dict(stats))
    for k, c in kinds.most_common(60):
        print(f'\n{c} x {k}')
        for w in where[k][:show]:
            print('    ', w)


if __name__ == '__main__':
    a = sys.argv[1:]
    opts = {}
    for flag, name in (('--show', 'show'), ('--tolerance', 'tol')):
        if flag in a:
            i = a.index(flag)
            opts[name] = int(a[i + 1])
            del a[i:i + 2]
    main(a[0], a[1], **opts)
