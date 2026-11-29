# Agent handoff, 2026-11-27 (Waseela / Trader App v1)

**Local file. Do not copy into `rebuild/` (public repo) and do not push the parent repo: it lists live weaknesses.**
Facts marked *(checked 11-27)* were measured while writing this. Everything else comes from the named docs and may have aged.

---

## 0. Start here

**Active user goal (verbatim):** "many ui ux & frontend design and display related & many business login / requirement related and many backend related issues in the new frontend design you did following the artifact --- so check each and every screen and each and every element inside a screen and indepth analzye all issues and fix them all --- CLICK each and every element AND CHECK OK -------- drive the ui like an expert frontend visual QA ok ?? ----- FIX ALL ISSUES --- LEAVE NOTHING BEHIND"

**Do first, in this order:** section 3 (blockers found on 11-27). Production is deployed and healthy, but **it cannot post a new sale or purchase today** and **part of the generated data on it is stale**.

**Rules** (full text: `CLAUDE.md`, `rebuild/AGENTS.md`, `rebuild/CLAUDE.md`)
- Parent `C:\Projects\Abuzar`: public remote holding vendor binaries. Never push unless the owner says so explicitly (done once, 11-25, commit `555592b5`).
- `rebuild/`: public. No credentials, customer data, vendor binaries, header files (`serviceheads.pbd`, `mgmtcomp.pbd`).
- Never print or type real users' passwords. Do not crack the `.BAK` files. Do not reproduce licensing.
- UI: Modern is compulsory with 100% structural parity with Classic; design is free; print/report design exempt. New parity exceptions need the owner's approval.
- Production writes, deletions, deploy-policy changes: ask the owner.

## 1. Systems

| System | Where | State |
|---|---|---|
| Rebuild repo | `C:\Projects\Abuzar\rebuild`, GitHub `jerryboganda/abuzar-rebuild`, branch `qa/modern-workflows-2026-11-22` | HEAD `b37c5a53`, in sync with origin, CI green; **57 commits ahead of `main`, not merged** *(checked 11-27)*. Untracked, leave out of commits: `GEMINI.md`, `web/e2e/_tmp-flow*.mjs` |
| Production | https://pharmacy.polytronx.com, `ssh vps`, `/opt/pharmacy` (compose, `deploy.sh`, `web-data`, `backups`) | `pharmacy-app:d927da50` (= HEAD code; `b37c5a53` is docs only); both container IPs 200 on :8787, public 401 (basic auth); no WARN/ERROR in 24 h; disk 86% (41 GB free); `JOBS` unset *(checked 11-27)* |
| Production DB | `pharmacy-db`, PostgreSQL 17, database `waseela`, 2,000 MB | Newest sale/purchase 2025-01-01 *(checked 11-27)* |
| Local test | `.claude/launch.json`: `trader-test-server` (:8790, scratch DB `waseela_rehearsal`), `trader-web-real` (:5174, serves `web/src` and `web/public/data`) | Not running; start with `preview_start`. The app stops them after some hours; 60-session cap |
| Test login | `C:\Projects\Abuzar\.claude\test-login.local.txt` (local scratch only) | Never print |
| Original app | `deploy\Application` on `.\SQLEXPRESS2022`, db `FazalDinPP19DataBaseV2`; operations in `PROJECT-MEMORY.md` | Patched on 11-23 (`deploy/FIX-LOG-2026-11-23.md`). Holds **dummy test documents** from 11-23/24 (`deploy\SAVE-POST-TEST-2026-11-23.md`); dummy salesman 99 inactive |
| Improved PB build | `pbsrc2/`, `pbrun/`, `improve/` (git-ignored where it holds vendor code) | See section 6 |

Modern opens only with `?presentation=1`; the bare URL gives Classic (by rule, until the acceptance gates in section 7 are met).

## 2. Done

**Rebuild, 11-02 to 11-24** (`rebuild/docs/DEPLOYMENT.md`, `HANDOFF.md`, `SAVE-POST-TEST-2026-11-25.md`)
- Interpreter, DataWindow engine, Rust server, SQL translation; all 2,062 windows open (headless and Classic browser sweep).
- Modern UI built, several visual QA passes, deployed to the VPS (cutover 11-14), speed work (login ~6 s, item list ~0.8 s).
- 140 reports compared side by side with the original (11-24).

**11-25 to 11-27** (log: `rebuild/docs/SAVE-POST-TEST-2026-11-25.md`)
- Every entry screen saved/posted on the scratch DB; fixed: GetItemStatus on new rows, NULL columns in INSERT, server time vs transaction time, session release, double formatting, Session Monitor.
- 63 non-report screens and their File/Item menus compared with the running original; fixed column case, editable drop-down sync, tie order, Find box, popup width, About, POS fee on blank Credit Sale, Refused Sale popup.
- Job Schedule window works; opt-in job runner `server/src/jobs.rs` (off in production).
- Layout: entry grid right padding, report criteria fit (`web/src/ui/criteria-fold.ts`), long toolbar titles, list heights.
- Last walks on the deployed source: 62 non-report screens (245 elements, 251 fields) and 141 report screens, 0 errors; 1,226 criteria-dialog elements, 0 errors. Unit tests 979/979 *(checked 11-27)*; presentation typecheck clean.
- Criteria windows scrolling: none at 1080 px; at 900 px only Optimum Level (104 px). A two-column fold was tried and reverted (clipped the bottom row).

**Limits of that QA:** walks never press Save/Delete/Post/Print; Light theme only on the final build; no printer, FBR or other hardware; **all local runs used the stale `sql.json` (3.2)**.

## 3. Blockers found 11-27 (not fixed, nothing changed in production)

### 3.1 Production cannot post new documents
| Check | Value | Effect |
|---|---|---|
| `dbo._tabmaxkey` SaleLedger | 588,861, max `saleinvcode` 588,871 | next sale refused "already exists" |
| `dbo._tabmaxkey` PurLedger | 12,266, max `purinvcode` 12,276 | next purchase refused |
| SRLedger | 61,602 = max | ok |
| `serverdate.lasttransdate` | 2025-01-04, `maxallowdate` 30 | today's date refused ("Forward Date Invoice Check") |

Fix (owner approval, dump first): re-read the maxima, then set the two counters to them; set the date with the app's **Set Last Transaction Date** window. Then audit **every** `_tabmaxkey` row against its table (only three were checked). If data is re-migrated before go-live (5, P0-5), do this after the migration.

### 3.2 Production data files are stale
`deploy.sh` rebuilds code only. `/opt/pharmacy/web-data` is a manual copy.
- `sql.json`: predates the 11-10 SQL fixes. Regenerated from the repo it differs in **218 embedded statements** (name lookups ignoring trailing blanks, including login; they now use `rtrim`) and **29 DataWindow entries (9 exist only in the old file)**.
- `classes/`: 6 files differ (`m_customer_form`, `m_modify_saleinvoices`, `m_patientmenu`, `m_purchasemenu`, `m_servicemenu`, `m_visit_appointment`). **The 11 menu-item fixes of `e5ec5913` were reported as deployed and are not live.**
- `dw/` and `names.json` are current. `assets/logo.bmp` exists only on the server: keep it.
- Local `web/public/data/sql.json` is the same old file; local classes are current.

Fix:
1. `python -I tools/build_sql_tables.py data/sql web/public/data/sql.json`
2. Explain the 9 entries that disappear (CI builds this way, 8,668 entries) before shipping.
3. `node web/tools/build-classes.ts data/src/objects data/src/scripts web/public/data/classes data/src/menu_trees`
4. Re-run unit tests, the walks and the save/post test locally.
5. Back up `web-data`, upload only the changed files (sha1 diff), run `/opt/pharmacy/deploy.sh <commit>` (new data hash = new browser URL).
6. Prevent a repeat: make `deploy.sh` or the Docker build generate the data, or fail when hashes differ.

### 3.3 Security leftovers on production
- Test user `CLAUDE TEST` (usercode 99, group 2 ADMINISTRATOR) is **active**. Deactivate it.
- `zz-pharmacy-test.conf`: proxy listener on :8099 **without the basic-auth login**. Not published on the host, but it answers 200 inside the proxy container, so containers on its networks can reach the app. Delete it and reload nginx; remove its line from the `deploy.sh` loop.
- `SUPERADMIN` (100) was created at the owner's request; leave it.

### 3.4 Business logic: known decompiler defects still in the rebuild
Confirmed live in `data/src/scripts/billsummary/w_billsummary.pbs` ~line 295: a successful balance fetch goes to the error branch.
- 10 inverted conditions in 8 objects: `w_billsummary`, `w_sale` (2: sale-order bonus and discount enforcement), `w_postsale`, `vf_dwdupcode2`, `nv_remote_datawindow`, `w_generate_services_academicclass` and its `...2` (2 places) and `...3` variants.
- A stray `return` in 344 functions (143 objects): routine leaves where the original continues.
- 1 wrong member name in `n_smtp`. (The merged `if A and B` form is harmless here: the interpreter short-circuits.)

Fix: the decompiler is already corrected (`re-tools/pcode_struct.py`, `pcode_lift.py`); proposed change in `pbtest/rb_change.diff` (11-24). **Merge, do not overwrite**: `data/src/scripts` has later hand edits (menu routine names). Redact (`tools/redact.py`), check `web/src/runtime/class-fixes.ts` for fixes that become redundant or stop matching, add tests per inverted condition, then 3.2 deploy. Details: top section of `docs/STATUS.md`.

### 3.5 Go-live architecture: FBR and receipts
Preferences: `FiscalizationMethod` 2, `AutoFiscalizeOnPosting` Y, `PrintUnFiscalizedInvoice` N. The deployment fiscalizes ~99% of invoices through a service on `localhost:8524`; the VPS has none, and raw/thermal printing is sent by the server, which has no printer. As deployed, shop invoices are not fiscalized and the unfiscalized ones may not print. Needs an owner decision: on-premises server at the shop (recommended: closest to the original) or a local bridge for FBR and printers with the server staying on the VPS.

## 4. Owner decisions pending
| # | Question | Recommendation |
|---|---|---|
| 1 | Which system and data set is production; when is the final data migration? | Decide before fixing counters |
| 2 | On-premises server or VPS plus local bridge (3.5) | On-premises |
| 3 | Approve production writes in 3.1 to 3.3 | Yes, with dump first |
| 4 | Periodic jobs (`JOBS: schedule` in `compose.yml`, `docker compose up -d`, activate Stock ledger every 2 h) | Enable at go-live, not before |
| 5 | Optimum Level scroll at 900 px | Accept |
| 6 | Merge the QA branch into `main` | Yes, after 3.2 and 3.4 pass CI |
| 7 | PB track: DB login switch, module removal list, theme, licence checks, runtime terms | `docs/HANDOFF-PB-IMPROVEMENT.md` section 6 |

## 5. Remaining work

### P0: before any real use
1. Data refresh and deploy pipeline fix (3.2). *Done when* production hashes equal a clean build of the deployed commit.
2. Security leftovers (3.3). *Done when* user 99 inactive and no listener without auth.
3. Decompiler corrections (3.4). *Done when* the diff is merged, tests cover each inverted condition, save/post test passes.
4. FBR and printing path (3.5). *Done when* a real sale at the shop gets an FBR number and prints on its printer.
5. Final data migration from the system the shop actually uses, row counts and sums matched (`deploy/parity/Compare-AllCounts.py`).
6. Counters and transaction date (3.1). *Done when* a sale, purchase and return post on a restored copy, then on production.

### P1: acceptance
7. Posting parity, rebuild vs original, on twin database copies for every posting screen (method exists: `re-tools/db_compare.sql`, `db_rowdiff.py`; done only for the PB track's Cash Sale).
8. Re-run full QA after 1 and 3, **both themes**, 900 and 1080 px; include destructive buttons on the scratch DB (`QA_WRITE=1`).
9. Role coverage: sign in as non-administrator groups; check menus and refusals.
10. Report output values vs original after the data refresh; print every receipt, label and invoice format in use.
11. Off-site backups and a tested restore (today: daily dumps on the same server only, 14 days; last seen 11-25 21:40 UTC, the 11-26 run was not yet due).
12. Business-user acceptance of Cash Sale, Credit Sale, returns, purchase, day-end; then make Modern the default.

### P2: hardening
13. Salted password hashes (passwords are plain text as in the original); server-side rights (client-only today); HTTPS and token for any on-prem LAN; audit trail check; monitoring and alerts; signed installer and release channel.

### P3: known parity gaps (`rebuild/docs/ROADMAP.md`, `FIDELITY.md`, `PARITY.md`)
14. Crosstab assumptions (147 DataWindows), ~123 translated procedures and 32 retrieves that fail (most classified as never used or failing on the original too; re-measure), cross-site transfer, dynamic SQL (backup/DBCC not ported), OLE and hardware controls, label printers, fingerprint, scanners, pixel metrics of dropdown menus.
15. Refresh stale docs: `rebuild/docs/HANDOFF.md` (11-06), `PARITY.md` (old CI run numbers). Structure-parity gate: `tools/parity/ui_completion_audit.mjs` last reported not complete; regenerate and use it as the gate.
16. Intermittent Chromium freeze in the CI browser sample; e2e browser jobs run only on manual dispatch.

## 6. PowerBuilder improvement track
State (`docs/HANDOFF-PB-IMPROVEMENT.md`, 11-25): full rebuild 0 errors; `abuzar.exe` runs on test copies; menu walk 208/208; self test 1,736 of 2,019 clean (rest need arguments, data or devices); one Cash Sale identical in old and new program across 755 tables. Open: parity for other posting screens, printing/report comparison, security phase, speed, redesign, installer, module removal. **Uncommitted work in the parent repo** (docs, `improve/patches.py`, `re-tools/*`): review before any commit. `deploy\Application` lacks the "close dialog with X crashes" fix.

## 7. Definition of 100%
- [ ] Production data and code reproducible from one commit
- [ ] Current data migrated and reconciled; counters and date valid
- [ ] No known decompiler defect in running scripts
- [ ] Every posting screen: identical database effect to the original
- [ ] Every screen and element checked in both themes on the final build, including write actions on a scratch DB
- [ ] Structural-parity gate passes; approved exceptions listed
- [ ] FBR and every printer proven at the shop
- [ ] Non-admin roles verified; test accounts and listeners removed
- [ ] Off-site backup restored successfully
- [ ] Staff sign-off; Modern default; branch merged; docs current

## 8. How to work
```powershell
cd C:\Projects\Abuzar\rebuild\web; node --test tests/
```
```powershell
cd C:\Projects\Abuzar\rebuild\web; npm run typecheck:presentation
```
- Walk: `node e2e/modern-visual-qa.mjs http://127.0.0.1:5174 <out> "." light` with `APP_USER`, `APP_PW`; `QA_ELEMENTS=1 QA_FIELDS=1`; reports `QA_REPORTS=1` and filter `^Reports` (the filter matches the menu path without `&`; for all screens pass `"."`, never an empty string: PowerShell drops it and the theme becomes the filter).
- Single screens: `e2e/modern-qa-steps.mjs <base> <out> <steps.json> [theme]`; `QA_H` height; `QA_MODE=classic`.
- Rust/PostgreSQL validation: GitHub Actions. Deploy: push, wait for CI, `ssh vps "/opt/pharmacy/deploy.sh <commit>"`, check both container IPs on :8787 (200) and public URL (401).
- Rollback: `deploy.sh <previous commit>`; database: restore a dump from `/opt/pharmacy/backups` into a new database first (3 known foreign-key errors).
- Browser policy: `rebuild/AGENTS.md` asks for one final pass; the user's goal above overrode it for this QA work.

**Gotchas:** production DB queries from PowerShell: send a script file over ssh, not inline quoting. CSS specificity has bitten twice (`design-system.ts` rules outrank dialog rules). The `issues=1` lines for Cash/Credit Sale in walk logs are the runner's 6 s window wait. Credit Sale customer "0" and other oddities are original behaviour (memory `abuzar-modern-qa-tooling`). computer-use `open_application` starts a second `abuzar.exe`.

**Memory:** `C:\Users\Admin\.claude\projects\C--Projects-Abuzar\memory\MEMORY.md` (index of all notes).
