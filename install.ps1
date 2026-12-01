# Installs the m3-local plugin for Claude Code: the desktop app and the terminal both pick it up.
# No admin rights, no Node.js and no `claude` command needed. Run it in PowerShell with:
#
#   irm https://raw.githubusercontent.com/Godfrri/InforM3-ClientConnect-MCP/main/install.ps1 | iex
#
# It adds two entries to your Claude Code settings file (%USERPROFILE%\.claude\settings.json, or the folder in
# CLAUDE_CONFIG_DIR): the plugin's marketplace, and the plugin itself, switched on. It backs the file up first,
# and leaves it alone if it can't read it. Claude Code installs the plugin the next time it starts.
& {
  $ErrorActionPreference = 'Stop'
  $marketplace = 'inform3-clientconnect'
  $repo = 'Godfrri/InforM3-ClientConnect-MCP'
  $plugin = "m3-local@$marketplace"

  function Say([string]$text, [string]$color = 'Gray') { Write-Host $text -ForegroundColor $color }

  $configDir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $env:USERPROFILE '.claude' }
  $path = Join-Path $configDir 'settings.json'
  Say ''
  Say 'Installing the m3-local plugin for Claude Code' 'Cyan'
  Say "Settings file: $path"

  # 1. Read the settings, if there are any. Never rewrite a file we can't parse.
  $settings = New-Object PSObject
  $existing = Test-Path -LiteralPath $path
  if ($existing) {
    $text = [System.IO.File]::ReadAllText($path)
    if ($text.Length -gt 0 -and $text[0] -eq [char]0xFEFF) { $text = $text.Substring(1) }
    if ($text.Trim()) {
      try {
        $settings = $text | ConvertFrom-Json
      } catch {
        Say "Stopped: $path isn't valid JSON, so it was left unchanged." 'Red'
        Say 'Fix or remove it (Claude Code recreates it), then run the installer again.' 'Red'
        return
      }
      if ($settings -isnot [System.Management.Automation.PSCustomObject]) {
        Say "Stopped: $path doesn't contain a JSON object, so it was left unchanged." 'Red'
        return
      }
    }
  }

  # 2. Add the marketplace and switch the plugin on.
  function Get-Section($object, [string]$name) {
    $value = $object.PSObject.Properties[$name]
    if ($null -eq $value -or $value.Value -isnot [System.Management.Automation.PSCustomObject]) {
      $section = New-Object PSObject
      $object | Add-Member -NotePropertyName $name -NotePropertyValue $section -Force
      return $section
    }
    return $value.Value
  }
  $marketplaces = Get-Section $settings 'extraKnownMarketplaces'
  $plugins = Get-Section $settings 'enabledPlugins'
  $entry = $marketplaces.PSObject.Properties[$marketplace]
  $alreadyKnown = $entry -and $entry.Value.source.source -eq 'github' -and $entry.Value.source.repo -eq $repo
  $alreadyOn = $plugins.PSObject.Properties[$plugin] -and $plugins.$plugin -eq $true
  if ($alreadyKnown -and $alreadyOn) {
    Say 'm3-local is already set up in this settings file. Nothing to change.' 'Green'
  } else {
    if (-not $alreadyKnown) {
      $source = [PSCustomObject]@{ source = [PSCustomObject]@{ source = 'github'; repo = $repo } }
      $marketplaces | Add-Member -NotePropertyName $marketplace -NotePropertyValue $source -Force
    }
    $plugins | Add-Member -NotePropertyName $plugin -NotePropertyValue $true -Force

    # 3. Back up, then write UTF-8 without a BOM.
    if (-not (Test-Path -LiteralPath $configDir)) { New-Item -ItemType Directory -Path $configDir | Out-Null }
    if ($existing) {
      $backup = "$path.m3-local-backup-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
      Copy-Item -LiteralPath $path -Destination $backup
      Say "Backup:        $backup"
    }
    # Windows PowerShell 5.1 can write arrays as {"value":[...],"Count":n} unless this type data is removed.
    Remove-TypeData System.Array -ErrorAction SilentlyContinue
    $json = $settings | ConvertTo-Json -Depth 100
    [System.IO.File]::WriteAllText($path, $json + [Environment]::NewLine, (New-Object System.Text.UTF8Encoding $false))

    # 4. Check what was written.
    $check = [System.IO.File]::ReadAllText($path) | ConvertFrom-Json
    if ($check.enabledPlugins.$plugin -ne $true -or $check.extraKnownMarketplaces.$marketplace.source.repo -ne $repo) {
      if ($existing) { Copy-Item -LiteralPath $backup -Destination $path -Force }
      Say 'Stopped: the settings file could not be updated as expected, so it was restored.' 'Red'
      return
    }
    Say 'Done: the m3-local plugin is switched on.' 'Green'
  }

  Say ''
  Say 'Next:' 'Cyan'
  Say '  1. Quit Claude completely and open it again. For the desktop app, also quit it from the'
  Say '     system tray if its icon is there. Claude downloads and installs the plugin as it starts.'
  Say "  2. In a new chat, ask Claude: 'set up my M3 tenants'. Have your Backend Service .ionapi files ready."
  Say ''
  Say 'No Node.js on this computer? That is fine: the first time m3-local starts, it downloads a private copy'
  Say '(about 35 MB, from nodejs.org) into your user folder. Nothing is installed system-wide.'
  Say ''
}
