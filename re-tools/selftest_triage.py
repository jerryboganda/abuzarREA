"""Sorts the ERROR lines of a self-test log: windows whose start-up reads a parameter (message.*parm, or a structure
copied from it) are set apart; the others are printed with the failing source line.

usage: python -I selftest_triage.py <selftest.log> <ws_objects>
"""
import sys, os, re, glob, collections

sys.stdout.reconfigure(encoding='utf-8')


def main(log, ws):
    files = {os.path.basename(f)[:-4]: f for f in glob.glob(os.path.join(ws, '*', '*.sr[wu]'))}
    errors = {}
    for line in open(log, encoding='utf-8', errors='replace'):
        m = re.match(r'^\S+ (ERROR|STOPPED) \d+ (\S+) \| (.*)', line.rstrip())
        if m and m.group(2) != 'driver':
            errors[m.group(2)] = (m.group(1), m.group(3))
    param, other = [], []
    for name, (kind, text) in errors.items():
        src = open(files[name], encoding='utf-8-sig', errors='replace').read() if name in files else ''
        start = '\n'.join(re.findall(r'(?ms)^event (?:open|ue_postopen|ue_postopen_new|pfc_postopen)\b.*?^end event', src))
        if re.search(r'message\.(powerobjectparm|doubleparm|stringparm)', start, re.I) and 'Null object' in text \
                or 'in open event' in text and re.search(r'message\.\w+parm', start, re.I):
            param.append((name, text))
            continue
        # the failing line
        m = re.search(r'at line (\d+) in (?:function )?(\w+)(?: event)? (?:event )?of object (\w+)', text)
        where = ''
        if m:
            line, routine, obj = int(m.group(1)), m.group(2), m.group(3)
            f = files.get(obj) or files.get(name)
            if f:
                s = open(f, encoding='utf-8-sig', errors='replace').read().split('\r\n')
                for i, x in enumerate(s):
                    if re.match(r'^(event %s\b|public (function|subroutine) .*\b%s \()' % (routine, routine), x) and x.rstrip().endswith(')') is False or \
                            re.match(r'^event %s[;( ]' % routine, x) or re.match(r'^public (?:function \w+|subroutine) %s \(.*\);' % routine, x):
                        where = s[i + line - 1].strip() if i + line - 1 < len(s) else '?'
                        break
        other.append((name, kind, text[:150], where[:160]))
    print('errors', len(errors), '| start-up reads a parameter:', len(param), '| other:', len(other))
    for o in sorted(other, key=lambda x: x[2]):
        print(' ', o[0], '|', o[1], '|', o[2])
        print('      >', o[3])


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
