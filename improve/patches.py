"""Source-level fixes applied on top of the faithful regeneration (read by re-tools/pbsrc_export.py, third argument).

PATCHES = [(object, extension, description, regex, replacement, expected number of matches)]
Every patch must match exactly as often as expected, or the generator lists it under `patches_failed`.

Origin of each group is noted with it.  The 2026-11-23 groups repeat, in source, the fixes that were patched into the
compiled libraries of deploy\\Application that day (deploy/FIX-LOG-2026-11-23.md).
"""

import re

PATCHES = []

# --- 2026-11-23, report argument windows: empty grouping parameter -------------------------------------------------------
# The first dialog (Manufacturer / Category / Class / Packing) can be cancelled; the window then opened with an empty
# parameter, no branch of the chain ran, and the list was unusable ("Not a DataWindowChild").  Any value that is not one
# of the other branches now takes the Manufacturer branch.
_MCLP = """w_arg_classes_godowns w_arg_group_allowedgodowns_zqty w_arg_group_allowedgodowns_zqty_ptype w_arg_grouping
w_arg_grouping_area_period w_arg_grouping_area_period_top w_arg_grouping_ccat_area w_arg_grouping_dates
w_arg_grouping_dates_cashcredit w_arg_grouping_dates_cashcredit_batch w_arg_grouping_dates_price
w_arg_grouping_dates_pricetype w_arg_grouping_dates_pricetype2 w_arg_grouping_dates_pricetype3
w_arg_grouping_dates_pricetype4 w_arg_grouping_dates_pricetype_batch w_arg_grouping_dates_pricetype_old
w_arg_grouping_dates_pricetype_zone w_arg_grouping_dates_zoneothers_price w_arg_grouping_godowngroup
w_arg_grouping_godowns w_arg_grouping_godowns_allowed w_arg_grouping_godowns_period
w_arg_grouping_godowns_zeroqty_pricetype w_arg_grouping_price w_arg_grouping_price_batch w_arg_grouping_pricetype2
w_arg_grouping_region_include_bns_ret w_arg_grouping_sperson_period_top w_arg_grouping_stockandsale
w_arg_grouping_zeroqty_pricetype w_arg_manf_cat_class_pack w_arg_manf_cat_class_pack_sdate_ldate
w_arg_manf_cat_class_pack_single w_arg_manfs_cats_classes_packs w_arg_manfs_cats_classes_packs_area
w_arg_manfs_cats_classes_packs_ccat_area w_arg_manfs_cats_classes_packs_custcats
w_arg_manfs_cats_classes_packs_dates w_arg_manfs_cats_classes_packs_dates_v2
w_arg_manfs_cats_classes_packs_dates_v3 w_arg_manfs_cats_classes_packs_days w_arg_manfs_cats_classes_packs_godowns
w_arg_manfs_cats_classes_packs_godowns2 w_arg_manfs_cats_classes_packs_itemgroup
w_arg_manfs_cats_classes_packs_manfs w_arg_manfs_cats_classes_packs_price w_arg_manfs_cats_classes_packs_price_v2
w_arg_manfs_cats_classes_packs_region w_arg_manfs_cats_classes_packs_region2 w_arg_manfs_cats_classes_packs_region3
w_arg_manfs_cats_classes_packs_regions w_arg_manfs_cats_classes_packs_subarea
w_arg_manfs_cats_classes_packs_subarea2 w_arg_manfs_cats_classes_packs_v2 w_arg_manfs_cats_classes_packs_zones
w_arg_manfs_custgroup_godowns_period w_arg_manfs_custs_date w_arg_manfs_custs_disc_perc_sdate_ldate
w_arg_manfs_custs_godowns_sdate_ldate w_arg_manfs_custs_godowns_sdate_ldate2 w_arg_manfs_custs_sdate_ldate
w_arg_manfs_godowns w_arg_manfs_godowns2 w_arg_manfs_salesman_godowns_sdate_ldate w_arg_manfs_salesman_sdate_ldate
w_arg_manfs_supps_sdate_ldate w_arg_salesman_grouping_sdate_ldate_rate w_arg_zone_grouping_sdate_ldate_rate
w_arg_zone_grouping_sdate_ldate_rate_v2""".split()

_HEAD = r'(?m)^(\s*)if this\.is_stringparam = "M" then[ \t]*(\r?)$'
_WHAT = 'empty grouping parameter opens the Manufacturer list (2026-11-23)'
for _w in _MCLP:
    PATCHES.append((_w, 'srw', _WHAT, _HEAD,
                    r'\1if isnull(this.is_stringparam) or (this.is_stringparam <> "C" and this.is_stringparam <> "L" '
                    r'and this.is_stringparam <> "P") then\2', 1))
# --- 2026-11-23, report viewer: format box closed with X ------------------------------------------------------------------
# A format box closed without a choice leaves a format number that no branch of the chain handles; no argument window is
# opened, and the next statement (`as_reparg = message.powerobjectparm`) stopped the program with "Null object reference".
# The 19 chains found by the menu walk get an `else` that leaves the report unretrieved (the binary patch sent them to the
# end of their case; what follows there is the function's `return 1`).
# (function, variable, last format of the chain, which occurrence of that `elseif` line (0-based), occurrences in all)
_RV = [('f_retrieve_report3', 'al_format', 2, 0, 14), ('f_retrieve_report3', 'al_format', 4, 2, 9),
       ('f_retrieve_report3', 'al_format', 4, 3, 9), ('f_retrieve_report3', 'li_format', 3, 0, 1),
       ('f_retrieve_report3', 'al_format', 4, 7, 9), ('f_retrieve_report4', 'al_format', 2, 2, 12),
       ('f_retrieve_report5', 'al_format', 7, 0, 7), ('f_retrieve_report5', 'al_format', 4, 2, 16),
       ('f_retrieve_report5', 'al_format', 4, 10, 16), ('f_retrieve_report6', 'al_format', 2, 3, 21),
       ('f_retrieve_report6', 'al_format', 5, 1, 5), ('f_retrieve_report7', 'al_format', 3, 0, 11),
       ('f_retrieve_report7', 'al_format', 6, 3, 4), ('f_retrieve_report8', 'al_format', 3, 3, 11),
       ('f_retrieve_report8', 'al_format', 3, 4, 11), ('f_retrieve_report8', 'al_format', 18, 0, 1),
       ('f_retrieve_report8', 'al_format', 12, 1, 2), ('f_retrieve_report9', 'al_format', 3, 12, 17),
       ('f_retrieve_report9', 'al_format', 6, 3, 5)]
# the summarised account ledger rolls back before it leaves (its case does so when no arguments were given)
_RV_ROLLBACK = {('f_retrieve_report5', 'al_format', 4, 10)}


def _closed_boxes(fn):
    """adds the `else` to the listed chains of one function.  A chain is named by the line it ends with and by which
    occurrence of that line it is; if the number of such lines is not the one recorded, nothing is done for that chain
    (the patch then counts as failed: the function changed and the list must be looked at again)"""
    sites = [s for s in _RV if s[0] == fn]

    def apply(text):
        nl = '\r\n' if '\r\n' in text else '\n'
        lines = text.split(nl)
        inserts = []
        for _, var, n, which, total in sites:
            idx = [i for i, x in enumerate(lines) if x.strip() == 'elseif %s = %d then' % (var, n)]
            if len(idx) != total:
                continue
            i = idx[which]
            ind = lines[i][:len(lines[i]) - len(lines[i].lstrip())]
            j = i + 1
            while j < len(lines) and (not lines[j].strip() or (lines[j].startswith(ind) and lines[j][len(ind):len(ind) + 1] in ('\t', ' '))):
                j += 1
            if j < len(lines) and lines[j] == ind + 'end if':            # the chain has no `else` of its own
                new = [ind + 'else']
                if (fn, var, n, which) in _RV_ROLLBACK:
                    new.append(ind + '\tROLLBACK USING sqlca;')
                inserts.append((j, new + [ind + '\treturn 1']))
        for j, new in sorted(inserts, reverse=True):                     # bottom up: the positions above stay valid
            lines[j:j] = new
        return nl.join(lines), len(inserts)
    return apply


for _fn in sorted({s[0] for s in _RV}):
    PATCHES.append((_fn, 'srf', 'format box closed with X no longer stops the program (2026-11-23)', None, _closed_boxes(_fn),
                    sum(1 for s in _RV if s[0] == _fn)))

# Stock in Hand - Audit Purpose, Format 2: the argument window can be cancelled; retrieve only when it was confirmed
PATCHES.append(('f_retrieve_report9', 'srf', 'audit stock report format 2: no retrieve after Cancel (2026-11-23)',
                r'(?m)^([ \t]*)(adw_report\.dataobject = "d_manf_cat_class_pack_auditstockinhand_2"[ \t]*\r?\n'
                r'[ \t]*open\(w_arg_manufacturercategory\)[ \t]*\r?\n[ \t]*as_reparg = message\.powerobjectparm[ \t]*\r?\n'
                r'[ \t]*adw_report\.settransobject\(sqlca\)[ \t]*(\r?\n))[ \t]*'
                r'(i_rtcode = adw_report\.retrieve\(as_reparg\.ia_integerlist\))[ \t]*(?=\r?$)',
                r'\1\2\1if as_reparg.i_status = 1 then\3\1\t\4\3\1end if', 1))

# --- regression aid: abuzar.exe /selftest opens every window named in selftest.list (improve/objects/.../w_selftest.srw) ---
# Without the switch nothing changes.  The window itself refuses to run unless the database name contains "test".
PATCHES.append(('traderappv1', 'sra', 'start the self test when asked for on the command line',
                r'(?m)^(af_launch_dashboard\(\))[ \t]*(\r?\n)',
                r'\1\2if pos(lower(commandline), "/selftest") > 0 then\2\topen(w_selftest)\2end if\2', 1))

# --- 2026-11-25 (FIX-LOG round 4): a salesman without a user group made Save silently do nothing ------------------------
# wf_check_module_rights returned -2 without a message when f_getgroupcode() gives no group; the callers only test < 0.
# Now the existing "no rights" box is shown and -1 returned, as the binary patch of components.pbd does.
PATCHES.append(('w_multi_entry', 'srw', 'rights check: a user without a group gets the no-rights message (2026-11-25)',
                r'(\r?\n)(\t\treturn 0\r?\n\tend if\r?\nend if)\r?\nreturn -2\r?\n(end function)',
                r'\1\2\1messagebox("User Group Rights Validation", "You do not have rights/permission for the concerned '
                r'transaction~r~nPlease Contact administrator to the needfull", stopsign!)\1return -1\1\3', 1))

# --- 2026-11-25, found by the menu walk of the rebuilt program, present in the original too ------------------------------
# Closing a report's argument window with X (instead of Ok / Cancel) leaves Message.PowerObjectParm empty; the report
# functions copy it into the argument structure and test `as_reparg.i_status`, which stopped the program with "Null
# object reference" (reproduced in the classic program: f_retrieve_report5 line 710 for Daily Reports > Sale detail).
# All 836 places in the ten report functions now treat an empty return like Cancel.
def _closed_argument_window(text):
    pat = re.compile(r'(?m)^([ \t]*)as_reparg = message\.powerobjectparm[ \t]*(\r?)$')

    def repl(m):
        ind, cr = m.group(1), m.group(2)
        return (f'{ind}if not isvalid(message.powerobjectparm) then{cr}\n'
                f'{ind}\tas_reparg.i_status = 0{cr}\n'
                f'{ind}else{cr}\n'
                f'{ind}\tas_reparg = message.powerobjectparm{cr}\n'
                f'{ind}end if{cr}')
    return pat.subn(repl, text)


for _fn, _count in (('f_retrieve_report', 65), ('f_retrieve_report1', 71), ('f_retrieve_report2', 72),
                    ('f_retrieve_report3', 71), ('f_retrieve_report4', 97), ('f_retrieve_report5', 73),
                    ('f_retrieve_report6', 88), ('f_retrieve_report7', 112), ('f_retrieve_report8', 95),
                    ('f_retrieve_report9', 92)):
    PATCHES.append((_fn, 'srf', 'argument window closed with X: treated as Cancel (2026-11-25)', None,
                    _closed_argument_window, _count))

# The same defect everywhere else: `<structure> = message.powerobjectparm` right after a dialog, then a test of its
# i_status (Sale, Purchase, Service, transfers, menus ...: 537 places in 167 objects on 2026-11-25).  A dialog closed with
# X now counts as cancelled there too.  A rule for every object ('*'); the generator reports how often it applied.
_STATUS_SITE = re.compile(r'(?m)^([ \t]*)([\w.]+) = message\.powerobjectparm[ \t]*(\r?)\n'
                          r'(?=(?:[ \t]*\r?\n)*[ \t]*(?:if|elseif)\b[^\r\n]*\b\2\.i_status\b)')


def _closed_dialog(text):
    def repl(m):
        ind, var, cr = m.group(1), m.group(2), m.group(3)
        return (f'{ind}if not isvalid(message.powerobjectparm) then{cr}\n'
                f'{ind}\t{var}.i_status = 0{cr}\n'
                f'{ind}else{cr}\n'
                f'{ind}\t{var} = message.powerobjectparm{cr}\n'
                f'{ind}end if{cr}\n')
    return _STATUS_SITE.subn(repl, text)


PATCHES.append(('*', '*', 'dialog closed with X: its argument structure counts as cancelled (2026-11-25)', None,
                _closed_dialog, None))

# --- look: PowerBuilder flat themes (roadmap G1) ----------------------------------------------------------------------
# PowerBuilder 2022 build 1878 has no ApplyTheme function: a theme is a design-time property of the application object
# (themepath / themename).  Off by default; PB_THEME="Flat Design Grey" (Blue, Dark, Silver) in the environment of the
# generator turns it on; the matching folder of the IDE's `theme` directory then has to be copied to <program>\theme.
import os
if os.environ.get('PB_THEME'):
    def _theme(text):
        marker = 'string appname = "traderappv1"\r\n'
        i = text.find(marker)
        if i < 0:
            return text, 0
        j = i + len(marker)
        add = 'string themepath = "%s"' % os.environ.get('PB_THEME_PATH', 'theme') + chr(13) + chr(10) + 'string themename = "%s"' % os.environ['PB_THEME'] + chr(13) + chr(10)
        return text[:j] + add + text[j:], 1
    PATCHES.append(('traderappv1', 'sra', 'UI theme (design-time application property)', None, _theme, 1))

# --- security (roadmap D1): the SQL login is no longer fixed to `sa` ---------------------------------------------------------
# Every connection of the program was made as `sa` (11 places).  The login now comes from the global gs_dblogin, which is
# "sa" unless the file dblogin.txt in the program folder names another login (its password stays the one of the settings
# file, as before).  Without the file nothing changes.  With a database-scoped login (db_owner of the shop database, no
# server rights) a flaw or a mistake in the program can no longer reach other databases, xp_cmdshell or the server
# configuration; what needs server rights (restore from inside the program, SQL Agent jobs) is then done by an
# administrator.  See docs/STATUS.md for the measured effect.
PATCHES.append(('*', '*', 'connect as gs_dblogin instead of a fixed sa', r'\.logid = "sa"', '.logid = gs_dblogin', None))
PATCHES.append(('traderappv1', 'sra', 'global gs_dblogin',
                r'(?m)^(global variables\r?\n)', '\\1string gs_dblogin = "sa"\r\n', 1))
_LOGIN = [
    'integer li_loginfile',
    'string ls_dblogin',
    'li_loginfile = fileopen("dblogin.txt", linemode!, read!)',
    'if li_loginfile > 0 then',
    '\tfileread(li_loginfile, ls_dblogin)',
    '\tfileclose(li_loginfile)',
    '\tls_dblogin = trim(ls_dblogin)',
    '\tif ls_dblogin <> "" then',
    '\t\tgs_dblogin = ls_dblogin',
    '\tend if',
    'end if',
]
PATCHES.append(('traderappv1', 'sra', 'read dblogin.txt before the first connection',
                r'(?m)^(if af_get_app_setting\(\) < 0 then)',
                '\r\n'.join(_LOGIN) + '\r\n\\1', 1))

# --- fiscalization: read the answer (roadmap C1) -----------------------------------------------------------------------------
# The program sent `S<code>` / `R<code>` to the fiscalization application and never looked at the answer ("1" = fiscalized,
# "0" = failed, nothing = not reachable / unknown request), so a refused or failed fiscalization went unnoticed.  Now an
# answer other than "1" is written to fiscal.log (program folder) and shown once, as the connection errors already were.
# The invoice itself is unchanged: it stays saved and can be fiscalized later from the File menu.
_FISCAL_BLOCK = re.compile(r'(?m)^([ \t]*)if my_socket\.of_send\(lul_mysocket, (\w+)\) then[ \t]*(\r?)\n'
                           r'[ \t]*my_socket\.of_recv\(lul_mysocket, ls_temp\)[ \t]*\r?\n[ \t]*end if[ \t]*\r?\n')


def _fiscal_reply(text):
    def repl(m):
        ind, var, cr = m.group(1), m.group(2), m.group(3)
        what = 'sale' if var == 'ls_saleinvcode' else 'sale return'
        lines = [
            'ls_temp = ""',
            'if my_socket.of_send(lul_mysocket, %s) then' % var,
            '\tmy_socket.of_recv(lul_mysocket, ls_temp)',
            'end if',
            'if left(trim(ls_temp), 1) <> "1" then',
            '\tinteger li_fiscallog',
            '\tli_fiscallog = fileopen("fiscal.log", linemode!, write!, lockwrite!, append!)',
            '\tif li_fiscallog > 0 then',
            '\t\tfilewrite(li_fiscallog, string(today(), "yyyy-mm-dd") + " " + string(now(), "hh:mm:ss") + " %s " + %s + " not fiscalized, answer: [" + trim(ls_temp) + "]")' % (what, var),
            '\t\tfileclose(li_fiscallog)',
            '\tend if',
            '\tmessagebox("Fiscalization", "The %s invoice (" + %s + ") was saved but the fiscalization application did not confirm it (answer: [" + trim(ls_temp) + "]).~r~nIt can be fiscalized later from the File menu.", exclamation!)' % (what, var),
            'end if',
        ]
        return ''.join(ind + l + cr + '\n' for l in lines)
    return _FISCAL_BLOCK.subn(repl, text)


PATCHES.append(('f_fiscalizesaleinvoice', 'srf', 'read the fiscalization answer', None, _fiscal_reply, 1))
PATCHES.append(('f_fiscalizesrinvoice', 'srf', 'read the fiscalization answer', None, _fiscal_reply, 1))

# --- menu item order (found by comparing every menu of the classic and the rebuilt program) ----------------------------------
# The items of the base menu m_mainmenu that follow `File`, and the separator and Exit inside File, carry the
# ShiftToRight property in the original (PowerBuilder places a descendant's new items before such items; Change User
# stays first); the compiled class does not show it, so the rebuilt program appended them instead: `Item` came after
# `Help`, Exit sat above a sheet's File items, and the user-rights code, which hides menu items BY POSITION, hid and
# showed the wrong ones.
_SHIFT = ('m_purchase', 'm_sales', 'm_transactions', 'm_reports', 'm_basicdata', 'm_maintenance', 'm_manage',
          'm_e-prescription', 'm_patientmanagement', 'm_activities', 'm_window', 'm_help', 'm_-f1', 'm_exit')


def _menu_shift(text):
    count = 0
    for name in _SHIFT:
        pat = re.compile(r'(?m)^(on ' + re.escape(name) + r'\.create\r?\ncall super::create(\r?)\n)')
        text, n = pat.subn(lambda m: m.group(1) + 'this.shifttoright = true' + m.group(2) + '\n', text)
        count += n
    return text, count


PATCHES.append(('m_mainmenu', 'srm', 'ShiftToRight on the base menu items (menu order and position-based rights)', None,
                _menu_shift, len(_SHIFT)))

# --- run-time errors are written to a log (roadmap I4) ------------------------------------------------------------------
# Without a systemerror script PowerBuilder shows "Application terminated" and stops.  The script keeps that for users
# (same box, then halt) and first appends the error to errors.log in the program folder.  During the self test the
# error is handed to the test window instead, which goes on with the next window.
PATCHES.append(('traderappv1', 'sra', 'systemerror: log run-time errors; the self test continues after one',
                r'(?m)^(event close;)',
                'event systemerror;string ls_text\r\n'
                'integer li_file\r\n'
                'ls_text = "Error: " + error.text + " at line " + string(error.line) + " in " + error.objectevent '
                '+ " event of object " + error.object + "."\r\n'
                'li_file = fileopen("errors.log", linemode!, write!, lockwrite!, append!)\r\n'
                'if li_file > 0 then\r\n'
                '\tfilewrite(li_file, string(today(), "yyyy-mm-dd") + " " + string(now(), "hh:mm:ss") + " " + gs_localcomputername '
                '+ " user " + string(gl_usercode) + " | (R" + string(error.number, "0000") + ") " + ls_text)\r\n'
                '\tfileclose(li_file)\r\n'
                'end if\r\n'
                'if isvalid(w_selftest) then\r\n'
                '\tw_selftest.wf_error(ls_text)\r\n'
                '\treturn\r\n'
                'end if\r\n'
                'messagebox("PowerBuilder application execution error (R" + string(error.number, "0000") + ")", '
                '"Application terminated.~r~n~r~n" + ls_text, stopsign!)\r\n'
                'halt\r\n'
                'end event\r\n\r\n\\1', 1))

# this one has no Packing branch
PATCHES.append(('w_arg_stockinbackdate', 'srw', _WHAT, _HEAD,
                r'\1if isnull(this.is_stringparam) or (this.is_stringparam <> "C" and this.is_stringparam <> "L") then\2', 1))

# --- configurable database login: the one call that still named sa (2026-11-28) ----------------------------------------
# The Crystal Reports viewer (opened by no menu item of this site) logged on as "sa"; it follows gs_dblogin like the rest.
PATCHES.append(('w_crystal_report_viewer', 'srw', 'Crystal viewer logs on with the configured database login',
                r'"waseela_dsn", gs_dbname, "sa", gs_password', '"waseela_dsn", gs_dbname, gs_dblogin, gs_password', 1))

# --- report argument windows: "Value required for this item" on Ok (2026-11-27, also in the classic program) --------------
# The Ok button of the two argument-window ancestors runs AcceptText on the drop-down `dw_control` even in a descendant
# that hides it; its column is required and empty (d_arg_supp: Supplier Wise Purchase Detail with "All" ticked), so a box
# about a field nobody can see comes before the report.  A hidden drop-down is now left alone.  Nested ifs: PowerScript
# evaluates both sides of `and`.
for _w in ('w_listarguments', 'w_arguements'):
    PATCHES.append((_w, 'srw', 'Ok leaves a hidden argument drop-down alone (spurious "Value required for this item")',
                    r'(?m)^if parent\.dw_control\.accepttext\(\) = 1 then(\r?\n)\tparent\.dw_control\.setfocus\(\)'
                    r'\r?\nend if',
                    r'if parent.dw_control.visible then\1\tif parent.dw_control.accepttext() = 1 then\1'
                    r'\t\tparent.dw_control.setfocus()\1\tend if\1end if', 1))

# --- closing a purchase window without saving: the rollback is guarded (2026-12-04) ------------------------------------------
# Answering "No" to "Do You want to save changes" ran `rollback USING this.it_transobject` unguarded in these six windows;
# when the window had not created its transaction object yet (closed while still opening) that stopped the program with
# "Null object reference".  The rollback now runs only on a valid transaction object.
for _w in ('w_purchase', 'w_advancepurchase', 'w_importedpurchase', 'w_purregister', 'w_proformapurchase',
           'w_goods_recieveable_note'):
    PATCHES.append((_w, 'srw', 'closequery: rollback only on a valid transaction object',
                    r'(elseif li_yesno = 2 then)(\r?\n)\t\trollback USING this\.it_transobject;',
                    r'\1\2\t\tif isvalid(this.it_transobject) then\2\t\t\trollback USING this.it_transobject;\2\t\tend if', 1))
