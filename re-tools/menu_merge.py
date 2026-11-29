"""mergeoption of the first levels of a menu in the recovered export (0 file, 1 edit, 2 window, 3 help, 4 merge, 5 exclude).

usage: python -I menu_merge.py <menu name> [depth]
"""
import sys, os, json, glob

sys.stdout.reconfigure(encoding='utf-8')
name = sys.argv[1].lower()
depth = int(sys.argv[2]) if len(sys.argv) > 2 else 2
f = glob.glob(os.path.join('recovered', 'objects', '*', 'menu', name + '.json'))[0]
o = json.load(open(f, encoding='utf-8'))
NAMES = {0: 'file', 1: 'edit', 2: 'window', 3: 'help', 4: 'merge', 5: 'exclude'}


def walk(n, d):
    v = next((fl['value'] for fl in n.get('fields', []) if fl['name'] == 'mergeoption'), None)
    if d <= depth:
        print('  ' * d, n.get('name'), 'inherited' if n.get('inherited') else '', NAMES.get(v, v))
    for ch in n.get('controls', []) or []:
        walk(ch, d + 1)


walk(o, 0)
