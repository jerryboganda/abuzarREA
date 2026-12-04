"""Assemble a release folder + zip of the rebuilt application.

usage: python -I pb_release.py <build folder> <vendor Application folder> <out folder> <version> [--source <ws_objects folder>] [--settings <site folder or mgmtcomp.pbd>]

Contents: the new abuzar.exe and its 118 PBDs, the PowerBuilder 2022 runtime, the vendor's non-PowerBuilder files
(pictures, sounds, third-party DLLs, Reports, Script.mdb).  NOT included: serviceheads.pbd (company name / address /
phone of the report headers: give it with --settings) and mgmtcomp.pbd (the site's settings and
connection login).  Without that file the program falls back to the vendor's built-in
setup (a server called AZHAR, another customer's licence record) and cannot reach any database: give the site's own
file with --settings <mgmtcomp.pbd>.  Test logs and anything from the self test are not included either.
Writes VERSION.txt (version, date, hash of the source tree), install.ps1 (install / update / rollback, from
pb_install.ps1), MANIFEST.sha256 (every file) and <out>.zip.
"""
import sys, os, shutil, hashlib, zipfile, datetime, glob

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pb_runfolder


def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(1 << 20), b''):
            h.update(chunk)
    return h.hexdigest()


def tree_hash(ws):
    h = hashlib.sha256()
    for f in sorted(glob.glob(os.path.join(ws, '*', '*'))):
        h.update(os.path.relpath(f, ws).encode())
        h.update(hashlib.sha256(open(f, 'rb').read()).digest())
    return h.hexdigest()


def main(build, vendor, out, version, source=None, settings=None):
    if os.path.exists(out):
        def writable(func, path, _):
            os.chmod(path, 0o666)                  # vendor files such as Script.mdb are copied read-only
            func(path)
        shutil.rmtree(out, onerror=writable)
    pb_runfolder.main(build, vendor, out)
    for junk in ('mgmtcomp.pbd', 'serviceheads.pbd', 'errors.log', 'selftest.log', 'selftest.list'):
        p = os.path.join(out, junk)
        if os.path.exists(p):
            os.remove(p)
    if settings:
        # a folder (the site's installation: mgmtcomp.pbd + serviceheads.pbd) or the one settings file
        for name in (('mgmtcomp.pbd', 'serviceheads.pbd') if os.path.isdir(settings) else ('mgmtcomp.pbd',)):
            src_file = os.path.join(settings, name) if os.path.isdir(settings) else settings
            if os.path.exists(src_file):
                shutil.copy2(src_file, os.path.join(out, name))
    shutil.copy2(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'pb_install.ps1'), os.path.join(out, 'install.ps1'))
    src = tree_hash(source) if source and os.path.isdir(source) else 'n/a'
    with open(os.path.join(out, 'VERSION.txt'), 'w', encoding='utf-8') as v:
        v.write('Waseela / Trader App v1 (rebuilt from recovered source, PowerBuilder 2022)\n')
        v.write('version %s\nbuilt %s\nsource tree sha256 %s\n' % (version, datetime.date.today().isoformat(), src))
    files = []
    for root, _, names in os.walk(out):
        for n in names:
            if n != 'MANIFEST.sha256':
                files.append(os.path.join(root, n))
    files.sort()
    with open(os.path.join(out, 'MANIFEST.sha256'), 'w', encoding='utf-8') as m:
        for f in files:
            m.write('%s  %s\n' % (sha256(f), os.path.relpath(f, out).replace(os.sep, '/')))
    zpath = out.rstrip('/\\') + '.zip'
    with zipfile.ZipFile(zpath, 'w', zipfile.ZIP_DEFLATED) as z:
        for f in files + [os.path.join(out, 'MANIFEST.sha256')]:
            z.write(f, os.path.relpath(f, out))
    print('release', out, '| files', len(files), '| zip', zpath, round(os.path.getsize(zpath) / 1048576, 1), 'MB | source', src[:16])


if __name__ == '__main__':
    a = sys.argv[1:]
    s = st = None
    if '--source' in a:
        s = a[a.index('--source') + 1]
        del a[a.index('--source'):a.index('--source') + 2]
    if '--settings' in a:
        st = a[a.index('--settings') + 1]
        del a[a.index('--settings'):a.index('--settings') + 2]
    main(a[0], a[1], a[2], a[3], s, st)
