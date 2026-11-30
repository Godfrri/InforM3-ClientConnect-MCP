# Infor M3 tools for Claude Code

`m3-local` 0.3.1: a Claude Code plugin that lets Claude run **read-only** queries on your customers' Infor M3 data, using **your own** `.ionapi` files.

It installs three things:

- **The m3-local MCP server.** It runs on your own machine. Your `.ionapi` secrets stay there and are never sent to Claude.
- **The m3-client-query skill.** It teaches Claude how to pick the right tenant and write valid EXPORTMI queries.
- **A small hook** that notes each message you send, so an approval for production lasts only until your next message.

| Tool | What it does |
|---|---|
| `list_tenants` | Lists your configured tenants: alias, customer, environment, and whether it's production. Never shows credentials. |
| `check_tenant` | Tests the login. Shows the M3 user the service account runs as and its default company. |
| `m3_fields` | Lists the fields of a table (`EXPORTMI/LstFields`). |
| `m3_indexes` | Lists a table's indexes and their key fields (`MRS001MI/LstLogicalFiles`). |
| `m3_select` | Runs a checked `EXPORTMI/Select` query and returns rows as JSON (up to 10,000 rows). |

Nothing can write to M3. The server only calls `EXPORTMI` `Select`, `LstFields` and `GetCurrentUser`, plus `MRS001MI` `LstLogicalFiles`.

## Requirements

- Claude Code
- **Node.js 18 or later** (the current LTS is recommended). Check with `node --version` in a terminal. To install it:
  - Windows: `winget install OpenJS.NodeJS.LTS`, or the LTS installer from [nodejs.org](https://nodejs.org). Keep "Add to PATH" ticked. On a locked-down laptop, ask IT or look in Company Portal / Software Center.
  - macOS: `brew install node`, or the installer from nodejs.org.
  - Afterwards, open a new terminal and restart Claude Code so they can find `node`.
- For each M3 environment, a **Backend Service** `.ionapi` file (it contains `saak` and `sask`). In Infor OS it's created under ION API → Authorized Apps → Add → type "Backend Service" with a service account, then Download Credentials. The service account must be allowed to run `EXPORTMI`, and `MRS001MI` too if you want `m3_indexes`.

## Install

In Claude Code:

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

Before Claude can read a production tenant (PRD, or a tenant whose environment can't be determined), m3-local shows you a popup. It names the tenant, the customer and exactly what Claude wants to read. The server opens it itself, so Claude can't answer it for you.

- **Accept / Yes** allows read-only calls to that tenant until you send your next message (10 minutes at most). Your next message asks again.
- **Decline / No**, or no answer within 5 minutes, blocks that tenant until your next message.
- The popup is Claude Code's own dialog. If the app you use can't show one, a system dialog opens instead (a Windows message box, a macOS dialog, or zenity on Linux).
- Each Claude Code window or session keeps its own approvals: a yes in one never applies in another.
- If plugin hooks are turned off, or the app doesn't run them, m3-local can't tell when a new message starts, so it asks on every production call.
- A tenant that was production stays protected until you restart Claude Code, even if you change its `environment` in `tenants.json`.
- If the app claims to support the popup but you never see it, set the environment variable `M3_PRD_PROMPT=dialog` to always use the system dialog, then restart Claude Code.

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
| The m3-local tools are missing, or `/mcp` shows m3-local as failed or "Connection closed" | Run `node --version`. If Node is missing, install it (see Requirements), then restart Claude Code. Then open `/mcp`, choose m3-local and pick Reconnect, which skips the retry wait. |
| It still won't connect | Run the server by hand to see the real error: `node "%USERPROFILE%\.claude\plugins\cache\inform3-clientconnect\m3-local\0.3.1\server\m3-local.mjs"`. It should print `m3-local 0.3.1 ready` and wait; press Ctrl+C to stop it. If the file is missing, reinstall the plugin. If it keeps disappearing, ask IT whether antivirus is removing it. |
| A "sign-in" prompt for some other MCP server | That's a different server, not m3-local, which never needs a sign-in. Ignore it, or remove it with `claude mcp remove <name>`. |
| "No tenant registry yet" | Create `tenants.json` (see *Add your tenants*), or ask Claude to set it up. |
| "not valid JSON" | Usually single backslashes in a path. Use forward slashes. |
| "not a Backend Service .ionapi file" | Download credentials for a Backend Service authorized app. Other app types (web, desktop) have no `saak`/`sask`. |
| "HTTPS … is being intercepted" / `SELF_SIGNED_CERT_IN_CHAIN` | Your network inspects SSL. Ask IT for the root certificate, set the user environment variable `NODE_EXTRA_CA_CERTS` to its `.pem` path, then restart Claude Code. |
| "Can't reach …" / `ENOTFOUND` | Check the internet connection, VPN and proxy. |
| "needs Node.js 18 or later" | Update Node to the current LTS. |
| `XO_1145` | The service account isn't allowed to run that table's browse program. An M3 admin must grant it. |

## Update or remove

```text
/plugin marketplace update inform3-clientconnect
/plugin update m3-local@inform3-clientconnect
/plugin uninstall m3-local@inform3-clientconnect
```

The server is distributed in compiled form only. The source code isn't published.
