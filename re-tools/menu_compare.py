"""Compare the menus recorded by run_menuwalk.ps1 -Record for two programs (classic and rebuilt).

usage: python -I menu_compare.py <dir old> <dir new> [--show N]
Per menu item opened: top-level order, the set of items (by path), their order and grayed state.
"""
import sys, os, glob, collections

sys.stdout.reconfigure(encoding='utf-8')


def load(path):
    rows = []
    for line in open(path, encoding='utf-8-sig', errors='replace').read().splitlines():
        if line.strip():
            p = line.split('\t')
            rows.append((p[0].strip(), p[1] if len(p) > 1 else ''))
    return rows


def tops(rows):
    return list(dict.fromkeys(r[0].split('/')[0] for r in rows))


def main(old, new, show=8):
    names = sorted(set(os.listdir(old)) & set(os.listdir(new)))
    stats = collections.Counter()
    top_patterns = collections.Counter()
    only_old, only_new = collections.Counter(), collections.Counter()
    examples = []
    for n in names:
        a, b = load(os.path.join(old, n)), load(os.path.join(new, n))
        stats['compared'] += 1
        sa, sb = [r[0] for r in a], [r[0] for r in b]
        same_top = tops(a) == tops(b)
        stats['same top order' if same_top else 'different top order'] += 1
        if not same_top:
            top_patterns[(' | '.join(tops(a)), ' | '.join(tops(b)))] += 1
        missing = [x for x in sa if x not in set(sb)]
        extra = [x for x in sb if x not in set(sa)]
        for x in missing:
            only_old[x] += 1
        for x in extra:
            only_new[x] += 1
        if a == b:
            stats['identical'] += 1
        elif not missing and not extra:
            stats['same items, different order or state'] += 1
        else:
            stats['items differ'] += 1
        if (missing or extra) and len(examples) < show:
            examples.append((n, missing[:8], extra[:8]))
    print(dict(stats))
    for (x, y), c in top_patterns.most_common(12):
        print(f'\n{c} x\n  old: {x}\n  new: {y}')
    print('\nitems only in the classic program:', only_old.most_common(30))
    print('\nitems only in the rebuilt program:', only_new.most_common(30))
    for e in examples:
        print(e)


if __name__ == '__main__':
    a = sys.argv[1:]
    show = 8
    if '--show' in a:
        show = int(a[a.index('--show') + 1])
        del a[a.index('--show'):a.index('--show') + 2]
    main(a[0], a[1], show)
