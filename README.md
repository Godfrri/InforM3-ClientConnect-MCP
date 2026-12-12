# Infor M3 tools for Claude Code

`m3-local` 0.11.5: a Claude Code plugin that lets Claude run **read-only** queries on your customers' Infor M3 data, using **your own** `.ionapi` files.

## Quick start (Windows)

Works with the Claude desktop app or the `claude` command. You don't need Node.js, Git or admin rights.

**New install**

1. Open **PowerShell** (Start menu → type `PowerShell`), paste this line and press Enter:

   ```powershell
   irm https://raw.githubusercontent.com/Godfrri/InforM3-ClientConnect-MCP/main/install.ps1 | iex
   ```

2. **Quit Claude completely and open it again.** For the desktop app, also quit it from the system tray if its icon is there.
3. In a new chat, ask Claude: **"set up my M3 tenants"**. Have your Backend Service `.ionapi` files ready.

m3-local needs a **license key**. The installer asks for it once (ask Godfrri for yours) and saves it in `%USERPROFILE%\.m3-tenants\license.txt`. If you skipped it, put the key in that file (one line), then restart Claude. The key stays on your computer. m3-local looks for the key in the environment variable `M3_LICENSE_KEY` first, then in `license.txt`, then in a `"license"` entry in `tenants.json` (older setups), so a new key in `license.txt` always takes effect.

A key belongs to one person: the Claude account that uses it first. After that it works only for that Claude account, on any PC where you're signed in to Claude with it. A colleague needs their own key. There's nothing to set up: m3-local finds the Claude account you're signed in with.

**Updates**

From version 0.11.0 on, m3-local updates itself: the installer turns on Claude Code's automatic updates for it. While you use Claude, Claude Code checks for a new version in the background (after your first message in a session, within about ten minutes) and downloads it; the new version is used from the next time you open Claude. You don't need to do anything. Without Git on the computer, or if your Claude Code has automatic updates switched off (the `DISABLE_AUTOUPDATER`, `DISABLE_UPDATES` or `CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC` environment variables), run the install line again to update instead.

**Have a version before 0.11.0, or were told to run the install line again?**

Versions before 0.11.0 came from an earlier copy of this repository, which Claude Code would keep using, and they didn't have automatic updates. Run the line once more; after that, updates arrive by themselves.

1. Open **PowerShell** and run the same line again:

   ```powershell
   irm https://raw.githubusercontent.com/Godfrri/InforM3-ClientConnect-MCP/main/install.ps1 | iex
   ```

   It says `Update: Claude Code had an older copy of m3-local…` when there is a newer version, or `m3-local is up to date.`
2. **Quit Claude completely and open it again** (for the desktop app, also from the system tray). Claude installs the new version as it starts; m3-local's tools may take a minute to appear the first time.

It also deletes the copies of versions before 0.11.0 that Claude keeps in its plugins folder (`Removed … old copies of m3-local`). If it says an old copy is in use, quit Claude completely (including from the system tray) and run the line again.

Your tenants, `.ionapi` files and license key are not touched. If the line says it couldn't check GitHub, check the internet connection and run it again. If it says m3-local was not updated, quit Claude completely (including from the system tray) and run it again.

Or, if you have the `claude` command:

```powershell
claude plugin marketplace update inform3-clientconnect
claude plugin update m3-local@inform3-clientconnect
```

Then restart Claude. If you set `M3_PRD_PROMPT` for an older version, you can leave it.

On macOS or Linux, or to see other ways to install, see [Install](#install).

## What it installs

It installs three things:

- **The m3-local relay.** A small MCP server on your own machine. It keeps your tenant list and `.ionapi` files, logs in to ION API there, and asks you before a production tenant is read. It then sends each tool call, with a short-lived Infor token (never the `.ionapi` secrets), to the m3-local service in Google Cloud (London), which runs the tool and sends the result back. Your `.ionapi` secrets never leave your PC and are never sent to Claude.
- **The m3-client-query skill.** It teaches Claude how to pick the right tenant, write valid EXPORTMI queries, and follow an integration problem from a failed message to the mapping code.
- **Two small hooks.** One tells the server each time you send a message, so an approval for production lasts only until your next message. The other lets the server ask for that approval in your app's own permission prompt.

| Tool | What it does |
|---|---|
| `list_tenants` | Lists your configured tenants: alias, customer, environment, and whether it's production. Never shows credentials. |
| `check_tenant` | Tests the login. Shows the M3 user the service account runs as and its default company. |
| `m3_fields` | Lists the fields of a table (`EXPORTMI/LstFields`). |
| `m3_indexes` | Lists a table's indexes and their key fields (`MRS001MI/LstLogicalFiles`). |
| `m3_select` | Runs a checked `EXPORTMI/Select` query and returns rows as JSON (up to 10,000 rows). |
| `m3_export` | Runs the same kind of query and saves the rows to an Excel file in your Downloads folder (up to 10,000 rows). |

The server only calls `EXPORTMI` `Select`, `LstFields` and `GetCurrentUser`, plus `MRS001MI` `LstLogicalFiles` (`tenant_health`, `m3_jobs` and `m3_security` read M3 through `Select` only; `m3_setting_explain` also uses `LstFields`; `compare_m3` also uses `LstFields` and, unless `key` is given, `LstLogicalFiles`, which needs MRS001MI rights), and the read-only Enterprise Collaborator, ION, Data Lake, Document Management and M3 API read calls below. The M3 API reads are transactions named as reads (Get, Lst, Sel, Search). M3 doesn't guarantee that these never write, so known writers are refused, and custom EXT programs run their own code. Ask for "a list in Excel" and the file lands in Downloads, named after the tenant, table and time. To save somewhere else, set the `M3_EXPORT_DIR` environment variable to a folder. Apart from the files it saves for you (and its own copy of Node.js, if it needs one; see [Requirements](#requirements)), m3-local writes only to `%USERPROFILE%\.m3-tenants`: `license.txt` (if the installer saved your key), small markers for the production approval, and a copy of the tool list for the next start.

### Integrations: Enterprise Collaborator (MEC)

For M3 integration problems, ten more tools read the tenant's Infor Enterprise Collaborator (IEC, the cloud version of MEC) with the same `.ionapi` file. They only read. Retry, reprocess, terminate, pause and every other action are not reachable. Production tenants ask for approval the same way.

| Tool | What it does |
|---|---|
| `iec_messages` | Lists messages, newest first (failed ones by default), filtered by agreement or partner. |
| `iec_message` | One message in full: status, timeline, files, the log lines that show problems, and the agreement with the mapping name and version that ran. |
| `iec_message_logs` | All log lines of a message, filtered by level or text. |
| `iec_message_file` | A message file's content: what was received, the mapping's output, the manifest. |
| `iec_mappings` | Published mappings, with version, state and who published them when. |
| `iec_mapping_source` | The code of a published mapping, whether or not a message has run through it: an overview of its steps, then search or read it. |
| `iec_mapping_api_calls` | Which M3 API transactions each mapping calls. |
| `iec_agreements` | Agreements: how messages are detected, the steps, and which mapping version runs. |
| `iec_event_logs` | Searches the event log in a time window (up to 7 days). |
| `iec_channels` | Channels and their state, and the Enterprise Collaborator version. |

The service account needs read access to Enterprise Collaborator. Without it the tools say so, and the M3 tools still work. Mappings that are only saved in the Mapper (never published) can't be read yet. Message contents and logs go to Claude, like query results.

### ION, Data Lake, documents, M3 API and Infor OS reads

Fourteen more tools follow an integration past MEC, fetch data EXPORTMI can't give, read Infor OS users, audit log and API list, and compare two tenants. All read only, with the same `.ionapi` file and the same production approval.

| Tool | What it does |
|---|---|
| `ion_config` | ION data flows (their steps and status), what uses a connection point, mapping or script, API flows (their steps, the APIs they call and their JQ; never run), connection points (passwords and keys masked), ION mappings (the XSLT), scripts (the Python code), workflows, monitors and business rules. |
| `ion_errors` | ION's failed messages: why each failed, and the message itself. |
| `ion_tracking` | ION message tracking (OneView): events for a time window, a message's route, the documents that went through ION (by type, document id or sender), and a message's BOD. |
| `datalake_query` | A Data Lake SELECT query, with joins and history. Rows go to Claude, or to an Excel file in Downloads. |
| `idm_search` | Searches Document Management. |
| `idm_document` | Saves a document from Document Management to Downloads. |
| `m3_api_read` | Calls an M3 API read transaction (Get, Lst, Sel or Search), e.g. to see an order line as an integration sees it. |
| `m3_api_info` | Lists an M3 API's transactions and fields, including custom XtendM3 APIs. The XtendM3 code itself can't be read through Infor's API. |
| `datalake_catalog` | Finds Data Lake tables and lists their fields, so Data Lake queries use the right names. |
| `ion_workflows` | Active ION workflows, a workflow's tasks, and ION alarms. It never starts, cancels or assigns anything. E-mail, phone and IP address fields are left out. |
| `os_users` | Finds users and shows their security roles, and the roles of each application. E-mail, phone and IP address fields are left out; user names, which are often e-mail addresses, are shown. |
| `os_audit` | Searches the Infor OS audit log: who changed what, and when. IP addresses are left out or masked; user names and the logged text, which can hold e-mail addresses, are shown. |
| `gateway_catalog` | Lists the APIs a tenant exposes through API Gateway. |
| `compare_config` | Shows what differs in a flow, mapping, script, workflow, MEC mapping or Data Lake table between two tenants, e.g. TST and PRD. For a MEC mapping it can also compare two published versions on one tenant. |
| `tenant_health` | Reports what is failing on a tenant in the last day (or up to a week): failed MEC messages, unhandled ION errors, failed M3 batch jobs, how fresh the Data Lake is. The M3 jobs part covers one company (the service user's default unless you name another) and uses M3 server dates. |
| `compare_m3` | Shows what differs between the rows of an M3 table on two tenants, e.g. a configuration table in TST and PRD. |
| `m3_setting_explain` | Explains one M3 setting record: what each field means and which programs read it. |
| `m3_jobs` | Shows M3 batch jobs: those that ran or failed, scheduled jobs and a job's log (M3 usually keeps none), for one company (the service user's default unless you name another), in M3 server time. |
| `m3_security` | Shows who can run an M3 program, which roles a user has, or what a role allows. |

The service account needs read access to ION, the Data Lake and Document Management for these, and to Infor OS user management and the audit log for `os_users` and `os_audit`. Without it the tool says so and the others still work. Results go to Claude, like query results.

### M3 source code

The m3-local service has a copy of the M3 Business Engine source (exported from M3 Metadata Publisher). Claude checks how M3 behaves in the code, and cites the file and line, rather than answering from memory. There's nothing to set up: every valid license key includes these four tools. A `"source"` entry in `tenants.json` or an `M3_SOURCE_DIR` variable from an older version is ignored.

| Tool | What it does |
|---|---|
| `m3_source_find` | Finds programs and tables by name or by words of their description. |
| `m3_source_search` | Searches the source text, like grep. |
| `m3_source_read` | Shows a program's overview (tables it changes, methods, Infor's fix history), then its code. |
| `m3_source_table_use` | Lists the programs that read or change a table (or only read it), or set one of its fields. |

These tools need no tenant and send nothing to M3. The source's M3 version may differ from your customer's.

## Requirements

- **Claude Code 2.1.324 or later.** This can be the Claude desktop app (its Code tab), the `claude` command in a terminal, or the IDE extensions. The desktop app keeps its Claude Code up to date by itself.
- For each M3 environment, a **Backend Service** `.ionapi` file (it contains `saak` and `sask`). In Infor OS it's created under ION API → Authorized Apps → Add → type "Backend Service" with a service account, then Download Credentials. The service account must be allowed to run `EXPORTMI`, and `MRS001MI` too if you want `m3_indexes`.

You don't need to install Node.js, and you don't need admin rights. If the computer has Node.js 20 or later, m3-local uses it. If it doesn't, the first time m3-local starts it downloads its own copy of Node.js (about 35 MB, from nodejs.org, checked against a fixed checksum) into your user folder. Nothing is installed system-wide.

## Install

### Windows, including the desktop app (easiest)

Open **PowerShell** (Start menu → type `PowerShell`), paste this line and press Enter:

```powershell
irm https://raw.githubusercontent.com/Godfrri/InforM3-ClientConnect-MCP/main/install.ps1 | iex
```

Then **quit Claude completely and open it again**. For the desktop app, also quit it from the system tray if its icon is there. Claude installs the plugin as it starts.

The installer adds two entries to your Claude Code settings file (`%USERPROFILE%\.claude\settings.json`): this plugin's marketplace, with `"autoUpdate": true` so Claude Code keeps m3-local up to date by itself, and the plugin itself, switched on. It saves a backup of the file first, leaves the file alone if it can't read it, and doesn't change anything else in it. You can [read the script](install.ps1) before running it.

Claude Code needs Git to fetch plugins from GitHub. If Git isn't installed, the installer downloads the plugin into `%LOCALAPPDATA%\m3-local\marketplace` itself and points Claude Code there; run the installer again to update m3-local then.

Running the installer again also updates m3-local straight away. With Git, Claude Code keeps its own copy of this marketplace (in `%USERPROFILE%\.claude\plugins\marketplaces\inform3-clientconnect`) and a record of the installed version (in `installed_plugins.json` next to it); automatic updates refresh them only during a session. When that copy or record isn't at the newest version on GitHub, the installer moves the copy away and removes m3-local's record (after backing up `installed_plugins.json`), so Claude Code installs the newest version at its next start, as on a first install. It changes nothing else, and nothing at all when it can't reach GitHub.

### With the `claude` command or the `/plugin` menu

In a Claude Code terminal session:

```text
/plugin marketplace add Godfrri/InforM3-ClientConnect-MCP
/plugin install m3-local@inform3-clientconnect
```

Or from a terminal:

```powershell
claude plugin marketplace add Godfrri/InforM3-ClientConnect-MCP
claude plugin install m3-local@inform3-clientconnect
```

Then restart Claude Code.

### macOS or Linux without the `claude` command

Add these two entries to `~/.claude/settings.json` (merge them into what's already there), then restart Claude:

```json
{
  "extraKnownMarketplaces": {
    "inform3-clientconnect": { "source": { "source": "github", "repo": "Godfrri/InforM3-ClientConnect-MCP" }, "autoUpdate": true }
  },
  "enabledPlugins": { "m3-local@inform3-clientconnect": true }
}
```

### For a whole team (admins)

An admin can install it for everyone with the same two entries in Claude Code's **managed settings**. Use the claude.ai admin console (Organization settings → Claude Code → Managed settings), MDM, or a `managed-settings.json` file. Claude Code then installs the plugin on each person's next start, with nothing for them to do. Without any tenants, the plugin does nothing until a person adds their own `.ionapi` files.

## Add your tenants

The plugin includes no M3 logins. You tell it which environments you can reach, and where your own `.ionapi` files are.

**The easy way:** ask Claude to *"set up my M3 tenants"*. It asks where your `.ionapi` files are, suggests a name for each, and writes the file for you. It only looks at file names and never opens the files.

**By hand:**
1. Put your `.ionapi` files in one folder, e.g. `C:\Users\you\.m3-tenants\`.
2. In that folder, create `tenants.json` (on macOS or Linux, `~/.m3-tenants/tenants.json`). You can copy [`tenants.example.json`](tenants.example.json) to start:

   ```json
   {
     "tenants": {
       "ACME-TST": { "file": "C:/Users/you/.m3-tenants/acme-tst.ionapi", "customer": "Acme" },
       "ACME-PRD": { "file": "C:/Users/you/.m3-tenants/acme-prd.ionapi", "customer": "Acme" }
     }
   }
   ```
3. Restart Claude Code and ask *"Which M3 tenants do I have?"*

- **Paths:** use forward slashes (`C:/Users/...`). Backslashes must be doubled in JSON (`C:\\Users\\...`), so forward slashes are easier. A path may also be relative to `tenants.json`'s folder (`acme-tst.ionapi`), or start with `~` or `%USERPROFILE%`.
- **Alias names:** name each one `CUSTOMER-ENV` (`-TST`, `-TRN`, `-DEV`, `-PRD`). The plugin uses this to tell production from test.

- `file`: the path to the environment's Backend Service `.ionapi` file.
- `customer`: optional. It helps Claude match a name like "Acme" to the right alias.
- `environment`: optional (`PRD`, `TST`, `TRN`, `DEV` or `DEM`). If it's missing, the environment is read from the tenant id suffix (`XXX_TST`), then from the alias. If neither gives an answer, it's treated as production.

To keep the file somewhere else, set the environment variable `M3_TENANTS_FILE` to its path. The file is re-read on every call, so changes apply without restarting.

## Use it

Just ask Claude, for example:

- "Which M3 tenants do I have?"
- "On ACME TST, how many active items have no planner?"
- "Check the stock for item X in warehouse 100 on ACME TST."

## Production approval

Before Claude can read a production tenant (PRD, or a tenant whose environment can't be determined), you're asked to confirm with one click, inside the app you're using. The question names the tenant, the customer and exactly what Claude wants to read. Claude can't answer it for you.

| App | Where you're asked | Click |
|---|---|---|
| Claude desktop app, VS Code | The app's own permission prompt for that call | **Allow** (or **Yes**) |
| T3 Code | An approval card in the chat | **Approve** |
| `claude` in a terminal | Claude Code's own dialog | **Accept** |
| Anything else (see below) | A separate system dialog | **Yes** |

- One yes allows read-only calls to that tenant until you send your next message (10 minutes at most). Your next message asks again.
- A no refuses that call, and Claude is told you declined.
- The separate system dialog (a Windows message box, a macOS dialog, or zenity on Linux) is used where an in-app question might not reach a person: other apps (for example programs built on the Claude Agent SDK, or `claude -p`), the desktop app or VS Code in a bypass-permissions or don't-ask mode, Claude Code older than 2.1.333, or plugin hooks turned off. It may open behind other windows, so look for it on the taskbar.
- Each Claude Code window or session keeps its own approvals: a yes in one never applies in another.
- If plugin hooks are turned off, or the app doesn't run them, m3-local can't tell when a new message starts, so it asks on every production call.
- A tenant that was production stays protected until you restart Claude Code, even if you change its `environment` in `tenants.json`.
- To choose yourself, set the environment variable `M3_PRD_PROMPT` to `dialog` (always the separate system dialog) or `app` (Claude Code's own dialog first, in any app), then restart Claude.

## Security

- **Where your data goes.** Tool calls, short-lived Infor tokens and the customer M3 data they return pass through the m3-local service in Google Cloud (London, `europe-west2`). Nothing of your data is stored or logged there: the service keeps no tokens, results or files after the call, and its logs record only the kind of request, its status and the time taken (Google Cloud's own request log also records your IP address). Your `.ionapi` files and their secrets stay on your PC. To tie your license key to you, the service saves your Claude account's ID and a name with the key, where only Godfrri sees them. The name is your name or e-mail address as Claude knows it, or else your computer's user name and computer name.
- Keep `.ionapi` files private, and out of git and shared folders.
- To stop Claude's own file tools from reading them, add these deny rules to `%USERPROFILE%\.claude\settings.json`:
  ```json
  { "permissions": { "deny": ["Read(//**/*.ionapi)", "Edit(//**/*.ionapi)", "Bash(*.ionapi*)", "PowerShell(*.ionapi*)"] } }
  ```
- **Query results are sent to Claude (Anthropic).** Check that the customer's data agreement allows this, especially for production and personal data.
- What you can see is limited by the service account's M3 access (browse programs, divisions, facilities, warehouses).

## Troubleshooting

| What you see | What to do |
|---|---|
| The plugin doesn't appear after running the installer | Quit Claude completely (including from the system tray) and open it again. Check that Claude Code is 2.1.324 or later. If the installer stopped with "isn't valid JSON", fix or remove `%USERPROFILE%\.claude\settings.json` and run it again. |
| `/plugin marketplace add` fails with a git error | Git isn't installed. Use the one-line installer instead: it works without Git. |
| The m3-local tools are missing, or `/mcp` shows m3-local as failed or "Connection closed" | The first start may still be downloading Node.js. Wait a minute, then open `/mcp`, choose m3-local and pick Reconnect; an interrupted download continues where it stopped. In the desktop app, restart it instead. |
| It still won't connect | The error is in `/mcp` under m3-local, or in Claude Code's debug log. If the Node.js download is blocked (proxy, firewall), install Node.js 20 or later yourself from [nodejs.org](https://nodejs.org) (or `winget install OpenJS.NodeJS.LTS`) and restart Claude, or set the environment variable `M3_NODE` to the full path of a `node.exe`. The private copy lives in `%LOCALAPPDATA%\m3-local\node` (macOS: `~/Library/Caches/m3-local/node`); deleting that folder makes m3-local fetch it again. If m3-local's files keep disappearing, ask IT whether antivirus is removing them. |
| No approval question appears for a production tenant | Check the app's pending prompts or approvals. If a separate system dialog was used, look for it on the taskbar: it may be behind other windows. Or set `M3_PRD_PROMPT=dialog` and restart Claude. |
| A "sign-in" prompt for some other MCP server | That's a different server, not m3-local, which never needs a sign-in. Ignore it, or remove it with `claude mcp remove <name>`. |
| "No tenant registry yet" | Create `tenants.json` (see *Add your tenants*), or ask Claude to set it up. |
| "not valid JSON" | Usually single backslashes in a path. Use forward slashes. |
| "not a Backend Service .ionapi file" | Download credentials for a Backend Service authorized app. Other app types (web, desktop) have no `saak`/`sask`. |
| "HTTPS … is being intercepted" / `SELF_SIGNED_CERT_IN_CHAIN` | Your network inspects SSL. m3-local's own copy of Node.js already trusts the Windows and macOS certificate stores. With your own Node.js, ask IT for the root certificate, set the user environment variable `NODE_EXTRA_CA_CERTS` to its `.pem` path, then restart Claude Code. |
| "Can't reach …" / `ENOTFOUND` | Check the internet connection, VPN and proxy. |
| "The m3-local service couldn't reach …" | The service in Google Cloud couldn't reach that tenant. Some tenants only accept calls from known IP addresses or a VPN: tell Godfrri. |
| "No m3-local license key was provided" | Ask Godfrri for a key. Put it in `%USERPROFILE%\.m3-tenants\license.txt` (one line), or run the install line again and enter it when asked. Then restart Claude. A key is 32 capital letters and digits. |
| "in use by another Claude account" | The key already belongs to someone else's Claude account (or to an account you used before). Ask Godfrri for your own key, or, if you changed Claude accounts, ask him to free the key. |
| "couldn't find which Claude account you're signed in with" | Sign in to Claude (the app, or `claude` in a terminal), then try again. |
| "which this version of m3-local can't check" | Update m3-local: run the install line again, then restart Claude. |
| "not in the expected format", "not recognised", "disabled" or "expired" | Ask Godfrri for a new key. Open `%USERPROFILE%\.m3-tenants\license.txt` (in Notepad), replace the old key with the new one, and save. m3-local uses it from the next call. (Running the install line again doesn't ask for a key once there is one.) |
| m3-local is still an old version | A new version arrives during a session and is used from the next start: quit Claude completely and open it again. If it's still old, run the install line again and read what it says, then restart Claude. See [Updates](#quick-start-windows). |
| "m3-local's server can't be reached" | Check the internet connection. If your network blocks `*.run.app` addresses or inspects HTTPS, ask IT to allow `*.run.app`. |
| "The m3-local service is switched off right now" | Godfrri has switched the service off for a while. Ask him when it will be back. `list_tenants` still works. |
| "needs Node.js 18 or later" | `M3_NODE` points at an old Node.js. Remove it, or point it at Node.js 20 or later. |
| `XO_1145` | The service account isn't allowed to run that table's browse program. An M3 admin must grant it. |

## Update or remove

```text
/plugin marketplace update inform3-clientconnect
/plugin update m3-local@inform3-clientconnect
/plugin uninstall m3-local@inform3-clientconnect
```

m3-local updates itself (see [Updates](#quick-start-windows)). To update at once, run the one-line installer from [Quick start](#quick-start-windows) again, then quit Claude completely and open it again; that also updates versions from before 0.11.0. In the desktop app, you can manage plugins under **+ → Plugins → Manage plugins**. To remove it by hand, delete the two entries the installer added from `settings.json`, and the folder `%LOCALAPPDATA%\m3-local` (m3-local's own Node.js, and the plugin files if the installer downloaded them).

Only the relay is shipped to your PC, in compiled form; the tools run on the m3-local service. The source code isn't published.
