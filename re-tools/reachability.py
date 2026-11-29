"""Which objects can the program reach?  Static reachability from the application object over the generated source.

usage: python -I reachability.py <ws_objects> <out json> [root ...]

An object refers to another when its text contains the other's name as a word (windows, user objects, menus, functions,
structures, DataWindow objects; string literals count: open(w, "name"), dataobject = "d_x").  Roots: the application
object (default).  Output: reachable / unreachable per kind, and for the unreachable ones whether anything reachable...
(by construction nothing).  Dynamic names built from pieces are not seen: treat the unreachable list as candidates.
"""
import sys, os, re, json, glob, collections

sys.stdout.reconfigure(encoding='utf-8')
KIND = {'.sra': 'application', '.srw': 'window', '.sru': 'userobject', '.srm': 'menu', '.srf': 'function', '.srs': 'structure',
        '.srd': 'datawindow', '.srp': 'pipeline', '.srq': 'query'}


def main(ws, out, roots):
    objs = {}
    for f in glob.glob(os.path.join(ws, '*', '*')):
        name, ext = os.path.splitext(os.path.basename(f))
        if ext in KIND:
            objs[name.lower()] = (KIND[ext], f)
    word = re.compile(r'[A-Za-z_][A-Za-z_0-9]*')
    graph = {}
    for name, (kind, f) in objs.items():
        text = open(f, encoding='utf-8-sig', errors='replace').read()
        if kind == 'datawindow':
            # a DataWindow refers to others only by nested reports / child dropdowns; keep it cheap
            toks = set(w.lower() for w in word.findall(text) if w.lower().startswith('d_') or w.lower().startswith('ddd_'))
        else:
            toks = set(w.lower() for w in word.findall(text))
        graph[name] = {t for t in toks if t in objs and t != name}
    roots = [r.lower() for r in roots] or [n for n, (k, _) in objs.items() if k == 'application']
    seen, stack = set(roots), list(roots)
    while stack:
        n = stack.pop()
        for m in graph.get(n, ()):
            if m not in seen:
                seen.add(m)
                stack.append(m)
    res = collections.defaultdict(lambda: {'reachable': 0, 'unreachable': []})
    for n, (k, f) in objs.items():
        if n in seen:
            res[k]['reachable'] += 1
        else:
            res[k]['unreachable'].append(n)
    summary = {k: {'reachable': v['reachable'], 'unreachable': len(v['unreachable'])} for k, v in res.items()}
    print(summary)
    json.dump({'roots': roots, 'summary': summary, 'unreachable': {k: sorted(v['unreachable']) for k, v in res.items()}},
              open(out, 'w', encoding='utf-8'), indent=1)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], sys.argv[3:])
