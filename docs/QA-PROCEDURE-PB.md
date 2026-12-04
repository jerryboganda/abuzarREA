# QA procedure for the rebuilt PowerBuilder application

Local only (outer repository, never pushed). Every step runs on a **copy** of the database whose name contains `test` or
`parity`; the live database and the shop's settings file are never used. Tools are in `re-tools/`.

| # | Step | Command | Pass when |
|---|---|---|---|
| 1 | Generate the source | `python -I re-tools/pbsrc_export.py . pbsrc2 improve` | `skipped 0`, `patches_failed []` in `pbsrc2/export-report.json` |
| 2 | Compile | `re-tools\build_cycle.cmd C:\Projects\Abuzar\pbsrc2 <n>` (full), or `orca_build.py importeach` + `rebuild ... incremental` | `compile_errors.py` says 0 errors |
| 3 | Link | from `Application\`: `orca_build.py exe pbsrc2\abuzar.pbt out.json pbsrc2\abuzar.exe` | rc 0 |
| 4 | Run folder | `pb_runfolder.py pbsrc2 deploy/Application pbrun --db WaseelaPBTest` | program starts and logs in (`run_login.ps1`) |
| 5 | Menu walk | `run_menuwalk.ps1 -Folder pbrun` | every item `OK`, `errors.log` empty |
| 6 | Self test | `run_selftest.ps1 -Folder pbrun` then `selftest_list.py report` and `selftest_triage.py` | no error that is not a missing parameter / data / device |
| 7 | Posting parity | twin copies `WaseelaParityOld` / `WaseelaParityNew`; same Cash Sale in the classic and the rebuilt program; `sqlcmd -v A=... B=... -i db_compare.sql`, `db_rowdiff.py` | only clock columns differ |
| 7b | Report parity | on the twin copies: `parity_sweep.ps1` (default arguments), `parity_selected.ps1` (selection dialogs), `parity_args.ps1` (argument windows); look at the pictures | same page apart from the print time; a `0 None` difference proves nothing if no report is on the picture |
| 7c | Other posting | `parity_steps.ps1` with one steps file on each copy, then `db_compare.sql`, `db_rowdiff.py` | only clock columns differ |
| 7e | Sale and purchase return | In the disposable copies only, and only with the owner's approval: preference `askuserpwdinsalereturn` = N and a throw-away user for the purchase-return password prompt (random password kept outside the repository); then as 7c; afterwards restore both copies (`pb_testcopy.ps1`) | only clock columns differ; the test user is gone |
| 7f | Printing | Needs the print spooler. File > Print, pick **Microsoft Print to PDF** in the printer picker (never another printer), print "Current Page" in both programs; stop the spooler afterwards if it was stopped before | same page content in both PDF files |
| 7d | Fiscalization | `mock_fiscal_listener.py 59999 <1, 0 or nothing>`; test copies: `FiscalizationMachine` localhost, `AutoFiscalizeOnPosting` Y; post a Cash Sale in each; answers `1`, `0`, empty, no listener | same request from both; only a `1` is silent, others reported (and in `fiscal.log`) |
| 8 | Restricted login | `pb_restricted_login.py pbtest\restrun WaseelaPBTest`, menu walk + a posting | same results as `sa` |
| 9 | Database health | `sqlcmd -d <db> -i db_health.sql` | no counter behind its table |
| 10 | Release | `pb_release.py <pbsrc> deploy/Application <out> <version> --source <pbsrc>/ws_objects --settings <site mgmtcomp.pbd>` (`<pbsrc>` = `pbsrc4` for the slim build made with `pb_build.ps1 -Slim`, `pbsrc2` for the full one) | zip + `MANIFEST.sha256`; the program files are the ones steps 5 and 6 ran on |
| 11 | Installer | `install.ps1` of the release folder into an empty test folder with a test copy's settings files; update with a newer package; `-Rollback`; start the program from `<folder>\current` | site files kept both ways; the program logs in |
| 12 | Installer test (scripted) | `re-tools\pb_install_test.ps1 -Old <older release folder> -New <newer release folder> -Settings <test copy settings> -Target ...\install-test` | 22 checks pass: install, start and login, update, rollback, refusals, site files kept |

Rules: one program instance at a time per run folder family (the program has a machine-wide mutex per application
name; the parity copies allow several sessions after an "already running" question, which the report drivers answer);
never start another copy while a batch runs; the drivers only touch the process started from the folder they are given;
FBR, SMS and mail are neutralised in the test copies (`FiscalizationAppPort` 59999, `FBR*URL` to `localhost.invalid`,
`WebSMSProvider` empty, `SMTPServer` invalid); message boxes are answered No / Cancel / OK, never Yes.

Not covered yet: physical, receipt and label printers, FBR against the real IMS service, sale-return fiscalization,
one report (Sale Summary Inv. Cust Wise), posting screens not listed in `docs/STATUS.md`.
