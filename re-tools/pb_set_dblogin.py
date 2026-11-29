"""Point a program folder at a database login other than sa (run by the owner, after 15_least_privilege_login.sql).

usage: python -I pb_set_dblogin.py <program folder> <login>

Asks for the login's password (not echoed, not stored elsewhere), writes it to line 18 of the settings file
mgmtcomp.pbd the way the program stores it (every character + 128) and writes the login name to dblogin.txt.  The old
settings file is kept as mgmtcomp.pbd.before-dblogin: to undo, copy it back and delete dblogin.txt.
"""
import getpass
import os
import shutil
import sys


def main(folder, login):
    p = os.path.join(folder, 'mgmtcomp.pbd')
    raw = open(p, 'rb').read()
    bom = raw.startswith(b'\xef\xbb\xbf')
    lines = raw.decode('utf-8-sig').split('\r\n')
    if len(lines) < 18:
        raise SystemExit('mgmtcomp.pbd has %d lines; line 18 should hold the password: nothing changed' % len(lines))
    password = getpass.getpass('Password of %s: ' % login)
    if not password or password != getpass.getpass('Again: '):
        raise SystemExit('empty or different: nothing changed')
    if any(ord(c) < 32 or ord(c) > 126 for c in password):
        raise SystemExit('use printable ASCII characters only: nothing changed')
    saved = p + '.before-dblogin'
    if not os.path.exists(saved):
        shutil.copy2(p, saved)
    lines[17] = ''.join(chr(ord(c) + 128) for c in password)
    with open(p, 'wb') as f:
        f.write((b'\xef\xbb\xbf' if bom else b'') + '\r\n'.join(lines).encode('utf-8'))
    with open(os.path.join(folder, 'dblogin.txt'), 'w') as f:
        f.write(login + '\n')
    print('done: the program in', folder, 'now logs on to the database as', login)


if __name__ == '__main__':
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    main(sys.argv[1], sys.argv[2])
