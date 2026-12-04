# Handoff: improving the PowerBuilder desktop app (sessions of 2026-11-23 to 2026-11-30)

The outer repository's `origin` is public. Rule: do not push it; the owner made one explicit exception on 2026-11-30
(push this work to `main`, repository stays public). Ask again before any later push. `pbsrc*/`, `pbrun/`, `pbtest/` are
git-ignored and hold vendor code and secrets.

## 1. The goal

Owner's goal: regenerate the complete source of the PowerBuilder 12.5 app ("Waseela / Trader App v1"), fix all errors
and bugs, apply every worthwhile backend and frontend improvement, and end with an enterprise-grade, production-ready
application. Target is the **PowerBuilder app itself** (a new `abuzar.exe`), not the Rust rebuild.

Owner decisions so far: screens may be redesigned freely (business rules and data written must not change); remove
only unused code (2026-11-29; the reachable hospital, school, hotel, HR/payroll and sync modules stay); default
priority is security and data integrity. Never say "there is no source": the recovered code is the source.

## 2. Where things stand (updated 2026-12-04)

| Item | State |
|---|---|
| **Release** | **build 36, slim** (1,043 unreferenced objects left out; build 34 wrongly left out 13 functions that DataWindow text expressions call, which dropped four report titles, fixed in build 35; build 36 adds the rollback guard in six purchase windows): `pbtestelease\waseela-2026.12.04-b36.zip`, without the two site files; includes `install.ps1` (install, update, rollback; 22-check scratch test passes on build 34 to 35). Menu walk of build 36: 209 OK, 1 greyed, 2 skipped, 0 errors; its program files are the ones walked. The self test below and the report pictures ran on builds 34 and 35 (same report code) |
| Source regeneration | 11,583 objects in 118 libraries, 0 skipped (`re-tools/pbsrc_export.py . pbsrc2 improve`); slim copy in `pbsrc4` (`pb_build.ps1 -Slim`) |
| Compile (PowerBuilder 2022 build 1878, free command-line tools) | build 33 (full) 0 errors; build 34 (slim) 0 errors, 7 warnings; build 35 (slim) built and packaged; the paid IDE was not needed |
| **Posting parity** | Cash Sale, pack Purchase, stock adjustment increase / decrease, cash sale return and purchase return saved in the classic and the rebuilt program on twin DB copies: all tables identical except clock times |
| Reports | 134 report menu items compared (builds 30 to 32): 133 show the same page apart from print time and one toolbar icon (some pages have headers only), 1 not compared (customer drop-down) |
| Printing | One report page to "Microsoft Print to PDF" from both programs: identical page content; physical, receipt and label printers not tested |
| Property audit | `source_audit.py`: 1,020,758 recovered property values checked against the source (results in `docs/STATUS.md`) |
| Self test (`/selftest`) | build 34, 1,797 window classes: 1,536 clean, 177 need a parameter, 81 errors, 3 stopped; same status per window as build 30 |
| Menu walk (`re-tools/run_menuwalk.ps1`, every menu item opened and closed like a user) | build 34: 209 items OK, 1 greyed, 2 skipped, 0 run-time errors, same windows as build 30 (`pbtest/menuwalk-34-full.tsv`; one unreproduced error in an earlier walk, `docs/STATUS.md`) |
| Fiscalization | Build 32 against a stand-in listener: same request as the classic program, failures reported and logged (`re-tools/mock_fiscal_listener.py`); real FBR service not used |
| Not exercised | Physical printers, reports and report formats outside the 134 menu items, the real FBR service, sale-return fiscalization, posting screens other than those above |

## 3. Done in this session

1. **Analysis and roadmap**: `docs/IMPROVEMENT-ROADMAP.md` (improvements A-I, phases 0-5, open decisions).
2. **Source generator** `re-tools/pbsrc_export.py`: writes PowerBuilder export source (`ws_objects/<lib>.pbl.src/`).
3. **Recovered from the compiled libraries**: 777 external / stored-procedure declarations, 35 object-level
   structures, array bounds, event signatures and message ids, 134 enumerations, 36 OLE binary sections, design-time
   list items of 98 controls, 60 initial values of global variables (e.g. `gl_appversion = 3567`).
4. **Build driver** `re-tools/orca_build.py` (ORCA API, 32-bit Python): import, full / incremental rebuild, exe.
5. **Decompiler corrections** (`pcode_struct.py`, `pcode_lift.py`), each changes behaviour:
   - extra valueless `return` after a nested `if ... return x`;
   - inverted condition on a jump that leaves a block (10 places in 8 objects);
   - member numbering skipped own constants but not inherited ones (one statement in `n_smtp`);
   - nested `if A` / `if B` merged into `if A and B` (PowerScript does not short-circuit; 600 objects).
6. **Generator corrections**: controls inside user-object instances get empty type blocks (51 scripts had been
   emitted twice); functions that end without a value return the type default (68, an assumption); component events
   `activate` / `deactivate` declared with their message ids.
7. **Improvement overlay** `improve/`: `patches.py` (101 patches on 2026-11-27, each with an expected match count),
   `properties.json` (14 overrides; 361 report windows inherit the ticked "All"), `datawindows/` (117 corrected),
   `objects/` (HTTPClient replacement of the SOAP SMS proxy, self-test window), `remove.txt`.
   It repeats in source every fix of `deploy/FIX-LOG-2026-11-23.md`.
8. **Test environment**: database `WaseelaPBTest` on `.\SQLEXPRESS2022` (copy-only backup restored under another
   name; fiscal port, SMS provider and mail server neutralised). Run folder `pbrun\` (`re-tools/pb_runfolder.py`).
9. **Run helpers** that touch only the process started from `pbrun\`: `run_login.ps1`, `run_menu.ps1`,
   `run_shot.ps1`, `run_children.ps1`, `run_selftest.ps1`, `selftest_list.py`.
10. **Docs and memory** updated: `docs/STATUS.md` (top section), the roadmap, the auto-memory file.

## 3b. Added 2026-11-24/25

- Auto-instantiated classes inferred from use (7); PowerBuilder's event epilogue guard restored (12,179 events);
  a generator regression in the `.name.` rewrite fixed (1 place); FIX-LOG round 4 as a source patch; `systemerror`
  writes `errors.log`; self-test window + drivers; twin-database posting comparison
  (`db_compare.sql`, `db_rowdiff.py`, `run_type.ps1`); menu walker.
- Test databases on `.\SQLEXPRESS2022`: `WaseelaPBTest` (self test, menu walk), `WaseelaParityOld` /
  `WaseelaParityNew` (posting comparison; allow_multiple_session = Y, salesman prompts off). All with FBR URLs,
  fiscal port, SMS provider and mail server neutralised. Run folders: `pbrun\` (new program on WaseelaPBTest),
  `pbtest\newrun\` (new on ParityNew), `pbtest\oldrun\` (copy of `deploy\Application` on ParityOld).
- Rebuild dialect re-decompiled with the corrected tools: 307 objects / 3,079 lines differ from what the live
  rebuild runs (`pbtest/rb_change.diff`); proposed as a separate task, not done.

## 3c. Added 2026-11-27

- The classic and rebuilt programs compared side by side; every gap found was a recovery loss, now fixed in the tools
  (table in `docs/STATUS.md`): menu items and their order, zero / false overrides, visual styles and icon, 101 list /
  array values, tab order on 186 controls.
- New tools: `pb_build.ps1` (whole build), `pb_testcopy.ps1` (isolated twin test databases), `run_click.ps1`,
  `parity_purchase.ps1`, `parity_reports.ps1`, `layout_compare.py`, `source_audit.py`, `restore_zero_overrides.py`,
  `exe_icon.py`.
- All report menu items compared (`parity_sweep.ps1`; `parity_selected.ps1` drives the selection dialogs,
  `parity_args.ps1` the argument windows). `parity_steps.ps1` replays a data-entry scenario for posting comparison.
- GUI harness rules: every copy of the program shares one machine-wide mutex (the harness answers "already running");
  never start another copy while a batch runs; typed dates need a day that exists in the month shown (use <= 28).
- Another agent's disk cleanup deleted the local backups and test databases (`PROJECT-MEMORY.md`, "Disk cleanup of
  2026-11-27"). The only backup of the local database known to me is the copy-only one made afterwards: do not delete it.

## 4. In flight when the session stopped (2026-11-23; superseded by 3b)

- **Cycle 7**: check `pbsrc2\cycle-7.done`, then `python -I re-tools/compile_errors.py pbsrc2/rebuild-7.jsonl`.
  It includes the nested-if fix, the global initial values and `w_selftest` (hand-written, never compiled before:
  expect possible errors there).
- **Auto-instantiate flag**: edit made in `pbsrc_export.py` (`autoinstantiated()`), **never completed a run**; the
  owner interrupted both attempts. The first, broader rule produced a wrong list. Evidence-based intent: a class is
  auto-instantiated when a local of it is used without ever being assigned (`n_winsock`, `u_deleted_saleitemlog`,
  and likely `n_cst_hash_entry`, `n_cst_hash_blob_entry`, `n_dwr_string`, `n_xls_format`, `nv_qrcode`, plus the
  descendant `n_smtp`). Verify the list before using it; without it fiscalization by socket will fail at run time.
  `pbtest/gen` may hold a half-written generation: ignore it.
- `pbsrc2/ws_objects` was generated **before** the auto-instantiate edit and matches what cycle 7 compiles.

## 5. Remaining work, in order (updated 2026-11-27)

**Phase 0, baseline: essentially done.** Zero-error full rebuild; menu walk of all 211 items without a run-time error;
self test 1,736 of 2,019 window classes clean (184 need a parameter, ~95 are artifacts of opening a window without its
parameter / data / device; none shown to be a regression); one Cash Sale posted in old and new program with identical
database rows; the same for a pack Purchase, stock adjustments (2026-11-27), a cash sale return and a purchase return
(2026-11-30); one report page printed to PDF identically. Still open: other posting screens (drive them with
`parity_steps.ps1`; this site's menu has no voucher entry); physical printers; one report (Sale Summary Inv. Cust Wise);
FBR is blocked on purpose; access levels.

**Phase 1, security and integrity.** Started: the SQL login is configurable (`gs_dblogin` / `dblogin.txt`) and a database-scoped login was proven end to end on a test copy (menu walk 208/208, Cash Sale posted; `pb_restricted_login.py`). The rest needs the owner (section 6): the connection runs as `sa` with the
password in `mgmtcomp.pbd` (each character +128); backups use a password built from a fixed prefix + server name
(changing it would break restoring existing backups); the settings file also carries the licence record. Safe things
done: `re-tools/db_health.sql` (counters, size, backups, keys), `errors.log` of run-time errors.
Candidates once decided: least-privilege login, salted password hashes, fiscal reply check (needs the real IMS
service to test), atomic multi-invoice tendering, lock / command timeouts.

**Phase 2 speed, 3 screens and look, 4 features and module removal, 5 platform.** Dead code removed in the release (1,043 unreferenced objects, build 35; the reachability scan must read every word of a DataWindow, not only `d_` names, because report titles and amounts in words are global functions called from DataWindow expressions); the reachable modules stay (owner 2026-11-29; candidates in `docs/MODULE-REMOVAL-CANDIDATES.md`). QA procedure: `docs/QA-PROCEDURE-PB.md`. Phase 5 started: release packager
(`pb_release.py`), installer with update and rollback (`pb_install.ps1`), health check, error log, self test, menu walk,
twin-database comparison. Not started: code signing (needs a certificate), the rest. The theme is a design-time application property in this build (no
ApplyTheme, no dynamic DPI): needs the owner's choice.

## 6. Needs the owner

- The Rust rebuild: deploying the corrected scripts and menu / window overrides, and its final browser pass.
- Moving the live program off `sa`: run `deploy/impl/15_least_privilege_login.sql` on the server, then
  `re-tools/pb_set_dblogin.py` on the shop's settings file (prepared, not run).
- A live FBR test against the real IMS service, and a print test on the shop's receipt and label printers.
- Which system is production: the rebuild on PostgreSQL (current) or this app on SQL Server (older snapshot).
- Appeon's written answer on shipping the 2022 runtime to shop PCs (`docs/RUNTIME-LICENCE-TERMS.md`: a licensed
  developer product appears to be required).
- Licence checks in the regenerated app (currently unchanged from the vendor's).
- Local PostgreSQL `C:\PostgreSQL\17` is broken (13 files in `bin`, no `lib`; the data folder is intact): reinstalling
  needs approval.

## 7. How to work on it

| Task | Command |
|---|---|
| Decompile (9 min) | `PB_POWERSCRIPT=1 python -I re-tools/decomp_all.py recovered/pcode recovered/scripts_pb` |
| Generate (40 s) | `python -I re-tools/pbsrc_export.py . pbsrc2 improve` then read `pbsrc2/export-report.json` |
| Full build (source to run folder, 40 min; start in the background) | `powershell -File re-tools\pb_build.ps1 -N <n> -RunFolder pbtest\newrun -Database WaseelaParityNew` (add `-Slim` for the release variant) |
| Fresh twin test copies | `pb_testcopy.ps1 -Backup <bak> -Names WaseelaParityOld,WaseelaParityNew` |
| After a new recovery export | `diff_inherited.py`, then `restore_zero_overrides.py recovered/objects6_raw recovered/objects`, then `source_audit.py` |
| Compare screens | `run_menuwalk.ps1 -Record <dir> -Layout <dir>`, `menu_compare.py`, `layout_compare.py` |
| Quick loop | `orca_build.py importeach`, `rebuild ... incremental` (3.5 min), `exe` (2.5 min, run from `Application\`) |
| Errors | `compile_errors.py <jsonl>`, `compile_show.py <jsonl> pbsrc2/ws_objects <code>` |
| Run folder | `python -I re-tools/pb_runfolder.py pbsrc2 deploy/Application C:/Projects/Abuzar/pbrun --db WaseelaPBTest` |
| Drive the app | `run_login.ps1`, `run_menu.ps1 -List` / `-Invoke "Sales/CashSale"`, `run_shot.ps1` |

Rules that bit this session:
- "Compiled entries exist" is not proof; only a full rebuild's error list is.
- Bash heredocs mangle backslashes in embedded Python: write scripts with the Write tool.
- 32-bit exporters change the working directory: pass absolute paths.
- The vendor's classic app is often open on this PC; never drive "the first `abuzar` process".
- The self-test and every test run only on `WaseelaPBTest`. Do not post test transactions in a real database.
- The app login is only in git-ignored local files; do not copy it anywhere.
