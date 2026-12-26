#Requires -Version 5.1
if ($args.Count -ne 0) { throw 'Usage: install.ps1' }
$TargetHome = if ($env:DOTFILES_TARGET_HOME) { $env:DOTFILES_TARGET_HOME } else { $HOME }
$backupRoot = Join-Path $TargetHome '.local/share/dotfiles/backups'
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$setupDir = Join-Path $PSScriptRoot '.config/dotfiles'
$script:Failed = $false
$env:GIT_OPTIONAL_LOCKS = '0'

function Fail([string]$Message) {
    Write-Host "FAIL $Message"
    $script:Failed = $true
}

function Invoke-Native([string]$Command, [string[]]$Arguments) {
    $ErrorActionPreference = 'Continue'
    $output = & $Command @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "$Command failed ($LASTEXITCODE): $output"
    }
    $output
}

function Test-Tool([string]$Name) {
    if (-not (Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue)) { return $false }
    try {
        $null = Invoke-Native $Name @('--version')
        return $true
    } catch { return $false }
}

function Refresh-CommandPath {
    $paths = @($env:Path, [Environment]::GetEnvironmentVariable('Path', 'User'),
        [Environment]::GetEnvironmentVariable('Path', 'Machine'),
        (Join-Path $HOME '.local/bin'), (Join-Path $HOME '.local/bin/codex'))
    if ($env:LOCALAPPDATA) { $paths += Join-Path $env:LOCALAPPDATA 'Microsoft/WinGet/Links' }
    if ($env:ProgramFiles) { $paths += Join-Path $env:ProgramFiles 'Git/cmd' }
    $env:Path = ($paths | Where-Object { $_ }) -join [IO.Path]::PathSeparator
}

function Get-TreeSignature([string]$Directory) {
    $root = [IO.Path]::GetFullPath($Directory).TrimEnd([char[]]'\/')
    @(Get-ChildItem -LiteralPath $Directory -Recurse -Force -File | ForEach-Object {
        $relative = $_.FullName.Substring($root.Length).Replace('\', '/')
        "$relative`t$((Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash)"
    } | Sort-Object) -join "`n"
}

function Sync-Content([string]$Target, [string]$Source, [string]$Text) {
    $exists = $null -ne (Get-Item -LiteralPath $Target -Force -ErrorAction SilentlyContinue)
    $directory = -not [string]::IsNullOrEmpty($Source)
    $equal = $false
    if ($directory) {
        if (-not (Test-Path -LiteralPath $Source -PathType Container)) { throw "Missing source: $Source" }
        if (Test-Path -LiteralPath $Target -PathType Container) {
            $equal = (Get-TreeSignature $Source) -ceq (Get-TreeSignature $Target)
        }
    } elseif (Test-Path -LiteralPath $Target -PathType Leaf) {
        $bytes = [Text.UTF8Encoding]::new($false).GetBytes($Text)
        $equal = [Convert]::ToBase64String($bytes) -ceq [Convert]::ToBase64String([IO.File]::ReadAllBytes($Target))
    }
    if ($equal) { Write-Host "OK config $Target"; return }
    $parent = Split-Path -Parent $Target
    $null = New-Item -ItemType Directory -Force -Path $parent
    $stage = Join-Path $parent ('.dotfiles.' + [guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory -Path $stage
    $backup = $null
    try {
        $content = Join-Path $stage 'content'
        if ($directory) { Copy-Item -LiteralPath $Source -Destination $content -Recurse -Force }
        else { [IO.File]::WriteAllText($content, $Text, [Text.UTF8Encoding]::new($false)) }
        if ($exists) {
            $backupDir = Join-Path $backupRoot ([guid]::NewGuid().ToString('N'))
            $null = New-Item -ItemType Directory -Path $backupDir
            $backup = Join-Path $backupDir (Split-Path -Leaf $Target)
            Move-Item -LiteralPath $Target -Destination $backup
            Write-Host "BACKUP $backup"
        }
        try { Move-Item -LiteralPath $content -Destination $Target }
        catch {
            if ($backup) { Move-Item -LiteralPath $backup -Destination $Target }
            throw
        }
        Write-Host "OK copied $Target"
    } finally { Remove-Item -LiteralPath $stage -Recurse -Force }
}

function Ensure-Source([string]$Repository, [string]$Pin) {
    $cache = Join-Path $cacheRoot $Pin
    if (Test-Path -LiteralPath $cache) {
        $head = Invoke-Native 'git' @('-C', $cache, 'rev-parse', 'HEAD')
        $dirty = Invoke-Native 'git' @('-C', $cache, 'status', '--porcelain', '--untracked-files=all')
        if ($head -ne $Pin -or $dirty) { throw "Changed skill snapshot: $cache" }
        return $true
    }
    $null = New-Item -ItemType Directory -Force -Path $cacheRoot
    $stage = Join-Path $cacheRoot ('.fetch.' + [guid]::NewGuid().ToString('N'))
    try {
        $null = Invoke-Native 'git' @('init', '--quiet', $stage)
        $null = Invoke-Native 'git' @('-C', $stage, 'remote', 'add', 'origin', $Repository)
        $null = Invoke-Native 'git' @('-C', $stage, '-c', 'core.autocrlf=false', 'fetch', '--quiet', '--depth', '1', 'origin', $Pin)
        $null = Invoke-Native 'git' @('-C', $stage, '-c', 'core.autocrlf=false', 'checkout', '--quiet', '--detach', 'FETCH_HEAD')
        if ((Invoke-Native 'git' @('-C', $stage, 'rev-parse', 'HEAD')) -ne $Pin) { throw 'Skill commit does not match its pin.' }
        Move-Item -LiteralPath $stage -Destination $cache
    } finally {
        if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
    }
    return $true
}

if ($env:OS -ne 'Windows_NT') { Write-Error 'Use install.sh on macOS.'; exit 2 }
Refresh-CommandPath
$codexDir = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $TargetHome '.codex' }
$claudeDir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $TargetHome '.claude' }

foreach ($line in Get-Content -LiteralPath (Join-Path $setupDir 'packages.tsv')) {
    if (-not $line -or $line.StartsWith('#')) { continue }
    $tool, $macKind, $macPackage, $kind, $package = $line.Split("`t")
    if (Test-Tool $tool) { Write-Host "OK tool $tool"; continue }
    try {
        if ($kind -eq 'winget') {
            $null = Invoke-Native 'winget' @('install', '--id', $package, '--exact', '--source', 'winget', '--disable-interactivity')
        } elseif ($kind -eq 'native' -and $tool -eq 'codex') {
            $installer = Join-Path ([IO.Path]::GetTempPath()) ("codex-install-$([guid]::NewGuid().ToString('N')).ps1")
            try {
                Invoke-WebRequest -UseBasicParsing -Uri $package -OutFile $installer
                $null = Invoke-Native 'powershell.exe' @('-NoProfile', '-File', $installer)
            } finally {
                if (Test-Path -LiteralPath $installer) { Remove-Item -LiteralPath $installer -Force }
            }
        } else { throw "Unknown installation method: $kind" }
        Refresh-CommandPath
        if (-not (Test-Tool $tool)) { throw "Installed tool is unavailable: $tool. Open a new terminal and retry." }
        Write-Host "OK installed $tool"
    } catch { Fail $_.Exception.Message }
}

try {
    $rules = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '.config/agents/AGENTS.md')).Replace("`r`n", "`n")
    # The shared source includes a Mac terminal section that must not reach Windows agents.
    $rules = [regex]::Replace($rules, '(?ms)^# Environment\n.*?(?=^# )', '')
    $rules = $rules.TrimEnd() + "`n`n" + [IO.File]::ReadAllText((Join-Path $setupDir 'windows-instructions.md')).Replace("`r`n", "`n")
    foreach ($target in @((Join-Path $codexDir 'AGENTS.md'), (Join-Path $claudeDir 'CLAUDE.md'))) {
        try { Sync-Content -Target $target -Text $rules }
        catch { Fail $_.Exception.Message }
    }
} catch { Fail $_.Exception.Message }

$cacheRoot = Join-Path $TargetHome '.local/share/dotfiles/sources'
$lastPin = ''
$sourceOK = $false
foreach ($line in Get-Content -LiteralPath (Join-Path $setupDir 'skills.tsv')) {
    if (-not $line -or $line.StartsWith('#')) { continue }
    $repository, $pin, $path, $name = $line.Split("`t")
    if ($pin -ne $lastPin) {
        $sourceOK = $false
        try { $sourceOK = Ensure-Source $repository $pin }
        catch { Fail $_.Exception.Message }
        $lastPin = $pin
    }
    if (-not $sourceOK) {
        continue
    }
    $source = Join-Path (Join-Path $cacheRoot $pin) $path
    if (-not (Test-Path -LiteralPath (Join-Path $source 'SKILL.md') -PathType Leaf)) {
        Fail "Missing skill entry point: $path"; continue
    }
    foreach ($target in @((Join-Path $TargetHome ".agents/skills/$name"), (Join-Path $claudeDir "skills/$name"))) {
        try { Sync-Content -Target $target -Source $source }
        catch { Fail $_.Exception.Message }
    }
}

if ($script:Failed) { exit 1 }
exit 0
