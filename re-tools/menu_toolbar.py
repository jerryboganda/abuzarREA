"""Toolbar properties of a menu object, as recovered (recovered/objects) and as generated (ws_objects).

usage: python -I menu_toolbar.py <menu name> [ws_objects]
"""
import sys, os, json, glob, re

sys.stdout.reconfigure(encoding='utf-8')
name = sys.argv[1].lower()
ws = sys.argv[2] if len(sys.argv) > 2 else 'pbsrc2/ws_objects'
f = glob.glob(os.path.join('recovered', 'objects', '*', 'menu', name + '.json'))
if f:
    o = json.load(open(f[0], encoding='utf-8'))

    def walk(n, depth):
        vals = {fl['name']: fl['value'] for fl in n.get('fields', []) if fl['name'].startswith('toolbaritem') or fl['name'] in ('text', 'visible')}
        tb = {k: v for k, v in vals.items() if k.startswith('toolbaritem')}
        if tb:
            print('  ' * depth, n.get('name'), n.get('inherited'), vals)
        for c in n.get('controls', []) or []:
            walk(c, depth + 1)
    walk(o, 0)
else:
    print('no export for', name)
g = glob.glob(os.path.join(ws, '*', name + '.srm'))
if g:
    t = open(g[0], encoding='utf-8-sig').read()
    print('generated:', len(re.findall(r'toolbaritem', t)), 'toolbaritem lines;', len(re.findall(r'(?m)^type \w+ from', t)), 'items')
