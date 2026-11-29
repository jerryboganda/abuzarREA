"""Test the program under a database-scoped SQL login instead of sa (roadmap D1), on a TEST database copy only.

usage: python -I pb_restricted_login.py <run folder> <test database> [--login waseela_app]
       python -I pb_restricted_login.py --drop <test database> [--login waseela_app]    (removes the login and its users again)

Creates (or resets) a SQL login with a random password, makes it db_owner of <test database> only (no server rights),
writes the password into the settings file of the RUN FOLDER (mgmtcomp.pbd line 18, every character +128, as the
program stores it) and the login name into <run folder>\\dblogin.txt.  The password is kept in
<run folder>\\.restricted_login (not printed, not in any tracked file).  The real settings file of the shop and the
live database are not touched.  Refuses to run on a database whose name does not contain "test" or "parity".
"""
import sys, os, secrets, string, subprocess

INSTANCE = r'.\SQLEXPRESS2022'


def sql(db, text, variables=None):
    cmd = ['sqlcmd', '-S', INSTANCE, '-E', '-C', '-b', '-d', db, '-Q', text]
    r = subprocess.run(cmd, capture_output=True, text=True, encoding='utf-8', errors='replace')
    if r.returncode:
        raise SystemExit('sqlcmd failed: ' + (r.stdout + r.stderr)[:400].replace(variables or '\0', '***'))
    return r.stdout


def main(folder, db, login='waseela_app'):
    low = db.lower()
    if 'test' not in low and 'parity' not in low:
        raise SystemExit('refusing: only test copies')
    alphabet = string.ascii_letters + string.digits
    pw = ''.join(secrets.choice(alphabet) for _ in range(24))
    exists = sql('master', "set nocount on; select count(*) from sys.server_principals where name = '%s'" % login).split()[-1] != '0'
    if exists:
        sql('master', "alter login [%s] with password = '%s', check_policy = off" % (login, pw), pw)
    else:
        sql('master', "create login [%s] with password = '%s', check_policy = off, default_database = [%s]" % (login, pw, db), pw)
    sql(db, "if not exists (select 1 from sys.database_principals where name = '%s') create user [%s] for login [%s]; "
            "alter role db_owner add member [%s]" % (login, login, login, login))
    # the program numbers its sessions in a shared table of tempdb (tempdb.dbo.sysconns, created at first start by whoever
    # connects first): the login needs a tempdb user with DDL + read/write there.  tempdb is rebuilt at every restart of
    # SQL Server, so in production this needs a startup procedure (or the user in `model`); for the test it is repeated
    # by running this script again.
    sql('tempdb', "if not exists (select 1 from sys.database_principals where name = '%s') create user [%s] for login [%s]; "
                  "alter role db_ddladmin add member [%s]; alter role db_datareader add member [%s]; "
                  "alter role db_datawriter add member [%s]" % ((login,) * 6))
    p = os.path.join(folder, 'mgmtcomp.pbd')
    raw = open(p, 'rb').read()
    bom = raw.startswith(b'\xef\xbb\xbf')
    lines = raw.decode('utf-8-sig').split('\r\n')
    lines[17] = ''.join(chr(ord(c) + 128) for c in pw)
    open(p, 'wb').write((b'\xef\xbb\xbf' if bom else b'') + '\r\n'.join(lines).encode('utf-8'))
    open(os.path.join(folder, 'dblogin.txt'), 'w').write(login + '\n')
    open(os.path.join(folder, '.restricted_login'), 'w').write(login + '\n' + pw + '\n')
    print('login', login, 'is db_owner of', db, '+ DDL/read/write in tempdb only; run folder', folder, 'now connects with it')


def drop(db, login='waseela_app'):
    for d in (db, 'tempdb'):
        sql(d, "if exists (select 1 from sys.database_principals where name = '%s') drop user [%s]" % (login, login))
    sql('master', "if exists (select 1 from sys.server_principals where name = '%s') drop login [%s]" % (login, login))
    print('login', login, 'and its users removed')


if __name__ == '__main__':
    a = sys.argv[1:]
    if a and a[0] == '--drop':
        lg = a[a.index('--login') + 1] if '--login' in a else 'waseela_app'
        drop(a[1], lg)
        sys.exit(0)
    login = 'waseela_app'
    if '--login' in a:
        login = a[a.index('--login') + 1]
        del a[a.index('--login'):a.index('--login') + 2]
    main(a[0], a[1], login)
