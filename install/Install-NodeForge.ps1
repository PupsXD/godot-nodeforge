<#
.SYNOPSIS
    Installs (or symlinks via Junction) NodeForge into any Godot 4 project and enables it in project.godot.
.EXAMPLE
    .\Install-NodeForge.ps1 -ProjectPath "C:\Games\MyGodotGame"
    .\Install-NodeForge.ps1 -ProjectPath "C:\Games\MyGodotGame" -Copy
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$ProjectPath,

    [switch]$Copy
)

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$srcAddon = Join-Path $repoRoot 'addons\nodeforge'
if (-not (Test-Path (Join-Path $srcAddon 'plugin.cfg'))) {
    throw "Cannot find addons\nodeforge\plugin.cfg next to this script."
}

$winDir = $ProjectPath.Replace('/', '\').TrimEnd('\')
$pgodot = Join-Path $winDir 'project.godot'
if (-not (Test-Path -LiteralPath $pgodot)) {
    throw "No project.godot found in: $winDir"
}

$addonsDir = Join-Path $winDir 'addons'
$dstDir    = Join-Path $addonsDir 'nodeforge'
if (-not (Test-Path -LiteralPath $addonsDir)) {
    New-Item -ItemType Directory -Path $addonsDir -Force | Out-Null
}

if (-not (Test-Path -LiteralPath $dstDir)) {
    if ($Copy) {
        Copy-Item -LiteralPath $srcAddon -Destination $dstDir -Recurse -Force
        Write-Host "[OK] Copied addons\nodeforge into $winDir"
    } else {
        cmd.exe /c "mklink /J `"$dstDir`" `"$srcAddon`"" | Out-Null
        if (-not (Test-Path -LiteralPath $dstDir)) {
            Copy-Item -LiteralPath $srcAddon -Destination $dstDir -Recurse -Force
        }
        Write-Host "[OK] Linked addons\nodeforge -> $srcAddon"
    }
} else {
    Write-Host "[INFO] addons\nodeforge already exists in $winDir"
}

# Backup & enable res://addons/nodeforge/plugin.cfg in project.godot
$pluginToken = '"res://addons/nodeforge/plugin.cfg"'
$raw = Get-Content -LiteralPath $pgodot -Raw
if ($raw -notmatch 'res://addons/nodeforge/plugin\.cfg') {
    $bak = "$pgodot.bak_nodeforge"
    if (-not (Test-Path -LiteralPath $bak)) {
        Copy-Item -LiteralPath $pgodot -Destination $bak -Force
    }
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
    Write-Host "[OK] Enabled NodeForge in project.godot"
} else {
    Write-Host "[INFO] NodeForge is already enabled in project.godot"
}

# Keep target Git status clean if installing via junction (never touch master repo!)
$gitExclude = Join-Path $winDir '.git\info\exclude'
$dstItem = Get-Item -LiteralPath $dstDir -Force -ErrorAction SilentlyContinue
$isLink = ($null -ne $dstItem) -and (($dstItem.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0)
if ((-not $Copy) -and $isLink -and (Test-Path -LiteralPath $gitExclude)) {
    $ex = Get-Content -LiteralPath $gitExclude -Raw
    if ($ex -notmatch 'addons/nodeforge') {
        Add-Content -LiteralPath $gitExclude -Value "`naddons/nodeforge/`nproject.godot.bak_nodeforge"
        Write-Host "[OK] Added addons/nodeforge/ to .git/info/exclude"
    }
}

Write-Host "`nDone! Open $winDir in Godot 4 and click the 'NodeForge' tab at the top."
