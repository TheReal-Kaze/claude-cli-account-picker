<#
.SYNOPSIS
  Installs the Claude account picker on Windows (PowerShell, Git Bash and optionally cmd.exe).
.DESCRIPTION
  Copies picker\ to ~\.claude\picker, then adds one line to your PowerShell profile and,
  if Git Bash is used, one line to ~\.bashrc. Nothing in Claude Code itself is changed.
.PARAMETER Cmd
  Also make `claude` show the picker in Command Prompt, by putting ~\.claude\picker\bin
  first in your user PATH.
.PARAMETER Uninstall
  Remove the profile lines and the PATH entry. Account folders and ~\.claude\picker stay.
.PARAMETER UserHome
  Home folder to install into. Only for testing.
.PARAMETER ProfilePath
  PowerShell profile to edit. Only for testing.
#>
param(
    [switch]$Cmd,
    [switch]$Uninstall,
    [string]$UserHome = $HOME,
    [string]$ProfilePath = $PROFILE.CurrentUserAllHosts
)
$ErrorActionPreference = 'Stop'

$picker  = Join-Path $UserHome '.claude\picker'
$binDir  = Join-Path $picker 'bin'
$bashrc  = Join-Path $UserHome '.bashrc'
$psLine  = '. "$HOME\.claude\picker\picker.ps1"   # Claude account picker'
$shLine  = '[ -f "$HOME/.claude/picker/picker.sh" ] && . "$HOME/.claude/picker/picker.sh"   # Claude account picker'
$marker  = 'Claude account picker'
$realHome = $UserHome -eq $HOME

# Startup files are edited byte for byte (Latin-1 maps every byte to one character), so
# whatever encoding and other content the file has is written back unchanged.
$bytewise = [Text.Encoding]::GetEncoding(28591)
function Read-StartupFile([string]$File) {
    if (-not (Test-Path $File)) { return '' }
    $bytes = [IO.File]::ReadAllBytes($File)
    if ($bytes.Length -ge 2 -and (($bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) -or ($bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF))) {
        throw "$File is saved as UTF-16. Add this line to it yourself: $psLine"
    }
    $bytewise.GetString($bytes)
}

function Remove-PickerLine([string]$File) {
    if (-not (Test-Path $File)) { return }
    $text = Read-StartupFile $File
    $new  = [regex]::Replace($text, "(?m)^.*picker[\\/]picker\.(ps1|sh).*$marker.*(\r?\n|$)", '')
    if ($new -ne $text) { [IO.File]::WriteAllBytes($File, $bytewise.GetBytes($new)); Write-Host "  removed picker line from $File" }
}

function Add-PickerLine([string]$File, [string]$Line, [string]$Newline) {
    $dir = Split-Path $File -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
    $text = Read-StartupFile $File
    if ($text -match 'picker[\\/]picker\.(ps1|sh)') { Write-Host "  $File already loads the picker"; return }
    if ($text -and -not $text.EndsWith("`n")) { $text += $Newline }
    [IO.File]::WriteAllBytes($File, $bytewise.GetBytes($text + $Line + $Newline))
    Write-Host "  added picker line to $File"
}

function Set-UserPathEntry([string]$Dir, [bool]$Present) {
    # Read and write the raw value so %VARIABLES% in PATH stay as they are.
    $key = Get-Item HKCU:\Environment
    $old = $key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
    $rest = @($old -split ';' | Where-Object { $_ -and $_.TrimEnd('\') -ne $Dir.TrimEnd('\') })
    $new = if ($Present) { (@($Dir) + $rest) -join ';' } else { $rest -join ';' }
    if ($new -eq $old) { return }
    Set-ItemProperty HKCU:\Environment -Name Path -Value $new -Type ExpandString
    [Environment]::SetEnvironmentVariable('CLAUDE_PICKER_REFRESH', $null, 'User')   # tells Windows PATH changed
    Write-Host "  user PATH updated ($(if ($Present) { 'added' } else { 'removed' }) $Dir)"
}

if ($Uninstall) {
    Write-Host "Removing the Claude account picker hooks..."
    Remove-PickerLine $ProfilePath
    Remove-PickerLine $bashrc
    if ($realHome) { Set-UserPathEntry $binDir $false }
    Write-Host "Done. Your account folders (~\.claude-accN) and $picker were left in place."
    return
}

if (-not (Get-Command claude.exe -ErrorAction SilentlyContinue)) {
    Write-Warning "claude.exe is not in PATH. Install Claude Code first, or the picker will have nothing to start."
}
if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    Write-Warning "node is not in PATH. The menu will work, but skills, plugins and MCP servers will not be shared."
}

Write-Host "Installing the Claude account picker..."
New-Item -ItemType Directory -Force $binDir | Out-Null
$src = Join-Path $PSScriptRoot 'picker'
Copy-Item (Join-Path $src '*') $picker -Recurse -Force
Write-Host "  copied files to $picker"

Add-PickerLine $ProfilePath $psLine "`r`n"
# Git Bash: only touch ~/.bashrc when bash is installed or the file is already there
if ((Test-Path $bashrc) -or (Get-Command bash -ErrorAction SilentlyContinue)) { Add-PickerLine $bashrc $shLine "`n" }

if ($Cmd) {
    if ($realHome) { Set-UserPathEntry $binDir $true } else { Write-Host "  (test home: PATH not changed)" }
}

Write-Host "Done. Open a new terminal and type: claude"
