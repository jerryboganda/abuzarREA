"""Property names of a menu object in the recovered export, with how often each occurs, and whether the generated source writes it.

usage: python -I menu_fields.py <menu name> [ws_objects]
"""
import sys, os, json, glob, re, collections

sys.stdout.reconfigure(encoding='utf-8')
name = sys.argv[1].lower()
ws = sys.argv[2] if len(sys.argv) > 2 else 'pbsrc2/ws_objects'
f = glob.glob(os.path.join('recovered', 'objects', '*', 'menu', name + '.json'))[0]
o = json.load(open(f, encoding='utf-8'))
c = collections.Counter()
ex = {}


def walk(n):
    for fl in n.get('fields', []):
        c[fl['name']] += 1
        ex.setdefault(fl['name'], fl['value'])
    for ch in n.get('controls', []) or []:
        walk(ch)


walk(o)
g = glob.glob(os.path.join(ws, '*', name + '.srm'))
t = open(g[0], encoding='utf-8-sig').read().lower() if g else ''
for k, v in sorted(c.items()):
    print('%-26s %4d  e.g. %-22r in generated source: %d' % (k, v, ex[k], len(re.findall(r'\b' + re.escape(k) + r'\b', t))))
