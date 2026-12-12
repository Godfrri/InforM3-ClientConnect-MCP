---
name: m3-client-query
description: Query a customer's Infor M3 data through the m3-local plugin (read-only EXPORTMI/Select; the tools run on the m3-local service) using the user's own .ionapi tenant files. Use when the user asks to look up, find, count, list, export or check data in a specific customer's M3 environment (e.g. "on ACME TST, which items have no planner?", "give me all customers in ACME PRD in Excel"), or asks which M3 tenants are available. Also use when the user asks how or why M3 behaves: what a program does, which program sets a field or status, why an order or transaction ended up the way it did. Also use for M3 integration problems in MEC / Enterprise Collaborator (IEC) and ION: failed or stuck messages, BODs, agreements, data flows, ION mappings and scripts, deployed mappings; for Data Lake SQL and its tables, Document Management documents, M3 API read transactions, Infor OS users, roles and audit log, and comparing items or rows between tenants. Also for tenant health ("is anything broken?"), M3 batch jobs, M3 security and explaining a setting.
---

# M3 client query (m3-local, EXPORTMI)

Tools come from the `m3-local` plugin (its MCP server on the user's PC sends them to the m3-local service, where they run): `list_tenants`, `check_tenant`, `m3_fields`, `m3_indexes`, `m3_select`, `m3_export`, for M3 source code `m3_source_find`, `m3_source_search`, `m3_source_read`, `m3_source_table_use`, for integrations the `iec_*` tools (Enterprise Collaborator, section 11), and `ion_config`, `ion_errors`, `ion_tracking`, `datalake_query`, `idm_search`, `idm_document`, `m3_api_read`, `m3_api_info` (section 12).
They only read M3: data through `EXPORTMI`, and index definitions through `MRS001MI/LstLogicalFiles`. `m3_export` also saves the rows to an Excel file in the user's Downloads folder (section 9). m3-local keeps the credentials on the user's PC. Never try to open `.ionapi` files yourself.
Everything here works with m3-local alone. The `m3_source_*` tools read the M3 Business Engine source export that the m3-local service holds (nothing to set up on the user's PC). They answer that no export is available, or that the user's license doesn't include them, when they can't be used. Another M3 source-code tool (an MCP server with M3 source) may be connected too. Use whichever is there (section 10), and skip source without comment when neither is.

## 0. If the m3-local tools are missing

If you can't see `list_tenants` and the other tools, the m3-local server isn't running. Don't switch to another M3 server, and don't read `.ionapi` files to call M3 another way. The user doesn't need to install Node.js: if the computer has no Node.js 20 or later, m3-local downloads its own copy the first time it starts. Tell the user to:
1. Wait a minute if this is the first start (the download is about 35 MB), then open `/mcp`, choose m3-local and pick Reconnect. In the desktop app, quit it completely and open it again. An interrupted download continues where it stopped.
2. If it still fails, look at the error shown for m3-local in `/mcp`. If the Node.js download is blocked (proxy, firewall), they can install Node.js 20 or later themselves (`winget install OpenJS.NodeJS.LTS` or https://nodejs.org) and restart Claude, or set the environment variable `M3_NODE` to the full path of a node executable.
3. If m3-local's files keep disappearing, antivirus may be removing them.

A sign-in prompt for some other MCP server has nothing to do with m3-local. m3-local never needs a sign-in.

### License key

m3-local needs a license key from Godfrri. It reads the key from the environment variable `M3_LICENSE_KEY` if that is set, then from `license.txt` next to `tenants.json` (where the installer saves it), then from a `"license"` entry in `tenants.json`. If a tool answers that no license key was provided, tell the user to ask Godfrri for a key and put it in `license.txt` (one line), or run the install line again (it asks for the key), then restart Claude. If it answers that the key is not in the expected format, not recognised, disabled or expired, tell them to ask Godfrri for a new key and replace the old key in `license.txt` with it; m3-local uses it from the next call. A key belongs to the Claude account that used it first. If a tool answers that the key is in use by another Claude account, tell the user to ask Godfrri for their own key (or, if they changed Claude accounts, to ask him to free the key). If it answers that m3-local couldn't find which Claude account they're signed in with, tell them to sign in to Claude and try again. If it answers that this version of m3-local can't check the account, tell them to run the install line again and restart Claude. Never delete or overwrite `license.txt` or a `"license"` entry, including when you set up or change tenants. Never ask the user to paste the key into the chat, and never repeat a key you have seen.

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

If a call fails with a network message, pass on the hint in the error; it isn't an M3 error. A hint about the user's own machine (can't reach the host, SSL interception, proxy, VPN, `NODE_EXTRA_CA_CERTS`) is a setting on their PC or network. "The m3-local service couldn't reach ..." means the service in Google Cloud couldn't reach the tenant, often because the tenant only accepts known IP addresses or a VPN: nothing on the user's PC fixes it, so tell them to contact Godfrri. "m3-local's server can't be reached" is the user's own connection to the service (their network may block `*.run.app`); "switched off right now" means Godfrri has turned the service off.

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

The `m3_source_*` tools read the M3 source export the m3-local service holds. They need no tenant and no production approval, and send nothing to M3. They show what the code does. For a "why" question, combine them with the data tools, which show what the data says.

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
- The m3-local service loads the search index when it starts. The first source call after the service has been idle can take about a minute; later calls are fast.

## 11. Integration (MEC/IEC) problems

The `iec_*` tools read the tenant's Infor Enterprise Collaborator (IEC, the cloud MEC) with the same tenant and the same production approval. They only read: they can't retry, reprocess, terminate or change anything. If the user asks for one of those, tell them to do it in the Enterprise Collaborator admin pages.

Follow the trail, and say at each step what you found:
1. **Find the message.** `iec_messages` (failed by default), narrowed with `agreement` or `partner`. With a document or tracking id from the user, go straight to `iec_message` with `id_type`.
2. **Read it.** `iec_message` gives the status, the timeline (which step failed), the log lines that show problems, the files, and the agreement with the **mapping name and version that ran**. Several versions of a mapping can be Active; the version here is the one that ran.
3. **Look closer, if needed.** `iec_message_logs` for every log line (`min_level`, `grep`). `iec_message_file` for the content: `rcv` is what arrived, `xmltrans.0` what the mapping produced. Grep for the value in question rather than reading the whole file.
4. **Read the mapping.** `iec_mapping_source` with that name and version. Start with the overview (steps in order, M3 API programs, the mapping's own functions), then grep the failing step, e.g. `OIS100MI|AddBatchLine`, or a function such as `class FSetPrice`. Explain the logic in plain words and cite line numbers.
5. **Go into M3.** For an M3 API error, find the MI program and the transaction's code with the `m3_source_*` tools (section 10), and check the data with `m3_select` (sections 3-4).
6. **Past MEC.** If MEC sent the BOD fine but the target never got it, follow it in ION (section 12): `ion_errors` for ION's failed messages, `ion_tracking` for where the message went, `ion_config` for the data flow, ION mapping or script in between.

Other questions:
- "What does this mapping do?", even if nothing has run through it yet: `iec_mapping_source` (published mappings only).
- "Which mappings call OIS100MI/AddBatchLine?": `iec_mapping_api_calls`.
- "Which mapping and version does agreement X run, and how does it detect messages?": `iec_agreements`, first with `name`, then with `id`.
- "Nothing arrives" or no message to start from: `iec_channels` (a channel that isn't RUNNING), and `iec_event_logs` for the time it should have happened (UTC, up to 7 days).

Notes:
- Mappings saved in the Mapper but never published can't be read. Say so, and offer the published version.
- Message contents and logs are business data and go to Claude, like query rows. Read only the parts the question needs.
- If a tool says the service account can't read Enterprise Collaborator, pass that on with the user it names: the customer's Infor OS admin has to give that user read access. The M3 tools still work.
- Message times are UTC.

## 12. ION, Data Lake, documents and M3 API reads

Same tenant and production approval as the other tools; all of them only read.

| Question | Call |
|---|---|
| Which ION flow carries this document? Is it active? What does it do, step by step? | `ion_config` kind `dataflow` (list with `contains`, then `name`) |
| What does this ION mapping or script do? | `ion_config` kind `mapping` (XSLT overview, then `grep`) or `script` (the Python code) |
| What does this API flow do? Which APIs does it call? | `ion_config` kind `api_flow` (list, then `name` for its endpoint and steps; `grep` for its JQ and expressions). It never runs the flow |
| Is the connection point set up and running? | `ion_config` kind `connection_point` (credentials are masked) |
| Why did ION reject a BOD? | `ion_errors` (filter by `document`, `sent_from`, window), then `id` with `content: true` |
| Did ION receive and route the message? What did it contain? | `ion_tracking` with `from`/`to` (UTC) and `source`, or `message_id` alone for its route (oldest first), then `payload: true` |
| Did order 1234's BOD go through ION? Who sent it, where did it go? | `ion_tracking` `documents: true` with `document` (`Sync.SalesOrder` or `SalesOrder`) and `document_id`, then `message_id` alone for its route, `payload: true` for the BOD |
| Data EXPORTMI can't give: joins, history, aggregates | `datalake_query` (one SELECT; fields **without** the table prefix: `SELECT ITNO, ITDS FROM MITMAS`) |
| Was a document (invoice, confirmation PDF) created and stored? | `idm_search` with an XQuery (`/MDS_GenericDocument[@MDS_id1 = "100"]`; `entities: true` lists types), then `idm_document` to save the file |
| What does an M3 API return for this record, as an integration sees it? | `m3_api_info` for the fields, then `m3_api_read` (only Get/Lst/Sel/Search transactions) |
| Which Data Lake table and columns hold this? Is the table being updated? | `datalake_catalog` (`contains`, then `name` for fields; `fields_contains` to narrow), before `datalake_query` |
| What breaks if I change this connection point, mapping or script? | `ion_config` with `name` and `where_used: true` |
| Which workflows are active? Who holds this workflow's task? Any ION alarms? | `ion_workflows` view `active`, `tasks` / `task` with an id, or `alarms` |
| Why can't this user see or do X? Which roles do they have? | `os_users` view `find` (name or user name), then `user` with the id; `roles` lists each application's roles |
| Who changed this user, role or setting, and when? | `os_audit` (window ≤ 31 days, default 24 h; `entity_type`, `entity_id`, `transaction`, `user`) |
| Which APIs does this tenant expose? Is there an API for X? | `gateway_catalog` (suites, then `suite` with `contains`) |
| It works in TST but not in PRD: what differs? | `compare_config` with `tenant` (production first), `other_tenant`, `kind` and `name` |
| Did the mapping change between two versions? | `compare_config` `kind: mec_mapping` with `tenant`, `version` and `other_version` and no `other_tenant` (`iec_mappings` lists the versions) |
| Is anything broken on this tenant? | `tenant_health` (`hours`, default 24), then drill in with `iec_messages`, `ion_errors`, `m3_jobs` or `os_audit` |
| Are the settings in PRD the same as in TST? | `compare_m3` with the same `query` on both tenants (production first) |
| What does this setting do? | `m3_setting_explain` with a `query` that finds the record (e.g. one `OOTYPE` row) |
| Did the job run? Which jobs failed? | `m3_jobs` view `submitted` (`problems_only: true`), `scheduled`, or `log` with `job_number` |
| Who can run this program? What can this user or role do? | `m3_security` view `program`, `user` or `role` |

Recipes:
- "Is anything broken?": `tenant_health` first. Each part reports counts and examples, not a verdict; a part that says `error` couldn't be read, the others still answer. Then drill into what it shows.
- "Why is PRD different?": `compare_m3` for M3 configuration rows, `compare_config` for flows, mappings and scripts. Put the production tenant first; both tenants go through the production approval.
- "What does this setting do?": `m3_setting_explain` for the record, then `m3_source_read` on a program it names to see how the value is used.
- "Did the job run?": `m3_jobs` `submitted` with `since`, or `scheduled` for the outcome of each schedule's last run (`possibleOutcomes` when M3 can't tell which of several schedules queued a job), then `log` for a failed job. Times are M3 server time, for one company: the service user's default company unless `company` is given (also for `tenant_health`'s M3 jobs part).
- "Who can run X?": `m3_security` `program` with the program code; power users can run everything without a record.
- `excel: true` on `iec_messages`, `ion_errors`, `ion_tracking`, `os_audit`, `os_users` (find) and `m3_jobs` saves long lists to Excel like `m3_export`.

Notes:
- Times for `ion_errors` and `ion_tracking` are UTC; a time without `Z` counts as UTC. `ion_tracking` needs a window of at most 7 days for events (none for one message's route); with `documents: true` at most 31 (default: the last 7 days). `ion_errors` at most 31 (default: the last 7 days, not handled yet).
- The Data Lake lags M3 by some minutes, and a failed query returns the Data Lake's own reason (often a column name with a table prefix). Keep `max_rows` small, or use `excel: true` for lists.
- `idm_document` saves the file to Downloads and gives the path; open it only if the user wants its content read.
- XtendM3 extension code is not readable through Infor's API. `m3_api_info` shows a custom `EXT…MI` API's transactions and fields; say so when asked for the code.
- If a tool says the service account can't read ION, the Data Lake, Document Management, user management, the audit log or the API catalog, tell the user the security role it names and the user to add it to (the Infor OS user the service account acts as), word for word; the customer's Infor OS admin adds it. The other tools still work.
- `os_users`, `os_audit` and `ion_workflows` leave out e-mail, phone and IP address fields, and `os_audit` masks IP addresses in logged text. User names (often e-mail addresses), ids and the logged text are still shown: fetch only what the question needs. `os_audit` shows who did it by name when user management is readable.

## 13. Trace one document end to end

When the user gives a business key (an order, delivery or invoice number) and asks where it went or why it didn't arrive, follow it in this order and stop where the trail ends:

1. **M3:** `m3_select` the record (e.g. OOHEAD for an order) to confirm it exists and see its status.
2. **MEC:** `iec_message` with `id` = the key and `id_type: documentid` (or `iec_messages` by agreement and status) to see whether MEC sent or received it, then its logs and files.
3. **ION documents:** `ion_tracking` with `documents: true` and `document_id` = the key (window up to 31 days) to find the BOD and its message id.
4. **ION route:** `ion_tracking` with that `message_id` alone, for its path through ION; `payload: true` for the BOD itself.
5. **ION errors:** `ion_errors` around that time (`document`, `sent_from`) if the route stops.
6. **Data Lake:** `datalake_catalog` for the table, then `datalake_query` for the replicated row and its variations.

Report the chain as a short timeline: where the document was last seen, and the first place it is missing or failed.
