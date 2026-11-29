"""Does the generated source set every property the compiled original holds?

usage: python -I source_audit.py <raw export (recovered/objects6_raw)> <generated source (pbsrc2/ws_objects)>
                                 [--show N] [--only PROPERTY]

The raw table of a class repeats every value, inherited ones included, so it is the effective value of the property.
The effective value of the source is worked out the way PowerBuilder builds the object: the user object a control is
made of, then the same control in the ancestor chain, then the block of the object itself.  Reported per property:
`missing` (the original holds a non-zero value, no source sets it) and `differs`.  Menus are left out (their
properties are statements of the create scripts).
"""
import sys, os, re, json, glob, collections

sys.stdout.reconfigure(encoding='utf-8', errors='replace')
BLOCK = re.compile(r'^(?:global )?type (\w+) from ([\w`]+)(?: within (\w+))?(?: autoinstantiate)?\s*$')
PROP = re.compile(r'^(?!event |end |on )([a-z_]+) ([a-z_0-9]+)(\[\])? = (.*)$')
ZERO = (0, False, None, '', 0.0)
JUNK = {'object'}


def unquote(s):
    out, i = [], 1
    esc = {'r': '\r', 'n': '\n', 't': '\t', '"': '"', "'": "'", '~': '~'}
    while i < len(s) - 1:
        c = s[i]
        if c == '~':
            n = s[i + 1]
            if n in esc:
                out.append(esc[n]); i += 2; continue
            if n.isdigit():
                out.append(chr(int(s[i + 1:i + 4]))); i += 4; continue
            if n == 'h':
                out.append(chr(int(s[i + 2:i + 4], 16))); i += 4; continue
        out.append(c); i += 1
    return ''.join(out)


def value(text):
    text = text.strip()
    if text.startswith('{'):
        return [value(m) for m in re.findall(r'"(?:~.|[^"~])*"|-?\d+', text)]
    if text.startswith('"'):
        return unquote(text)
    if text in ('true', 'false'):
        return text == 'true'
    if re.fullmatch(r'-?\d+', text):
        return int(text)
    try:
        return float(text)
    except ValueError:
        return text


def parse(path):
    """(top name, ancestor, {path of names: (from, {property: value})})"""
    text = open(path, encoding='utf-8-sig', errors='replace').read()
    blocks, parents, top, anc = {}, {}, None, None
    forward, current = False, None
    for line in text.split('\n'):
        line = line.rstrip('\r')
        if line == 'forward':
            forward = True
        elif line == 'end forward':
            forward = False
        if forward:
            continue
        m = BLOCK.match(line)
        if m:
            name, base, within = m.group(1).lower(), m.group(2).lower(), (m.group(3) or '').lower()
            if line.startswith('global '):
                if base == 'structure':
                    continue
                top, anc, p = name, base, ()
            else:
                if top is None or base == 'structure':
                    continue
                p = parents.get(within, ()) + (name,)
            parents[name] = p
            current = p
            blocks[p] = (base, {})
            continue
        if line == 'end type':
            current = None
        elif current is not None:
            q = PROP.match(line)
            if q:
                blocks[current][1][q.group(2)] = value(q.group(4))
    return top, anc, blocks


def main(raw_root, src_root, show=5, only=None):
    names = json.load(open(os.path.join(os.path.dirname(os.path.abspath(raw_root)), 'pcode_names', 'enums_all.json'), encoding='utf-8'))
    src = {}
    for f in glob.glob(os.path.join(src_root, '*', '*.sr[wu]')):
        top, anc, blocks = parse(f)
        if top:
            src[top] = (anc, blocks)
    memo = {}

    def effective(obj, path, depth=0):
        key = (obj, path)
        if key not in memo:
            memo[key] = {}
            if obj in src and depth < 40:
                anc, blocks = src[obj]
                res = {}
                # the user object this control (or one of the controls around it) is made of
                for i in range(len(path), 0, -1):
                    b = blocks.get(path[:i])
                    if b and '`' not in b[0] and b[0] in src:
                        res.update(effective(b[0], path[i:], depth + 1))
                        break
                res.update(effective(anc, path, depth + 1))
                if path in blocks:
                    base = blocks[path][0]
                    if path and '`' in base:
                        o, n = base.split('`', 1)
                        if o in src:
                            for p in src[o][1]:
                                if p and p[-1] == n:
                                    res.update(effective(o, p, depth + 1))
                    res.update(blocks[path][1])
                memo[key] = res
        return memo[key]

    def same(t, raw, got):
        if isinstance(raw, list):
            return isinstance(got, list) and [str(a) for a in raw] == [str(a) for a in got]
        if t in names and isinstance(got, str) and got.endswith('!'):
            return (names[t].get(str(raw)) or '').lower() + '!' == got.lower()
        if isinstance(raw, bool) or isinstance(got, bool):
            return bool(raw) == bool(got)
        if isinstance(raw, (int, float)) and isinstance(got, (int, float)):
            return abs(raw - got) < 1e-6 or (raw - got) % (1 << 32) == 0
        return str(raw) == str(got)

    count, examples = collections.Counter(), collections.defaultdict(list)
    checked = 0
    for f in sorted(glob.glob(os.path.join(raw_root, '*', '*', '*.json'))):
        if os.path.basename(os.path.dirname(f)) not in ('window', 'userobject'):
            continue
        try:
            d = json.load(open(f, encoding='utf-8-sig'))
        except Exception:
            continue
        obj = (d.get('name') or '').lower()
        if obj not in src:
            continue

        def visit(node, path):
            nonlocal checked
            have = effective(obj, path)
            for x in node.get('fields', []):
                name, t, v = x['name'].lower(), x.get('type'), x.get('value')
                if x.get('attr') not in ('0xbc', '0xbe') or name in JUNK or (only and name != only):
                    continue
                if isinstance(v, str) and any(not c.isprintable() and c not in '\t\r\n' for c in v):
                    continue                                    # a pointer (array without decoded values)
                if t not in names and t not in ('string', 'boolean', 'integer', 'long', 'real', 'double', 'decimal',
                                                'unsignedinteger', 'unsignedlong', 'character'):
                    continue                                    # object references
                checked += 1
                if name not in have:
                    if v in ZERO or (t in names and str(v) not in names[t]):
                        continue
                    kind = 'missing'
                elif same(t, v, have[name]):
                    continue
                else:
                    kind = 'differs'
                count[(kind, name)] += 1
                if len(examples[(kind, name)]) < show:
                    examples[(kind, name)].append((obj, '.'.join(path), str(v)[:50], str(have.get(name))[:50]))
            for c in node.get('controls', []):
                k = (c.get('field') or c.get('name') or '').lower()
                if k:
                    visit(c, path + (k,))

        visit(d, ())
    print('properties checked', checked, '| not as in the original', sum(count.values()))
    for k, n in count.most_common():
        print('\n%d x %s %s' % (n, k[0], k[1]))
        for e in examples[k]:
            print('     ', e)


if __name__ == '__main__':
    a = sys.argv[1:]
    opts = {}
    for flag, name, cast in (('--show', 'show', int), ('--only', 'only', str)):
        if flag in a:
            i = a.index(flag)
            opts[name] = cast(a[i + 1])
            del a[i:i + 2]
    main(a[0], a[1], **opts)
