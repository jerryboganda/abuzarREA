"""Put back the settings a descendant window changes TO ZERO (`x = 0`, `controlmenu = false`, `taborder = 0`).

usage: python -I restore_zero_overrides.py <raw export (recovered/objects6_raw)> <processed export (recovered/objects)>

diff_inherited.py dropped zero / false values of a descendant, although the raw table of a descendant repeats all
inherited values: a zero that differs from a non-zero ancestor is a setting of the descendant.  Confirmed against the
original program (re-tools/layout_compare.py): w_purchase shows no control box (`controlmenu = false`), and the detail
grids of the entry screens are drawn at `x = 0`, not at the ancestor's `x = 22`.  A zero is restored only where the
direct ancestor's same node holds a non-zero value; at window level only the frame settings are touched.
"""
import sys, os, json, glob, collections

FRAME = ('titlebar', 'controlmenu', 'minbox', 'maxbox', 'resizable', 'toolbarvisible', 'toolbaralignment', 'title')
ZERO = (0, False, None, '', 0.0)
SETTING = ('0xbc', '0xba', '0xbe')
JUNK = {'object'}                          # a handle of the running object, not a setting


def load(root):
    out = {}
    for f in glob.glob(os.path.join(root, '*', '*', '*.json')):
        try:
            d = json.load(open(f, encoding='utf-8-sig'))
        except Exception:
            continue
        if d.get('name'):
            out[d['name'].lower()] = (f, d)
    return out


def key(node):
    return (node.get('field') or node.get('name') or '').lower()


def child(node, k):
    for c in node.get('controls', []):
        if key(c) == k:
            return c
    return None


def lost(node, anc, allowed=None):
    above = {x['name']: x.get('value') for x in anc.get('fields', [])}
    return [x for x in node.get('fields', []) if x.get('attr') in SETTING and x['name'] not in JUNK
            and (allowed is None or x['name'] in allowed) and x.get('value') in ZERO and x.get('value') is not None
            and above.get(x['name']) not in ZERO]


def main(raw_root, cur_root):
    raw, cur = load(raw_root), load(cur_root)
    added = collections.Counter()
    for name, (f, d) in raw.items():
        if os.path.basename(os.path.dirname(f)) not in ('window', 'userobject') or name not in cur:
            continue
        anc = raw.get((d.get('ancestor') or '').lower())
        path, obj = cur[name]
        changed = False

        def target(chain):
            """the processed node for a chain of raw nodes, created (as an inherited override) where it was dropped"""
            at = obj
            for node in chain:
                nxt = child(at, key(node))
                if nxt is None:
                    nxt = {k: v for k, v in node.items() if k not in ('fields', 'controls')}
                    nxt.update(fields=[], controls=[], inherited=True)
                    at.setdefault('controls', []).append(nxt)
                    added['nodes created'] += 1
                at = nxt
            return at

        def visit(node, above, chain):
            nonlocal changed
            new = lost(node, above, FRAME if not chain else None)
            if new and (not chain or node.get('inherited')):
                at = target(chain)
                have = {x['name'] for x in at.get('fields', [])}
                new = [x for x in new if x['name'] not in have]
                if new:
                    at['fields'] = at.get('fields', []) + new
                    added.update(x['name'] for x in new)
                    changed = True
            for c in node.get('controls', []):
                a = child(above, key(c))
                if a is not None:
                    visit(c, a, chain + [c])

        if anc:
            visit(d, anc[1], [])

        def declared(node, chain):
            """a control declared here and made of a user object: the export leaves out its zeros, so a property the user
            object sets and the control does not list is zero here (`dw_list`: `taborder = 0` under u_dwstandard's 1)"""
            nonlocal changed
            cls = (node.get('ancestor') or '').lower()
            if chain and not node.get('inherited') and cls in raw:
                listed = {x['name'] for x in node.get('fields', [])}
                new = [dict(x, value=type(x['value'])()) for x in raw[cls][1].get('fields', []) if x.get('attr') in SETTING
                       and x['name'] not in JUNK and x['name'] not in listed and x.get('value') not in ZERO
                       and isinstance(x.get('value'), (bool, int, str))]
                if new:
                    at = target(chain)
                    have = {x['name'] for x in at.get('fields', [])}
                    new = [x for x in new if x['name'] not in have]
                    if new:
                        at['fields'] = at.get('fields', []) + new
                        added.update(x['name'] for x in new)
                        changed = True
            for c in node.get('controls', []):
                declared(c, chain + [c])

        declared(d, [])
        if changed:
            json.dump(obj, open(path, 'w', encoding='utf-8', newline='\n'), separators=(',', ':'), ensure_ascii=False)
            added['objects changed'] += 1
    print(dict(added))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
