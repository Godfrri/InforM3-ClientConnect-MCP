# Installs the m3-local plugin for Claude Code: the desktop app and the terminal both pick it up.
# No admin rights, no Node.js and no `claude` command needed. Run it in PowerShell with:
#
#   irm https://raw.githubusercontent.com/Godfrri/InforM3-ClientConnect-MCP/main/install.ps1 | iex
#
# It adds two entries to your Claude Code settings file (%USERPROFILE%\.claude\settings.json, or the folder in
# CLAUDE_CONFIG_DIR): the plugin's marketplace, and the plugin itself, switched on. It backs the file up first,
# and leaves it alone if it can't read it. Claude Code installs the plugin the next time it starts.
# With Git, it also turns on Claude Code's auto-update for this marketplace, so later versions arrive by themselves.
# Run again, it updates m3-local at once: if Claude Code's copy is older than the newest on GitHub, it clears that
# copy (backing up Claude Code's plugin record first), and Claude Code installs the newest version at its next start.
# It also deletes the copies of m3-local from before 0.11.0 that Claude Code keeps in its plugins folder.
& {
  $ErrorActionPreference = 'Stop'
  $marketplace = 'inform3-clientconnect'
  $repo = 'Godfrri/InforM3-ClientConnect-MCP'
  $plugin = "m3-local@$marketplace"

  function Say([string]$text, [string]$color = 'Gray') { Write-Host $text -ForegroundColor $color }
  # Puts the finished temp file $temp in place of $dest. Never `Move-Item -Force`: in Windows PowerShell 5.1 it
  # deletes $dest first, so a move that then fails (the temp file held open, e.g. by antivirus) leaves no file at all.
  # File.Replace swaps the two in one step, keeping the old file as $dest.m3-local-old until it is done; if it fails
  # half way with $dest gone, the old file is put back. A plain move only when there is no $dest yet.
  function Set-M3File([string]$temp, [string]$dest) {
    if (-not (Test-Path -LiteralPath $dest)) {
      [System.IO.File]::Move($temp, $dest)
      return
    }
    $old = "$dest.m3-local-old"
    if (Test-Path -LiteralPath $old -PathType Leaf) { Remove-Item -LiteralPath $old -Force }
    try {
      [System.IO.File]::Replace($temp, $dest, $old)
    } catch {
      if (-not (Test-Path -LiteralPath $dest) -and (Test-Path -LiteralPath $old -PathType Leaf)) { [System.IO.File]::Move($old, $dest) }
      throw
    }
    Remove-Item -LiteralPath $old -Force -ErrorAction SilentlyContinue
  }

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
  # Claude Code fetches a GitHub marketplace with git. Without git, download the marketplace here instead and
  # register it as a local folder; running this installer again updates it.
  $useGit = [bool](Get-Command git -ErrorAction SilentlyContinue)
  if ($useGit) {
    $wanted = [PSCustomObject]@{ source = 'github'; repo = $repo }
  } else {
    $folder = Join-Path $env:LOCALAPPDATA 'm3-local\marketplace'
    Say 'Git is not installed, so this installer downloads the plugin itself.'
    $zip = Join-Path $env:TEMP "m3-local-marketplace-$PID.zip"
    $unpack = Join-Path $env:TEMP "m3-local-marketplace-$PID"
    try {
      Invoke-WebRequest -UseBasicParsing -Uri "https://github.com/$repo/archive/refs/heads/main.zip" -OutFile $zip
      if (Test-Path -LiteralPath $unpack) { Remove-Item -LiteralPath $unpack -Recurse -Force }
      Expand-Archive -LiteralPath $zip -DestinationPath $unpack -Force
      $inner = Get-ChildItem -LiteralPath $unpack -Directory | Select-Object -First 1
      if (-not $inner -or -not (Test-Path -LiteralPath (Join-Path $inner.FullName '.claude-plugin\marketplace.json'))) {
        throw 'the download does not contain a plugin marketplace'
      }
      New-Item -ItemType Directory -Force -Path (Split-Path $folder) | Out-Null
      if (Test-Path -LiteralPath $folder) { Remove-Item -LiteralPath $folder -Recurse -Force }
      Move-Item -LiteralPath $inner.FullName -Destination $folder
    } catch {
      Say "Stopped: couldn't download the plugin from GitHub ($($_.Exception.Message))." 'Red'
      Say 'Check the internet connection, or install Git for Windows (https://git-scm.com) and run the installer again.' 'Red'
      return
    } finally {
      Remove-Item -LiteralPath $zip, $unpack -Recurse -Force -ErrorAction SilentlyContinue
    }
    Say "Plugin files:  $folder"
    $wanted = [PSCustomObject]@{ source = 'directory'; path = $folder }
  }

  # With Git, Claude Code's own auto-update keeps m3-local current: it is off for a marketplace like this one unless
  # "autoUpdate": true is on its extraKnownMarketplaces entry (Claude Code copies that into its own records). It then
  # fetches new versions in the background during a session and uses them from the next start. Without Git there is
  # nothing for it to fetch (the marketplace is the folder this installer downloads), so it is left off.
  $wantAuto = $useGit
  $marketplaces = Get-Section $settings 'extraKnownMarketplaces'
  $plugins = Get-Section $settings 'enabledPlugins'
  $entry = $marketplaces.PSObject.Properties[$marketplace]
  $current = if ($entry) { $entry.Value.source } else { $null }
  $alreadyKnown = $current -and $current.source -eq $wanted.source -and $current.repo -eq $wanted.repo -and $current.path -eq $wanted.path
  $alreadyOn = $plugins.PSObject.Properties[$plugin] -and $plugins.$plugin -eq $true
  $alreadyAuto = -not $wantAuto -or ($alreadyKnown -and $entry.Value.autoUpdate -is [bool] -and $entry.Value.autoUpdate)
  if ($alreadyKnown -and $alreadyOn -and $alreadyAuto) {
    Say 'm3-local is already set up in this settings file.' 'Green'
  } else {
    if (-not $alreadyKnown) {
      $newEntry = [PSCustomObject]@{ source = $wanted }
      if ($wantAuto) { $newEntry | Add-Member -NotePropertyName autoUpdate -NotePropertyValue $true }
      $marketplaces | Add-Member -NotePropertyName $marketplace -NotePropertyValue $newEntry -Force
    } elseif (-not $alreadyAuto) {
      # Only this one field of the entry changes.
      $entry.Value | Add-Member -NotePropertyName autoUpdate -NotePropertyValue $true -Force
    }
    $plugins | Add-Member -NotePropertyName $plugin -NotePropertyValue $true -Force

    # 3. Back up, then write UTF-8 without a BOM.
    if (-not (Test-Path -LiteralPath $configDir)) { New-Item -ItemType Directory -Path $configDir | Out-Null }
    $backup = $null
    if ($existing) {
      $backup = "$path.m3-local-backup-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
      Copy-Item -LiteralPath $path -Destination $backup
      Say "Backup:        $backup"
    }
    # Windows PowerShell 5.1 can write arrays as {"value":[...],"Count":n} unless this type data is removed.
    Remove-TypeData System.Array -ErrorAction SilentlyContinue
    $json = $settings | ConvertTo-Json -Depth 100

    # 4. Write a temporary file, check it, then put it in place, so a failure never leaves a half-written file.
    $temp = "$path.m3-local-new"
    try {
      [System.IO.File]::WriteAllText($temp, $json + [Environment]::NewLine, (New-Object System.Text.UTF8Encoding $false))
      $check = [System.IO.File]::ReadAllText($temp) | ConvertFrom-Json
      if ($check.enabledPlugins.$plugin -ne $true -or $check.extraKnownMarketplaces.$marketplace.source.source -ne $wanted.source -or
          ($wantAuto -and $check.extraKnownMarketplaces.$marketplace.autoUpdate -ne $true)) {
        throw 'the new settings did not contain the plugin'
      }
      Set-M3File $temp $path
    } catch {
      if ($backup -and -not (Test-Path -LiteralPath $path) -and (Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $backup -Destination $path }
      if (Test-Path -LiteralPath $temp -PathType Leaf) { Remove-Item -LiteralPath $temp -Force -ErrorAction SilentlyContinue }
      Say "Stopped: the settings file could not be updated ($($_.Exception.Message)). It was left as it was." 'Red'
      return
    }
    if ($wantAuto) {
      Say 'Done: the m3-local plugin is switched on, with automatic updates.' 'Green'
    } else {
      Say 'Done: the m3-local plugin is switched on.' 'Green'
    }
  }

  # 5. Update now (Git only; without Git the download above already replaced the plugin files). Claude Code keeps its
  # own clone of the marketplace and a record of the installed version. Auto-update (step 2) refreshes them only
  # during a session, and installs made before it was turned on never looked for updates at all. So if that clone or
  # record isn't at the newest commit on GitHub (an older release, or the history from before the repository was
  # recreated), the clone is moved away and the plugin's record removed: Claude Code then fetches the newest m3-local
  # at its next start, as on a first install. Nothing is changed when GitHub can't be reached, and nothing outside
  # Claude Code's marketplaces folder.
  function Invoke-M3Git([string[]]$GitArgs) {
    # The repository is public: never ask for a sign-in, and give up on a stalled connection.
    $ErrorActionPreference = 'Continue'
    $savedPrompt = $env:GIT_TERMINAL_PROMPT
    $savedGcm = $env:GCM_INTERACTIVE
    $env:GIT_TERMINAL_PROMPT = '0'
    $env:GCM_INTERACTIVE = 'never'
    try {
      $out = & git -c credential.helper= -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=20 @GitArgs 2>$null
      return [PSCustomObject]@{ Ok = ($LASTEXITCODE -eq 0); Text = ((@($out) -join "`n").Trim()) }
    } catch {
      return [PSCustomObject]@{ Ok = $false; Text = '' }
    } finally {
      $env:GIT_TERMINAL_PROMPT = $savedPrompt
      $env:GCM_INTERACTIVE = $savedGcm
    }
  }
  function Read-M3Json([string]$file) {
    $text = [System.IO.File]::ReadAllText($file)
    if ($text.Length -gt 0 -and $text[0] -eq [char]0xFEFF) { $text = $text.Substring(1) }
    $value = $text | ConvertFrom-Json
    if ($value -isnot [System.Management.Automation.PSCustomObject]) { throw "$file doesn't contain a JSON object" }
    return $value
  }
  if ($useGit) {
    try {
      $pluginsRoot = if ($env:CLAUDE_CODE_PLUGIN_CACHE_DIR) { $env:CLAUDE_CODE_PLUGIN_CACHE_DIR } else { Join-Path $configDir 'plugins' }
      $knownPath = Join-Path $pluginsRoot 'known_marketplaces.json'
      $recordsPath = Join-Path $pluginsRoot 'installed_plugins.json'
      $known = if (Test-Path -LiteralPath $knownPath) { (Read-M3Json $knownPath).PSObject.Properties[$marketplace] } else { $null }
      # Only when Claude Code already has this GitHub marketplace (a first install has nothing to update), and only
      # its own copy, directly in its marketplaces folder: a clone of this repository (or a broken one with no .git).
      $ours = $known -and $known.Value.source.source -eq 'github' -and $known.Value.source.repo -eq $repo
      $clone = $null
      $elsewhere = $false
      if ($ours -and $known.Value.installLocation -is [string] -and (Test-Path -LiteralPath $known.Value.installLocation)) {
        $location = [System.IO.Path]::GetFullPath($known.Value.installLocation)
        $marketplacesDir = [System.IO.Path]::GetFullPath((Join-Path $pluginsRoot 'marketplaces')).TrimEnd('\', '/')
        $hasGit = Test-Path -LiteralPath (Join-Path $location '.git')
        $origin = if ($hasGit) { Invoke-M3Git @('-C', $location, 'config', '--get', 'remote.origin.url') } else { $null }
        $ourOrigin = $origin -and $origin.Ok -and $origin.Text -match "github\.com[:/]$([regex]::Escape($repo))(\.git)?/?$"
        $inPlace = (Split-Path $location -Parent).TrimEnd('\', '/') -eq $marketplacesDir
        # A copy without .git only when it carries this marketplace's own name, as Claude Code names its clones.
        $brokenOurs = -not $hasGit -and (Split-Path $location -Leaf) -eq $marketplace
        if ($inPlace -and ($ourOrigin -or $brokenOurs)) {
          $clone = $location
        } else {
          $elsewhere = $true
        }
      }
      $records = if ($ours -and (Test-Path -LiteralPath $recordsPath)) { Read-M3Json $recordsPath } else { $null }
      $record = if ($records -and $records.plugins) { $records.plugins.PSObject.Properties[$plugin] } else { $null }
      if ($elsewhere) {
        Say "Claude Code's copy of the m3-local marketplace isn't the usual clone ($location), so it was left as it is." 'Yellow'
      } elseif ($clone -or $record) {
        $remote = Invoke-M3Git @('ls-remote', "https://github.com/$repo.git", 'HEAD')
        $newest = if ($remote.Ok -and $remote.Text -match '^([0-9a-f]{40})\s') { $Matches[1] } else { $null }
        if (-not $newest) {
          Say "Couldn't check GitHub for a newer m3-local, so nothing was updated. Check the internet connection and run the installer again." 'Yellow'
        } else {
          $cloneHead = if ($clone) { Invoke-M3Git @('-C', $clone, 'rev-parse', 'HEAD') } else { $null }
          $cloneOld = $clone -and -not ($cloneHead.Ok -and $cloneHead.Text -eq $newest)
          $recordOld = $record -and @($record.Value | Where-Object { $_.gitCommitSha -and $_.gitCommitSha -ne $newest }).Count -gt 0
          if (-not ($cloneOld -or $recordOld)) {
            Say 'm3-local is up to date.' 'Green'
          } else {
            # Move the clone aside first (a folder in use can't be moved, and then nothing has changed), then remove the
            # record; if that fails, the clone goes back. Leftovers of earlier runs are removed first.
            Get-ChildItem -LiteralPath $pluginsRoot -Directory -Force -Filter '.m3-local-old-marketplace-*' -ErrorAction SilentlyContinue |
              ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue }
            $aside = Join-Path $pluginsRoot ".m3-local-old-marketplace-$(Get-Date -Format 'yyyyMMddHHmmss')-$PID"
            if ($clone) { Move-Item -LiteralPath $clone -Destination $aside }
            $recordsBackup = $null
            $recordsTemp = "$recordsPath.m3-local-new"
            try {
              if ($record) {
                $recordsBackup = "$recordsPath.m3-local-backup-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
                Copy-Item -LiteralPath $recordsPath -Destination $recordsBackup
                $records.plugins.PSObject.Properties.Remove($plugin)
                Remove-TypeData System.Array -ErrorAction SilentlyContinue
                [System.IO.File]::WriteAllText($recordsTemp, ($records | ConvertTo-Json -Depth 100) + [Environment]::NewLine, (New-Object System.Text.UTF8Encoding $false))
                if ((Read-M3Json $recordsTemp).plugins.PSObject.Properties[$plugin]) { throw 'the record was still there' }
                Set-M3File $recordsTemp $recordsPath
              }
            } catch {
              # Every plugin's install record is in that file: never leave it missing.
              if ($recordsBackup -and -not (Test-Path -LiteralPath $recordsPath) -and (Test-Path -LiteralPath $recordsBackup)) {
                Copy-Item -LiteralPath $recordsBackup -Destination $recordsPath
              }
              if (Test-Path -LiteralPath $recordsTemp -PathType Leaf) { Remove-Item -LiteralPath $recordsTemp -Force -ErrorAction SilentlyContinue }
              if ($clone -and (Test-Path -LiteralPath $aside) -and -not (Test-Path -LiteralPath $clone)) { Move-Item -LiteralPath $aside -Destination $clone }
              throw
            }
            Remove-Item -LiteralPath $aside -Recurse -Force -ErrorAction SilentlyContinue
            Say 'Update: Claude Code had an older copy of m3-local. It was cleared, so Claude installs the newest m3-local the next time it starts.' 'Green'
          }
        }
      }
    } catch {
      Say "m3-local was not updated ($($_.Exception.Message))." 'Yellow'
      Say 'Quit Claude completely (also from the system tray), then run the installer again.' 'Yellow'
    }
  }

  # 5b. Remove every copy of m3-local from before 0.11.0, with or without Git. Those builds held the tool code itself;
  # since 0.11.0 the tools run on the m3-local service. Claude Code keeps each version it installed in
  # <plugins>\cache\inform3-clientconnect\m3-local\<version> and unpacks each server bundle into <plugins>\mcpb\, and
  # removes old ones only after days or weeks. A copy in use (Claude still running) can't be moved and is left as it
  # is: the next run of the installer, after Claude is quit, removes it. Newer copies and other plugins are not touched.
  function Remove-M3OldCopies([string]$pluginsRoot) {
    $result = [PSCustomObject]@{ Removed = 0; Busy = 0 }
    if (-not $pluginsRoot -or -not (Test-Path -LiteralPath $pluginsRoot -PathType Container)) { return $result }
    $first = [version]'0.11.0'
    $isOld = {
      param($text)
      $v = $null
      return ($text -is [string]) -and [version]::TryParse($text, [ref]$v) -and $v -lt $first
    }
    # Leftovers of an earlier run whose delete didn't finish.
    Get-ChildItem -LiteralPath $pluginsRoot -Directory -Force -Filter '.m3-local-old-copy-*' -ErrorAction SilentlyContinue |
      ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue }
    $old = New-Object System.Collections.Generic.List[string]
    $versions = Join-Path $pluginsRoot 'cache\inform3-clientconnect\m3-local'
    if (Test-Path -LiteralPath $versions -PathType Container) {
      Get-ChildItem -LiteralPath $versions -Directory -Force | Where-Object { & $isOld $_.Name } | ForEach-Object { $old.Add($_.FullName) }
    }
    $bundles = Join-Path $pluginsRoot 'mcpb'
    if (Test-Path -LiteralPath $bundles -PathType Container) {
      foreach ($dir in Get-ChildItem -LiteralPath $bundles -Directory -Force) {
        # The bundle's manifest.json, at the top of its folder or one folder down.
        $manifests = @(Join-Path $dir.FullName 'manifest.json') +
          @(Get-ChildItem -LiteralPath $dir.FullName -Directory -Force -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'manifest.json' })
        foreach ($manifest in $manifests) {
          if (-not (Test-Path -LiteralPath $manifest -PathType Leaf)) { continue }
          try {
            $m = [System.IO.File]::ReadAllText($manifest).TrimStart([char]0xFEFF) | ConvertFrom-Json
            if ($m.name -eq 'm3-local' -and (& $isOld $m.version)) { $old.Add($dir.FullName); break }
          } catch { }
        }
      }
    }
    $i = 0
    foreach ($folder in $old) {
      # Moved aside first: a folder in use can't be moved, and then it is left whole rather than half deleted.
      $i++
      $aside = Join-Path $pluginsRoot ".m3-local-old-copy-$(Get-Date -Format 'yyyyMMddHHmmss')-$PID-$i"
      try {
        Move-Item -LiteralPath $folder -Destination $aside -ErrorAction Stop
      } catch {
        $result.Busy++
        continue
      }
      Remove-Item -LiteralPath $aside -Recurse -Force -ErrorAction SilentlyContinue
      $result.Removed++
    }
    return $result
  }
  try {
    $oldCopies = Remove-M3OldCopies $(if ($env:CLAUDE_CODE_PLUGIN_CACHE_DIR) { $env:CLAUDE_CODE_PLUGIN_CACHE_DIR } else { Join-Path $configDir 'plugins' })
    if ($oldCopies.Removed) { Say "Removed $($oldCopies.Removed) old cop$(if ($oldCopies.Removed -eq 1) { 'y' } else { 'ies' }) of m3-local (from before 0.11.0)." 'Green' }
    if ($oldCopies.Busy) {
      Say "$($oldCopies.Busy) old cop$(if ($oldCopies.Busy -eq 1) { 'y' } else { 'ies' }) of m3-local could not be removed because Claude is using it." 'Yellow'
      Say 'Quit Claude completely (also from the system tray), then run the installer again.' 'Yellow'
    }
  } catch {
    Say "Old copies of m3-local were not removed ($($_.Exception.Message)). Quit Claude completely, then run the installer again." 'Yellow'
  }

  # 6. The license key: asked once, only in an interactive session and only if there is none yet. The relay reads the
  # key from M3_LICENSE_KEY, then license.txt next to tenants.json, then "license" in tenants.json, and so does this
  # check. Saved to license.txt; tenants.json is never touched.
  # A key is 32 capital letters or digits (or the older m3l_ and 32 letters or digits); a mistyped one is asked for once more, then not saved.
  function Get-M3LicenseSource([string]$tenantsFile) {
    if ($env:M3_LICENSE_KEY -and $env:M3_LICENSE_KEY.Trim()) { return 'M3_LICENSE_KEY' }
    $txt = Join-Path (Split-Path $tenantsFile) 'license.txt'
    if ((Test-Path -LiteralPath $txt) -and [System.IO.File]::ReadAllText($txt).Trim().TrimStart([char]0xFEFF).Trim()) { return 'license.txt' }
    if (Test-Path -LiteralPath $tenantsFile) {
      try {
        $registry = [System.IO.File]::ReadAllText($tenantsFile).TrimStart([char]0xFEFF) | ConvertFrom-Json
        if ($registry -and $registry.PSObject.Properties['license'] -and $registry.license -is [string] -and $registry.license.Trim()) { return 'tenants.json' }
      } catch { }
    }
    return $null
  }
  function Test-M3LicenseKey([string]$key) { return [bool]($key -and $key.Trim() -cmatch '^(?:m3l_[A-Za-z0-9]{32}|[A-Z0-9]{32})$') }
  function Read-M3LicenseKey([string]$prompt) {
    $secure = Read-Host $prompt -AsSecureString
    $bstr = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { return [System.Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) } finally { [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
  }
  try {
    $tenantsPath = if ($env:M3_TENANTS_FILE) { $env:M3_TENANTS_FILE } else { Join-Path $env:USERPROFILE '.m3-tenants\tenants.json' }
    $licenseDir = Split-Path $tenantsPath
    $licensePath = Join-Path $licenseDir 'license.txt'
    $hasLicense = [bool](Get-M3LicenseSource $tenantsPath)
    $interactive = [Environment]::UserInteractive -and -not [Console]::IsInputRedirected
    if (-not $hasLicense -and $interactive) {
      Say ''
      $licenseKey = Read-M3LicenseKey 'License key for m3-local (ask Godfrri; press Enter to skip) '
      if ($licenseKey -and $licenseKey.Trim() -and -not (Test-M3LicenseKey $licenseKey)) {
        Say 'That is not an m3-local license key: it has 32 capital letters or digits.' 'Yellow'
        $licenseKey = Read-M3LicenseKey 'Try again (press Enter to skip) '
        if ($licenseKey -and $licenseKey.Trim() -and -not (Test-M3LicenseKey $licenseKey)) {
          Say 'Still not a license key, so nothing was saved. Run the installer again when you have the key.' 'Yellow'
          $licenseKey = $null
        }
      }
      if ($licenseKey -and $licenseKey.Trim()) {
        if ($licenseDir -and -not (Test-Path -LiteralPath $licenseDir)) { New-Item -ItemType Directory -Path $licenseDir | Out-Null }
        $licenseTemp = "$licensePath.new"
        [System.IO.File]::WriteAllText($licenseTemp, $licenseKey.Trim() + [Environment]::NewLine, (New-Object System.Text.UTF8Encoding $false))
        Set-M3File $licenseTemp $licensePath
        Say 'License key saved.' 'Green'
      }
      $licenseKey = $null
    }
  } catch {
    $licenseKey = $null
    if ($licenseTemp -and (Test-Path -LiteralPath $licenseTemp -PathType Leaf)) { Remove-Item -LiteralPath $licenseTemp -Force -ErrorAction SilentlyContinue }
    Say "The license key was not saved. Put it in a file called license.txt in the .m3-tenants folder yourself (see the README)." 'Yellow'
  }

  Say ''
  Say 'Next:' 'Cyan'
  Say '  1. Quit Claude completely and open it again. For the desktop app, also quit it from the'
  Say '     system tray if its icon is there. Claude installs the plugin as it starts.'
  Say "  2. In a new chat, ask Claude: 'set up my M3 tenants'. Have your Backend Service .ionapi files ready."
  if ($useGit) {
    Say '  m3-local updates itself: Claude fetches new versions in the background and uses them from its next start.'
  } else {
    Say '  To update m3-local later, run this installer again, then quit Claude completely and open it again.'
  }
  Say ''
  Say 'No Node.js on this computer? That is fine: the first time m3-local starts, it downloads a private copy'
  Say '(about 35 MB, from nodejs.org) into your user folder. Nothing is installed system-wide.'
  Say ''
}
