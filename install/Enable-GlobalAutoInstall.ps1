<#
.SYNOPSIS
    Sets up automatic NodeForge provisioning for ALL existing and future Godot 4 projects on Windows
    (supports both Steam self-contained Godot and standard %APPDATA%\Godot installs).
    Requires ZERO administrator privileges.
.EXAMPLE
    .\Enable-GlobalAutoInstall.ps1
    .\Enable-GlobalAutoInstall.ps1 -Uninstall
#>
param(
    [switch]$Uninstall
)

$ErrorActionPreference = 'Stop'
$godotAppData = Join-Path $env:APPDATA 'Godot'
$masterDir    = Join-Path $godotAppData 'nodeforge_master'
$watcherPs1   = Join-Path $godotAppData 'nodeforge_autolink.ps1'
$watcherVbs   = Join-Path $godotAppData 'nodeforge_autolink.vbs'
$taskName     = 'NodeForgeGodotAutoInstall'

if ($Uninstall) {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
    Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
        Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*nodeforge_autolink.ps1*' } |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Write-Host "[OK] Removed $taskName scheduled task and stopped watcher."
    exit 0
}

$repoRoot = Split-Path -Parent $PSScriptRoot
$srcAddon = Join-Path $repoRoot 'addons\nodeforge'
if (-not (Test-Path (Join-Path $srcAddon 'plugin.cfg'))) {
    throw "Cannot find addons\nodeforge\plugin.cfg next to this script."
}

if (-not (Test-Path $godotAppData)) {
    New-Item -ItemType Directory -Path $godotAppData -Force | Out-Null
}
if (-not (Test-Path -LiteralPath $masterDir)) {
    cmd.exe /c "mklink /J `"$masterDir`" `"$srcAddon`"" | Out-Null
}

$scriptBody = @'
param([switch]$Once)
$ErrorActionPreference = 'Continue'
$masterDir = Join-Path $env:APPDATA 'Godot\nodeforge_master'
$logFile   = Join-Path $env:APPDATA 'Godot\nodeforge_autolink.log'
$cfgPaths  = @(
    'C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\editor_data\projects.cfg',
    'D:\SteamLibrary\steamapps\common\Godot Engine\editor_data\projects.cfg',
    (Join-Path $env:APPDATA 'Godot\projects.cfg')
)

function Write-NFLog([string]$msg) {
    Add-Content -Path $logFile -Value "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $msg" -ErrorAction SilentlyContinue
}

function Ensure-NodeForgeInProject([string]$projDir) {
    if ([string]::IsNullOrWhiteSpace($projDir)) { return }
    $winDir = $projDir.Replace('/', '\').TrimEnd('\')
    if (-not (Test-Path -LiteralPath $winDir)) { return }
    if (Test-Path -LiteralPath (Join-Path $winDir '.nodeforge_ignore')) { return }
    $pgodot = Join-Path $winDir 'project.godot'
    if (-not (Test-Path -LiteralPath $pgodot)) { return }
    if (-not (Test-Path -LiteralPath $masterDir)) { return }

    $addonsDir = Join-Path $winDir 'addons'
    $dstDir    = Join-Path $addonsDir 'nodeforge'
    if (-not (Test-Path -LiteralPath $dstDir)) {
        if (-not (Test-Path -LiteralPath $addonsDir)) { New-Item -ItemType Directory -Path $addonsDir -Force | Out-Null }
        cmd.exe /c "mklink /J `"$dstDir`" `"$masterDir`"" 2>&1 | Out-Null
        if (Test-Path -LiteralPath $dstDir) { Write-NFLog "Linked: $dstDir" }
    }

    $pluginToken = '"res://addons/nodeforge/plugin.cfg"'
    $raw = Get-Content -LiteralPath $pgodot -Raw -ErrorAction SilentlyContinue
    if ($null -ne $raw -and $raw -notmatch 'res://addons/nodeforge/plugin\.cfg') {
        $bak = "$pgodot.bak_nodeforge"
        if (-not (Test-Path -LiteralPath $bak)) { Copy-Item -LiteralPath $pgodot -Destination $bak -Force }
        if ($raw -match '(?ms)(\[editor_plugins\]\s*[\r\n]+enabled=PackedStringArray\()([^\)]*)(\))') {
            $inside = $Matches[2].Trim()
            $newInside = if ([string]::IsNullOrEmpty($inside)) { $pluginToken } else { "$inside, $pluginToken" }
            $updated = [regex]::Replace($raw, '(?ms)(\[editor_plugins\]\s*[\r\n]+enabled=PackedStringArray\()([^\)]*)(\))', "`${1}$newInside`${3}", 1)
        } elseif ($raw -match '(?m)^\[editor_plugins\]') {
            $updated = [regex]::Replace($raw, '(?m)^\[editor_plugins\]\s*', "[editor_plugins]`r`n`r`nenabled=PackedStringArray($pluginToken)`r`n", 1)
        } else {
            $updated = $raw.TrimEnd() + "`r`n`r`n[editor_plugins]`r`n`r`nenabled=PackedStringArray($pluginToken)`r`n"
        }
        Set-Content -LiteralPath $pgodot -Value $updated -Encoding UTF8 -NoNewline
        Write-NFLog "Enabled plugin in: $pgodot"
    }

    # Only add .git/info/exclude when addons\nodeforge is a junction (never pollute the master repo!)
    $gitExclude = Join-Path $winDir '.git\info\exclude'
    $dstItem = Get-Item -LiteralPath $dstDir -Force -ErrorAction SilentlyContinue
    $isLink = ($null -ne $dstItem) -and (($dstItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0)
    if ($isLink -and (Test-Path -LiteralPath $gitExclude)) {
        $exRaw = Get-Content -LiteralPath $gitExclude -Raw -ErrorAction SilentlyContinue
        if ($null -ne $exRaw -and $exRaw -notmatch 'addons/nodeforge') {
            Add-Content -LiteralPath $gitExclude -Value "`naddons/nodeforge/`nproject.godot.bak_nodeforge"
        }
    }
}

function Sync-All {
    foreach ($cfg in $cfgPaths) {
        if (-not (Test-Path -LiteralPath $cfg)) { continue }
        foreach ($ln in (Get-Content -LiteralPath $cfg -ErrorAction SilentlyContinue)) {
            if ($ln -match '^\[(.+)\]$') { Ensure-NodeForgeInProject $Matches[1] }
        }
    }
}

Sync-All
if ($Once) { exit 0 }

$createdNew = $false
$mutex = New-Object System.Threading.Mutex($true, 'Global\NodeForgeGodotAutoInstallWatcher', [ref]$createdNew)
if (-not $createdNew) { exit 0 }

Write-NFLog "Watcher started (PID=$PID)"
$lastSig = @{}
foreach ($cfg in $cfgPaths) {
    if (Test-Path -LiteralPath $cfg) {
        $fi = Get-Item -LiteralPath $cfg -ErrorAction SilentlyContinue
        if ($fi) { $lastSig[$cfg] = "$($fi.LastWriteTimeUtc.Ticks):$($fi.Length)" }
    }
}
try {
    while ($true) {
        Start-Sleep -Milliseconds 350
        $changed = $false
        foreach ($cfg in $cfgPaths) {
            if (-not (Test-Path -LiteralPath $cfg)) { continue }
            $fi = Get-Item -LiteralPath $cfg -ErrorAction SilentlyContinue
            if ($null -eq $fi) { continue }
            $sig = "$($fi.LastWriteTimeUtc.Ticks):$($fi.Length)"
            if ($lastSig[$cfg] -ne $sig) { $lastSig[$cfg] = $sig; $changed = $true }
        }
        if ($changed) { Start-Sleep -Milliseconds 100; Sync-All }
    }
} finally {
    $mutex.ReleaseMutex() | Out-Null
    $mutex.Dispose()
}
'@

Set-Content -Path $watcherPs1 -Value $scriptBody -Encoding UTF8
Set-Content -Path $watcherVbs -Value 'Set objShell = CreateObject("WScript.Shell")' + "`r`n" +
    'strCmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & objShell.ExpandEnvironmentStrings("%APPDATA%") & "\Godot\nodeforge_autolink.ps1"""' + "`r`n" +
    'objShell.Run strCmd, 0, False' -Encoding ASCII

Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*nodeforge_autolink.ps1*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }

$action   = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument "//B `"$watcherVbs`""
$trigger  = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Seconds 0)
Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Settings $settings -Force | Out-Null
Start-ScheduledTask -TaskName $taskName
Write-Host "[OK] Global NodeForge auto-provisioning is active! Every Godot 4 project you create or open will automatically get NodeForge."
