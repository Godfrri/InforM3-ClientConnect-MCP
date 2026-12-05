---
name: m3-client-query
description: Query a customer's Infor M3 data through the local m3-local MCP server (EXPORTMI/Select, read-only) using the user's own .ionapi tenant files. Use when the user asks to look up, find, count, list, export or check data in a specific customer's M3 environment (e.g. "on ACME TST, which items have no planner?", "how many open orders does ACME PRD have?", "give me all customers in ACME PRD in Excel"), or asks which M3 tenants are available locally. Also use when the user asks how or why M3 behaves: what a program does, which program sets a field or status, why an order or transaction ended up the way it did.
---

# M3 client query (local, EXPORTMI)

Tools come from the `m3-local` MCP server: `list_tenants`, `check_tenant`, `m3_fields`, `m3_indexes`, `m3_select`, `m3_export`, and for M3 source code `m3_source_find`, `m3_source_search`, `m3_source_read`, `m3_source_table_use`.
They only read M3: data through `EXPORTMI`, and index definitions through `MRS001MI/LstLogicalFiles`. `m3_export` also saves the rows to an Excel file in the user's Downloads folder (section 9). The server holds the credentials. Never try to open `.ionapi` files yourself.
Everything here works with m3-local alone. M3 source code is an optional extra. The `m3_source_*` tools read the M3 Business Engine source export when there is one on this machine, and answer "No M3 source export" when there isn't. Another M3 source-code tool (an MCP server with M3 source) may be connected too. Use whichever is there (section 10), and skip source without comment when neither is.

## 0. If the m3-local tools are missing

If you can't see `list_tenants` and the other tools, the m3-local server isn't running. Don't switch to another M3 server, and don't read `.ionapi` files to call M3 another way. The user doesn't need to install Node.js: if the computer has no Node.js 20 or later, m3-local downloads its own copy the first time it starts. Tell the user to:
1. Wait a minute if this is the first start (the download is about 35 MB), then open `/mcp`, choose m3-local and pick Reconnect. In the desktop app, quit it completely and open it again. An interrupted download continues where it stopped.
2. If it still fails, look at the error shown for m3-local in `/mcp`. If the Node.js download is blocked (proxy, firewall), they can install Node.js 20 or later themselves (`winget install OpenJS.NodeJS.LTS` or https://nodejs.org) and restart Claude, or set the environment variable `M3_NODE` to the full path of a node executable.
3. If m3-local's files keep disappearing, antivirus may be removing them.

A sign-in prompt for some other MCP server has nothing to do with m3-local. m3-local never needs a sign-in.

## 1. Pick the tenant

1. Call `list_tenants`. Match the user's customer **and** environment (TST/TRN/DEV/PRD) to one alias.
2. If nothing matches, or more than one does, ask the user which alias. Never guess. Never reuse a tenant from earlier work unless the user names it again.
3. If the tenant shows a `problem` (file missing, not a Backend Service file), tell the user and stop.
4. **Start every answer with `Tenant: <alias> (<ENV>)`.**

### First run: no tenant registry yet

If `list_tenants` says there's no tenant registry yet, offer to set it up with the user:
1. Ask where their Backend Service `.ionapi` files are, one file per M3 environment. You may look for file names ending in `.ionapi` in the folders they point to, but never open, read or copy the files.
2. Suggest an alias for each file in the form `CUSTOMER-ENV` (e.g. `ACME-TST`, `ACME-PRD`), plus a `customer` name. Let the user confirm or change them.
3. Write the registry at the path the error message shows (normally `%USERPROFILE%\.m3-tenants\tenants.json`), using forward slashes in paths:
   `{"tenants": {"ACME-TST": {"file": "C:/Users/you/keys/acme-tst.ionapi", "customer": "Acme"}}}`
   `file` may also be relative to the registry's folder, or start with `~` or `%USERPROFILE%`.
4. Call `list_tenants` again and report any tenant with a `problem`.

If a call fails with a network message (can't reach the host, SSL interception, proxy), pass on the hint in the error. These are machine or network settings, not M3 errors.

## 2. Production tenants

`isProduction: true` covers PRD and UNKNOWN. You don't ask for permission in chat and there's no flag to pass: before a call reaches a production tenant, the user is asked to confirm with one click in their app (the app's permission prompt, a T3 Code approval card, or Claude Code's dialog; a system dialog only as a last resort). It shows the tenant and the exact request. One yes covers that tenant until the user's next message, so the first production call in each message may wait while the user answers. Make that first production call on its own, not in parallel with others, so the user is asked once.
- If a call comes back declined (in the app's prompt or the popup), unanswered, or "no popup could be shown", stop. Tell the user, and don't retry, switch to another tenant, or look for another route to the data. They can allow it in their next message.
- Before the first production call, say in one line what you're about to read, so the question isn't a surprise.
- Never call `m3_message_started` or `m3_permission_check`. Only the plugin's hooks call them, and the server ignores calls from Claude.
- Never change a tenant's `environment`, or add, rename or repoint aliases in `tenants.json`, to get around the popup. Do it only when the user explicitly asks, and tell them that a tenant once seen as production keeps asking until Claude Code restarts.
- On production, keep `max_records` small and filter on key fields.

## 3. Find the table and fields

- Know the table? Run `m3_fields(tenant, table)` to get exact field names (6 chars: 2-char prefix + 4-char name, e.g. `MMITNO`).
- Need an index? Run `m3_indexes(tenant, table)`. It lists every index (e.g. `MITTRA00`) with its key fields in order. See the index suffix rules in section 4.
- Not sure which table holds the data? Start from the common tables in section 7 and confirm with `m3_fields`. If M3 source is available, use it to find the table: `m3_source_find` with words of its description (`kind: table`), or a source-code tool (for example one with `m3_table_impact` or `m3_search_source`).
- Asked *why* M3 behaved a certain way? The data tools show what the data says, not what the code does. Check the code too (section 10). Without source, give the data-based explanation and say it hasn't been checked against M3 source.
- Company: EXPORTMI uses the API session's company, **not** the where clause. To query another company, pass `company` (CONO) and, if needed, `division`. `check_tenant` shows the session's default company (`company`); the default division isn't readable through EXPORTMI.

## 4. Write the query (EXPORTMI rules)

`FIELD1, FIELD2 from TABLE where FIELD = 'value' and FIELD2 > 10`

- No `SELECT` keyword. The query starts with the field list.
- `from` and `where` must be **lowercase**. (An uppercase `WHERE` is ignored by M3 and returns the whole table, so the server rejects it.)
- One table per query. No joins, `group by`, `order by` or sub-queries.
- Put spaces around operators: `MMSTAT = '20'`, not `MMSTAT='20'`.
- Operators: `= < > <> != <= >=`. No `LIKE`, `IN`, `BETWEEN`, `IS NULL` and no brackets.
- Join conditions with `and` / `or`. In a select they're evaluated **left to right** (no precedence, no brackets).
- Never filter on company (`OACONO = 200`). EXPORTMI always reads the session company, so the server rejects it. Use the `company` parameter.
- Quote string values in single quotes. Values with spaces are fine inside quotes. An empty value is `''`. Names with an apostrophe (O'NEILL) can't be matched reliably; filter on another field.
- `*` returns all fields that fit in 3,985 characters per row. It isn't allowed with an index suffix. Prefer naming the fields.
- `count(*) from TABLE [where …]` counts rows in the session company; `count(#)` counts across all companies. Counts run as SQL:
  - No `or` (the server rejects it, because the company filter would bind to the last condition only). Run one count per value and add them.
  - No index suffix, and nothing else before `from`.
  - No authority filtering, so a count can be **higher** than the rows a select returns.
- Index suffix: `MITMAS00` reads table MITMAS through index 00. Then:
  - Get the keys from `m3_indexes` (or section 7 for the common ones). Don't guess them.
  - The where fields must be a leading part of that index's keys, with no gaps (`SP02502`). The company key (`xxCONO`) is implied, so don't write it.
  - Pick an index whose first key is `xxCONO`. A few start with another field, such as `MBLMTS` in MITBAL11. Skip those.
  - Use full 6-character field names (`MMITNO`, not `ITNO`).
  - Use one on big tables whenever your filter matches an index.
- Rows are capped by `max_records` (default 100, max 10,000). If `truncated` is true, say so. Then narrow the filter, use `count(*)` for totals, or `m3_export` when the user wants the whole list (section 9).
- Rows the service user isn't authorized for (division, facility, warehouse) are silently left out of a select. Mention this if totals look low.

Examples:

```text
MMITNO, MMITDS, MMSTAT from MITMAS where MMSTAT = '20'
OKCUNO, OKCUNM from OCUSMA where OKCUNM = 'ACME LTD'
count(*) from OOHEAD where OAORST < '77'
MBITNO, MBWHLO, MBSTQT from MITBAL where MBWHLO = 'A01' and MBSTQT > 0
MMITNO, MMITDS from MITMAS00 where MMITNO = 'ABC123'
MMITNO, MMRESP from MITMAS where MMRESP = ''
MTRGDT, MTTTYP, MTTRQT, MTWHSL from MITTRA00 where MTWHLO = '100' and MTITNO = 'ABC123' and MTRGDT >= 20260101
```

Another company: `m3_select(tenant, "OAORNO, OACUNO from OOHEAD where OAORST = '22'", company: "200")`.

Big tables (e.g. MITMAS, MITBAL, MITTRA, MITALO, OOLINE, MHDISH, MHDISL, FGLEDG, FSLEDG, FPLEDG) are scanned in full unless the filter uses an index. Filtering one without an index also writes a warning entry to the customer's M3 log. On production, run `m3_indexes` first and use an index whose leading keys match your filter. If none fits, ask before scanning. Start with `count(*)` or a small `max_records`.

## 5. More than one table

Run one query per table, then combine the results yourself. Example: get the order lines from OOLINE, then look up item names in MITMAS for the item numbers you found. Keep each query filtered.

To find the orders behind an item's stock in a warehouse, start from tables keyed by warehouse + item and then follow the order numbers:
- `MITPLO00`: planned demand and supply (order category, order number, quantity, date).
- `MITALO00`: allocations, by location.
- `OOLINE21`: customer order lines.
- `MITTRA00`: transactions, filtered by date.

## 6. Errors

| Code | Meaning | What to do |
|---|---|---|
| `XO_1145` | Service account may not run the table's browse program | Tell the user. An M3 admin must grant access. Try another table. |
| `XBP0002` | Table has no browse program in MNS120 | EXPORTMI can't read it. Tell the user. |
| `S_01229` | Internal table | Not readable via EXPORTMI. |
| `S_00005` | No such table | Check the name. |
| `S_01775` | More than 10,000 rows | Filter on index keys, use an index suffix, or `count(*)`. |
| `SP02502` / `S_00403` | Where fields don't fit the chosen index | Use the index's leading key fields, or drop the suffix. |
| `WIND703` | Index doesn't exist | Drop the suffix or use another index. |
| "Query rejected before sending" | Broke a rule above | Fix the query and retry. |
| Login failed (HTTP 400/401) | `.ionapi` credentials wrong or revoked | Tell the user. Don't retry in a loop. |
| `m3_indexes` refused (e.g. not authorized for MRS001MI) | Service account can't read index metadata | Use the keys in section 7, or query without a suffix after checking with the user on production. |

## 7. Common tables (prefix and main index)

Index keys are listed without the leading company key (CONO), which is implied. These are standard M3. A customer can add their own indexes, so run `m3_indexes` for anything not listed here.

| Table | Prefix | Holds | Main index: keys after CONO |
|---|---|---|---|
| MITMAS | MM | Item master | 00: ITNO |
| MITBAL | MB | Item/warehouse balance | 00: WHLO, ITNO · 10: ITNO, WHLO |
| MITLOC | ML | Stock per location/lot | 00: WHLO, ITNO, WHSL, BANO, CAMU, REPN |
| MITTRA | MT | Stock transactions | 00: WHLO, ITNO, RGDT, RGTM, TMSX · 30: TTYP, RIDN, RIDL, … |
| MITALO | MQ | Allocations | 00: WHLO, ITNO, WHSL, BANO, CAMU, TTYP, RIDN, … · 10: TTYP, RIDN, RIDO, RIDL, … |
| MITPLO | MO | Planned demand and supply | 00: WHLO, ITNO, PLDT, TIHM, ORCA, RIDN, … |
| MITFAC | M9 | Item/facility | 00: FACI, ITNO |
| MITWHL | MW | Warehouses | 00: WHLO |
| OCUSMA | OK | Customers | 00: CUNO |
| CIDMAS | ID | Suppliers | 00: SUNO |
| CIDVEN | II | Supplier details | 00: SUNO |
| OOHEAD | OA | Customer order head | 00: ORNO |
| OOLINE | OB | Customer order lines | 00: ORNO, PONR, POSX · 21: WHLO, ITNO, ORNO, … · 80: ITNO, ORNO, … |
| MPHEAD | IA | Purchase order head | 00: PUNO |
| MPLINE | IB | Purchase order lines | 00: PUNO, PNLI, PNLS |
| MWOHED | VH | Manufacturing order head | 00: FACI, PRNO, MFNO |
| MHDISH | OQ | Delivery head | 00: INOU, DLIX |
| MHDISL | UR | Delivery lines | 00: DLIX, RORC, RIDN, RIDL, RIDX |
| FGLEDG | EG | General ledger | 00: DIVI, YEA4, JRNO, JSNO |
| FSLEDG | ES | Accounts receivable | 00: DIVI, YEA4, JRNO, JSNO |
| FPLEDG | EP | Accounts payable | 00: DIVI, YEA4, JRNO, JSNO |
| CSYTAB | CT | System tables (constants) | 00: DIVI, STCO, STKY, LNCD |

Field names = prefix + 4-char field, e.g. `OAORNO` (order number in OOHEAD), `OBITNO` (item in OOLINE). In a where clause use the full name (`MBWHLO`, not `WHLO`). Confirm with `m3_fields` before relying on a field.

## 8. Data handling

Query results are sent to Claude. Fetch only what the question needs: name the fields, filter, and keep `max_records` small. Avoid personal data (names, addresses, bank details) unless the user asks for it.

## 9. Lists and Excel files

When the user wants a list, a spreadsheet, an Excel file, "all" of something, or more than about 100 rows, use `m3_export` instead of `m3_select`. Never build the file yourself with Python, a script or another tool.
- Same query rules, tenant choice and production approval as `m3_select`. `count(*)` isn't allowed; use `m3_select` for counts. Run a `count(*)` first if the list could be over 10,000 rows.
- Name the fields the user will want to read (number, name, status...) rather than `*`. Pass `file_name` when a plain name helps (e.g. `Open orders May`). Otherwise the file is called `<tenant> <table> <date> <time>.xlsx`.
- The server writes the `.xlsx` into the user's Downloads folder (or `M3_EXPORT_DIR`) and never overwrites a file. The rows don't come back to you: you get `file`, `rowCount`, `truncated`, `columns` and a `preview` of the first 5 rows.
- Reply with the full file path as a link, the row count, and what the file holds. If `truncated` is true or there's a `note`, pass it on. To summarise the list (totals by status, by country), run `count(*)` queries; don't fetch the rows again with `m3_select`.

## 10. M3 source code

The `m3_source_*` tools read the M3 source export on this machine. They need no tenant and no production approval, and send nothing to M3. They show what the code does. For a "why" question, combine them with the data tools, which show what the data says.

| Question | Call |
|---|---|
| Does a program or table exist? What is it? Which program does a task? | `m3_source_find` with a name or words of a description. Infor abbreviates order types: CO, PO, MO, DO. |
| What does a program do? Which tables does it change? | `m3_source_read(name)` for the overview, then `method` or `start_line`/`end_line` for the code |
| What sets field F of table T (e.g. an order status)? | `m3_source_table_use(table, field)` |
| Who calls a program or class? Where is a message raised? | `m3_source_search`, e.g. `"OIS100"` with the quotes, a class name, a message id |

- Name a program, table or method only after a tool has shown it to you. If `m3_source_find` doesn't find it, say so rather than guess a similar name.
- Cite the file and line for each statement about behaviour, e.g. `MVX/pgm/OIS100.java:10304`. Quote only the lines you need: the source is Infor-confidential.
- A field can also change inside a called program (a Fnc or MI class) or through a whole-record copy (`setRecord`). If `m3_source_table_use` shows no setter where you expect one, follow the callers with `m3_source_search`.
- The overview's `modifications` list Infor's fixes and enhancements with dates (yymmdd). Check them when a behaviour looks like a known defect.
- The export is one M3 version (`m3Version`, e.g. M3BE_16.0_ALL). Say so when the customer may run another version, or has their own modifications.
- `MVX` is the base code. MSE, MPT and the other components hold country versions of some files. Read the base unless the customer runs that country's version.
- If another M3 source-code tool is also connected, either can answer. When one says a program doesn't exist, check the other.
- m3-local builds the search index in the background when it starts (about half a minute, the first time and after the export changes). A source call made before it is ready waits for it; later calls are fast.
