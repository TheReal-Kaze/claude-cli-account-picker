# --- Claude account picker -------------------------------------------------
# Typing `claude` lists every saved login (email / name / plan) and lets you pick one,
# or press N to log in to another account in a fresh, empty setup (~\.claude-accN).
# Skips the menu when CLAUDE_CONFIG_DIR is already set, -p/--print is used,
# input is redirected, or the shell is non-interactive.

function Get-ClaudeAccountInfo([string]$StateFile) {
    if (-not (Test-Path $StateFile)) { return $null }
    try { $a = (Get-Content $StateFile -Raw | ConvertFrom-Json).oauthAccount } catch { return $null }
    if (-not $a -or -not $a.emailAddress) { return $null }
    $name = if ($a.displayName) { $a.displayName } else { $a.fullName }
    $plan = if ($a.planDisplayName) { $a.planDisplayName }
            elseif ($a.organizationType -match '^claude_(.+)$') { (Get-Culture).TextInfo.ToTitleCase($Matches[1]) }  # claude_pro -> Pro
            else { $a.billingType }
    "$($a.emailAddress)  -  $name  [$plan]"
}

function Get-ClaudeAccounts {
    $list = @([pscustomobject]@{ Dir = "$HOME\.claude"; Info = Get-ClaudeAccountInfo "$HOME\.claude.json"; Main = $true })
    Get-ChildItem $HOME -Directory -Filter '.claude-acc*' -ErrorAction SilentlyContinue |
        Sort-Object { [int]($_.Name -replace '\D', '0') } | ForEach-Object {
            $list += [pscustomobject]@{ Dir = $_.FullName; Info = Get-ClaudeAccountInfo "$($_.FullName)\.claude.json"; Main = $false }
        }
    $list
}

# Non-main accounts use the main account's skills, plugins and MCP servers.
# The work is done by ~\.claude\picker\account-share.mjs (shared with the Git Bash picker):
# it links skills/plugins, copies the enabled-plugin list and returns an MCP config file.
$ClaudeSubcommands = 'agents','attach','auth','auto-mode','doctor','gateway','import','install','logs','mcp',
                     'plugin','plugins','purge','respawn','rm','setup-token','stop','kill','ultrareview','update','upgrade'

function claude {
    $exe = (Get-Command claude.exe -CommandType Application | Select-Object -First 1).Source
    $nonInteractive = [Environment]::GetCommandLineArgs() -match '^-NonI' -or [Console]::IsInputRedirected
    if ($env:CLAUDE_CONFIG_DIR -or $nonInteractive -or ($args -contains '-p') -or ($args -contains '--print')) {
        & $exe @args; return
    }

    $accounts = @(Get-ClaudeAccounts)
    $logged   = @($accounts | Where-Object { $_.Info -or $_.Main })

    # weekly usage that claude-hud last saved for each account
    $usage = @()
    $usageScript = "$HOME\.claude\picker\account-usage.mjs"
    if ((Test-Path $usageScript) -and (Get-Command node -ErrorAction SilentlyContinue)) {
        $usage = @(& node $usageScript @($logged | ForEach-Object { $_.Dir }))
    }

    $labels = @()
    for ($i = 0; $i -lt $logged.Count; $i++) {
        $info = if ($logged[$i].Info) { $logged[$i].Info } else { '(not logged in)' }
        if ($i -lt $usage.Count -and $usage[$i]) { $info += "   $($usage[$i])" }
        $labels += "[$($i + 1)] $info"
    }
    $labels += "[N] Log in to another account (fresh setup)"
    $newIdx = $labels.Count - 1

    Write-Host "Which Claude account?  (Up/Down + Enter, or press 1-9 / N, Esc = cancel)" -ForegroundColor Cyan
    foreach ($l in $labels) { Write-Host "" }          # reserve lines (handles scrolling)
    $top = [Console]::CursorTop - $labels.Count
    $sel = 0
    $lastFile = "$HOME/.claude/picker/last-account"                 # start on the account used last
    if (Test-Path $lastFile) {
        $last = (Get-Content $lastFile -Raw).Trim()
        for ($i = 0; $i -lt $logged.Count; $i++) { if ($logged[$i].Dir -eq $last) { $sel = $i } }
    }
    $width = [Console]::BufferWidth - 1
    $cursorWas = [Console]::CursorVisible; [Console]::CursorVisible = $false
    try {
        while ($true) {
            for ($i = 0; $i -lt $labels.Count; $i++) {
                [Console]::SetCursorPosition(0, $top + $i)
                $line = $(if ($i -eq $sel) { "> " } else { "  " }) + $labels[$i]
                if ($line.Length -gt $width) { $line = $line.Substring(0, $width) }
                $fg = if ($i -eq $sel) { 'Black' } elseif ($i -eq $newIdx) { 'Yellow' } else { 'Gray' }
                $bg = if ($i -eq $sel) { 'Cyan' } else { [Console]::BackgroundColor }
                Write-Host $line.PadRight($width) -ForegroundColor $fg -BackgroundColor $bg -NoNewline
            }
            [Console]::SetCursorPosition(0, $top + $labels.Count)
            $k = [Console]::ReadKey($true)
            $c = $k.KeyChar.ToString().ToUpper()
            if     ($k.Key -eq 'UpArrow')   { $sel = ($sel - 1 + $labels.Count) % $labels.Count }
            elseif ($k.Key -eq 'DownArrow') { $sel = ($sel + 1) % $labels.Count }
            elseif ($k.Key -eq 'Home')      { $sel = 0 }
            elseif ($k.Key -eq 'End')       { $sel = $newIdx }
            elseif ($k.Key -eq 'Enter')     { break }
            elseif ($k.Key -eq 'Escape')    { Write-Host "Cancelled."; return }
            elseif ($c -eq 'N')             { $sel = $newIdx; break }
            elseif ($c -match '^[1-9]$' -and [int]$c -le $logged.Count) { $sel = [int]$c - 1; break }
        }
    } finally { [Console]::CursorVisible = $cursorWas }

    if ($sel -eq $newIdx) {
        # reuse a folder whose login never finished, otherwise make the next one
        $spare = $accounts | Where-Object { -not $_.Main -and -not $_.Info } | Select-Object -First 1
        if ($spare) { $dir = $spare.Dir }
        else {
            $n = 2; while (Test-Path "$HOME\.claude-acc$n") { $n++ }
            $dir = "$HOME\.claude-acc$n"
            New-Item -ItemType Directory -Force $dir | Out-Null
        }
        Write-Host "-> New account in $dir (log in when Claude asks)" -ForegroundColor Green
    } else {
        $idx = $sel
        $dir = $logged[$idx].Dir
        Write-Host "-> $(if ($logged[$idx].Info) { $logged[$idx].Info } else { $dir })" -ForegroundColor Green
    }

    try { [IO.File]::WriteAllText($lastFile, $dir) } catch {}
    # Claude Code never remembers "Yes, I trust this folder" for the home folder. If
    # ~\.claude\picker\home-start-dir names a folder, a start from home happens there instead.
    $moved = $false
    $startFile = "$HOME\.claude\picker\home-start-dir"
    if ((Test-Path $startFile) -and ((Get-Location).Path.TrimEnd('\') -eq $HOME.TrimEnd('\'))) {
        $startDir = "$(Get-Content $startFile -Raw)".Trim()
        if ($startDir.StartsWith('~')) { $startDir = $HOME + $startDir.Substring(1) }
        if ($startDir) {
            New-Item -ItemType Directory -Force $startDir | Out-Null
            Push-Location $startDir; $moved = $true
            Write-Host "-> Starting in $startDir" -ForegroundColor Green
        }
    }

    try {
        if ($dir -eq "$HOME\.claude") {
            & $exe @args            # default location, leave env untouched
        } else {
            $extra = @()
            $share = "$HOME\.claude\picker\account-share.mjs"
            if ((Test-Path $share) -and (Get-Command node -ErrorAction SilentlyContinue)) {
                $cfg = & node $share $dir
                $isSub = $args.Count -gt 0 -and $ClaudeSubcommands -contains $args[0]
                if ($cfg -and -not $isSub -and -not ($args -match 'mcp-config')) { $extra = @('--mcp-config', "$cfg") }
            }
            $env:CLAUDE_CONFIG_DIR = $dir
            try { & $exe @args @extra } finally { Remove-Item Env:CLAUDE_CONFIG_DIR -ErrorAction SilentlyContinue }
        }
    } finally { if ($moved) { Pop-Location } }
}
# ---------------------------------------------------------------------------
