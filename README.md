# Infor M3 tools for Claude Code

`m3-local` 0.2.0: a Claude Code plugin that lets Claude run **read-only** queries on your customers' Infor M3 data, using **your own** `.ionapi` files.

It installs two things:

- **The m3-local MCP server.** It runs on your own machine. Your `.ionapi` secrets stay there and are never sent to Claude.
- **The m3-client-query skill.** It teaches Claude how to pick the right tenant, write valid EXPORTMI queries, and get your go-ahead before touching production.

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
- [Node.js](https://nodejs.org) 20 or later, on your PATH
- For each tenant, a **Backend Service** `.ionapi` file (it contains `saak` and `sask`). Its service account must be allowed to run `EXPORTMI`, and `MRS001MI` too if you want `m3_indexes`.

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

Create `%USERPROFILE%\.m3-tenants\tenants.json` (on macOS or Linux, `~/.m3-tenants/tenants.json`). You can copy [`tenants.example.json`](tenants.example.json) to start:

```json
{
  "tenants": {
    "ACME-TST": { "file": "C:\\Users\\you\\.m3-tenants\\acme-tst.ionapi", "customer": "Acme" },
    "ACME-PRD": { "file": "C:\\Users\\you\\.m3-tenants\\acme-prd.ionapi", "customer": "Acme", "environment": "PRD" }
  }
}
```

- `file`: the full path to the tenant's Backend Service `.ionapi` file.
- `customer`: optional. It helps Claude match a name like "Acme" to the right alias.
- `environment`: optional (`PRD`, `TST`, `TRN`, `DEV` or `DEM`). If it's missing, the environment is read from the tenant id suffix (`XXX_TST`), then from the alias. If neither gives an answer, it's treated as production.

To keep the file somewhere else, set the environment variable `M3_TENANTS_FILE` to its path. The file is re-read on every call, so changes apply without restarting.

## Use it

Just ask Claude, for example:

- "Which M3 tenants do I have?"
- "On ACME TST, how many active items have no planner?"
- "Check the stock for item X in warehouse 100 on ACME TST."

Production tenants are protected. Claude asks you before its first query on one, and the server refuses production calls that haven't been confirmed.

## Security

- Keep `.ionapi` files private, and out of git and shared folders.
- To stop Claude's own file tools from reading them, add these deny rules to `%USERPROFILE%\.claude\settings.json`:
  ```json
  { "permissions": { "deny": ["Read(//**/*.ionapi)", "Edit(//**/*.ionapi)", "Bash(*.ionapi*)", "PowerShell(*.ionapi*)"] } }
  ```
- **Query results are sent to Claude (Anthropic).** Check that the customer's data agreement allows this, especially for production and personal data.
- What you can see is limited by the service account's M3 access (browse programs, divisions, facilities, warehouses).

## Update or remove

```text
/plugin marketplace update inform3-clientconnect
/plugin update m3-local@inform3-clientconnect
/plugin uninstall m3-local@inform3-clientconnect
```

The server is distributed in compiled form only. The source code isn't published.
