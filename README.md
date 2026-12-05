# Infor M3 tools for Claude Code

`m3-local` 0.7.0: a Claude Code plugin that lets Claude run **read-only** queries on your customers' Infor M3 data, using **your own** `.ionapi` files.

## Quick start (Windows)

Works with the Claude desktop app or the `claude` command. You don't need Node.js, Git or admin rights.

**New install**

1. Open **PowerShell** (Start menu → type `PowerShell`), paste this line and press Enter:

   ```powershell
   irm https://raw.githubusercontent.com/Godfrri/InforM3-ClientConnect-MCP/main/install.ps1 | iex
   ```

2. **Quit Claude completely and open it again.** For the desktop app, also quit it from the system tray if its icon is there.
3. In a new chat, ask Claude: **"set up my M3 tenants"**. Have your Backend Service `.ionapi` files ready.

**Already have m3-local? Update it**

Run the same PowerShell line again, then restart Claude. Or, if you have the `claude` command:

```powershell
claude plugin marketplace update inform3-clientconnect
claude plugin update m3-local@inform3-clientconnect
```

Then restart Claude. If you set `M3_PRD_PROMPT` for an older version, you can leave it.

On macOS or Linux, or to see other ways to install, see [Install](#install).

## What it installs

It installs three things:

- **The m3-local MCP server.** It runs on your own machine. Your `.ionapi` secrets stay there and are never sent to Claude.
- **The m3-client-query skill.** It teaches Claude how to pick the right tenant and write valid EXPORTMI queries.
- **Two small hooks.** One tells the server each time you send a message, so an approval for production lasts only until your next message. The other lets the server ask for that approval in your app's own permission prompt.

| Tool | What it does |
|---|---|
| `list_tenants` | Lists your configured tenants: alias, customer, environment, and whether it's production. Never shows credentials. |
| `check_tenant` | Tests the login. Shows the M3 user the service account runs as and its default company. |
| `m3_fields` | Lists the fields of a table (`EXPORTMI/LstFields`). |
| `m3_indexes` | Lists a table's indexes and their key fields (`MRS001MI/LstLogicalFiles`). |
| `m3_select` | Runs a checked `EXPORTMI/Select` query and returns rows as JSON (up to 10,000 rows). |
| `m3_export` | Runs the same kind of query and saves the rows to an Excel file in your Downloads folder (up to 10,000 rows). |

Nothing can write to M3. The server only calls `EXPORTMI` `Select`, `LstFields` and `GetCurrentUser`, plus `MRS001MI` `LstLogicalFiles`. Ask for "a list in Excel" and the file lands in Downloads, named after the tenant, table and time. To save somewhere else, set the `M3_EXPORT_DIR` environment variable to a folder. Apart from that file, it writes only the search index for M3 source code, if you have the source (below).

### M3 source code (optional)

If you have a copy of the M3 Business Engine source exported from M3 Metadata Publisher, m3-local can search it. The copy is a folder holding `source/` (files such as `source/MVX/pgm/OIS300.java`) and `metadata/` (the MDP listings). Claude then checks how M3 behaves in the code, and cites the file and line, rather than answering from memory. Add the folder to `tenants.json`, next to `"tenants"`:

```json
{ "source": "C:/M3/mdp-export", "tenants": { } }
```

Or set the environment variable `M3_SOURCE_DIR` to the folder. Four more tools then work:

| Tool | What it does |
|---|---|
| `m3_source_find` | Finds programs and tables by name or by words of their description. |
| `m3_source_search` | Searches the source text, like grep. |
| `m3_source_read` | Shows a program's overview (tables it changes, methods, Infor's fix history), then its code. |
| `m3_source_table_use` | Lists the programs that read or change a table, or set one of its fields. |

m3-local builds an index of the source in the background when it starts (about half a minute, the first time and after the source changes) and keeps it in `%LOCALAPPDATA%\m3-local\source-index`. Without the source, these tools only explain how to add it. The rest of m3-local works the same either way.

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

The installer only adds two entries to your Claude Code settings file (`%USERPROFILE%\.claude\settings.json`): this plugin's marketplace, and the plugin itself, switched on. It saves a backup of the file first, and leaves the file alone if it can't read it. You can [read the script](install.ps1) before running it.

Claude Code needs Git to fetch plugins from GitHub. If Git isn't installed, the installer downloads the plugin into `%LOCALAPPDATA%\m3-local\marketplace` itself and points Claude Code there. In that case, run the installer again to update m3-local.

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
    "inform3-clientconnect": { "source": { "source": "github", "repo": "Godfrri/InforM3-ClientConnect-MCP" } }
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
| "needs Node.js 18 or later" | `M3_NODE` points at an old Node.js. Remove it, or point it at Node.js 20 or later. |
| `XO_1145` | The service account isn't allowed to run that table's browse program. An M3 admin must grant it. |

## Update or remove

```text
/plugin marketplace update inform3-clientconnect
/plugin update m3-local@inform3-clientconnect
/plugin uninstall m3-local@inform3-clientconnect
```

Or run the one-line installer from [Quick start](#quick-start-windows) again: it also updates m3-local. In the desktop app, you can manage plugins under **+ → Plugins → Manage plugins**. To remove it by hand, delete the two entries the installer added from `settings.json`, and the folder `%LOCALAPPDATA%\m3-local` (m3-local's own Node.js, and the plugin files if the installer downloaded them).

The server is distributed in compiled form only. The source code isn't published.
