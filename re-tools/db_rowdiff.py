"""Which columns differ in the rows two database copies do not share (after db_compare.sql).

usage: python -I db_rowdiff.py <db A> <db B> <table> [<table> ...]
Prints, per table, the rows only in A and only in B (via sqlcmd, -s tab) and the columns whose values differ.
"""
import sys, subprocess

sys.stdout.reconfigure(encoding='utf-8')


def q(db, sql):
    r = subprocess.run(['sqlcmd', '-S', r'.\SQLEXPRESS2022', '-E', '-C', '-d', db, '-W', '-s', '\t', '-h', '-1', '-Q',
                        'set nocount on; ' + sql], capture_output=True, text=True, encoding='utf-8', errors='replace')
    return [line.split('\t') for line in r.stdout.splitlines() if line.strip()]


def main(a, b, tables):
    for t in tables:
        cols = [r[0] for r in q(a, f"select c.name from sys.columns c join sys.types ty on ty.user_type_id = c.user_type_id "
                                   f"where c.object_id = object_id('dbo.{t}') and ty.name not in "
                                   f"('text','ntext','image','xml','timestamp','sql_variant') and c.is_computed = 0 "
                                   f"order by c.column_id")]
        cl = ','.join(f'[{c}]' for c in cols)
        only_a = q(a, f"select {cl} from [{a}].dbo.[{t}] except select {cl} from [{b}].dbo.[{t}]")
        only_b = q(a, f"select {cl} from [{b}].dbo.[{t}] except select {cl} from [{a}].dbo.[{t}]")
        print(f'== {t}: {len(only_a)} row(s) only in {a}, {len(only_b)} only in {b}')
        for ra, rb in zip(only_a, only_b):
            diff = [(c, x, y) for c, x, y in zip(cols, ra, rb) if x != y]
            print('   differing columns:', diff)
        if len(only_a) != len(only_b):
            print('   unpaired rows:', only_a[len(only_b):], only_b[len(only_a):])


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], sys.argv[3:])
