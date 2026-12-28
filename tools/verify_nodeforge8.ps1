[CmdletBinding()]
param(
    [string]$Godot = "${env:ProgramFiles(x86)}\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe"
)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $Godot -PathType Leaf)) {
    throw "Godot editor executable not found: $Godot"
}
$source = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$qaName = 'NodeForge8QA_' + [Guid]::NewGuid().ToString('N')
$sandbox = Join-Path ([IO.Path]::GetTempPath()) $qaName
$project = Join-Path $sandbox 'project'
$runtime = Join-Path $sandbox 'runtime'
$build = Join-Path $sandbox 'build'
$logs = Join-Path $sandbox 'logs'
foreach ($folder in @($project, $runtime, $build, $logs)) {
    [void][IO.Directory]::CreateDirectory($folder)
}
Write-Host "QA workspace: $sandbox"

function Invoke-QaProcess {
    param([string]$Name, [string]$Executable, [string[]]$Arguments, [string]$Expected = '', [int]$TimeoutSeconds = 120)
    $outPath = Join-Path $logs ($Name + '.out.log')
    $errPath = Join-Path $logs ($Name + '.err.log')
    # Windows PowerShell 5.1 uses a single command-line argument string.
    $quoted = @($Arguments | ForEach-Object { '"' + $_ + '"' })
    $start = New-Object System.Diagnostics.ProcessStartInfo
    $start.FileName = $Executable
    $start.Arguments = $quoted -join ' '
    $start.WorkingDirectory = $sandbox
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.StandardOutputEncoding = $utf8
    $start.StandardErrorEncoding = $utf8
    $process = [Diagnostics.Process]::Start($start)
    $readOut = $process.StandardOutput.ReadToEndAsync()
    $readErr = $process.StandardError.ReadToEndAsync()
    $finished = $process.WaitForExit($TimeoutSeconds * 1000)
    if (-not $finished) { $process.Kill() }
    $process.WaitForExit()
    [IO.File]::WriteAllText($outPath, $readOut.Result, $utf8)
    [IO.File]::WriteAllText($errPath, $readErr.Result, $utf8)
    if (-not $finished) { throw "$Name exceeded ${TimeoutSeconds}s. Logs: $logs" }
    $output = $readOut.Result + [Environment]::NewLine + $readErr.Result
    if ($process.ExitCode -ne 0) {
        throw "$Name failed with exit code $($process.ExitCode).`n$output"
    }
    $diagnostics = @($output -split '\r?\n' | Where-Object { $_ -match '^\s*(SCRIPT ERROR|ERROR):' })
    if ($Name -eq 'test_persistence8') {
        # The suite deliberately reloads a script extending a missing class to verify rollback.
        $diagnostics = @($diagnostics | Where-Object { $_ -notmatch 'Parse Error: Could not find base class "MissingNodeForgeRegressionTestClass"' })
    }
    if ($Name -in @('editor_attach', 'editor_cycles')) {
        $diagnostics += @($output -split '\r?\n' | Where-Object { $_ -match '^WARNING: .*CanvasItem.*leaked' })
    }
    if ($diagnostics.Count -gt 0) {
        throw "$Name produced engine diagnostics:`n$($diagnostics -join [Environment]::NewLine)`nLogs: $logs"
    }
    if ($Expected -and $output -notmatch $Expected) {
        throw "$Name did not produce '$Expected'. Logs: $logs"
    }
    Write-Host "PASS $Name"
    if ($Name -eq 'exported_game') {
        Write-Host (($output -split '\r?\n' | Where-Object { $_ -match '^EXPORTED_GAME_OK' }) -join '')
    }
}

# The suites write graphs, generated scripts, and negative-test fixtures. Keep them in the QA copy.
& robocopy.exe $source $project /E /XJ /XD .git .godot /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "Could not copy project (robocopy $LASTEXITCODE)" }
$utf8 = New-Object System.Text.UTF8Encoding($false)
$projectFile = Join-Path $project 'project.godot'
$config = [IO.File]::ReadAllText($projectFile)
if ($config -notmatch '(?m)^config/name=') { throw 'Missing application name in project.godot' }
$config = [regex]::Replace($config, '(?m)^config/name=[^\r\n]*', ('config/name="' + $qaName + '"'))
[IO.File]::WriteAllText($projectFile, $config, $utf8)
$common = @('--headless', '--audio-driver', 'Dummy', '--path', $project)
$testFolder = Join-Path $project 'tools'
$tests = @('test_templates8') + @(Get-ChildItem -LiteralPath $testFolder -Filter 'test_*8.gd' -File | Where-Object { $_.BaseName -ne 'test_templates8' } | Sort-Object Name | ForEach-Object { $_.BaseName })
foreach ($test in $tests) {
    Invoke-QaProcess $test $Godot ($common + @('--script', "res://tools/$test.gd"))
}
Invoke-QaProcess 'compile_all_graphs' $Godot ($common + @('--script', 'res://tools/compile_all_graphs.gd'))
if ((Get-Content -LiteralPath (Join-Path $project 'nodeforge_verify.log') -Tail 1) -cne 'ALL_OK=true') {
    throw "Regression suite failed. Logs: $logs"
}
Invoke-QaProcess 'generate' $Godot ($common + @('--quit-after', '2', '--script', 'res://tools/export8/generate.gd')) 'EXPORT_FIXTURE_READY'

# Non-tool scripts are placeholders in the editor. Test their actual inspector
# values across two compiles, attachment, persistence and scene instantiation.
$probeScene = @'
[gd_scene format=3]

[node name="World" type="Node3D"]

[node name="Hero" type="CharacterBody3D" parent="."]
'@
[IO.File]::WriteAllText((Join-Path $project 'nf_qa_scene.tscn'), $probeScene, $utf8)
$probeFile = Join-Path $project 'addons/nodeforge/plugin.gd'
$plugin = [IO.File]::ReadAllText($probeFile)
$trigger = 'add_debugger_plugin(_debugger_plugin)'
$probe = $plugin.Replace($trigger, $trigger + [char]10 + [char]9 + '_nf_qa_probe.call_deferred()')
$probe += [IO.File]::ReadAllText((Join-Path $testFolder 'export8/editor_probe.gd.in'))
[IO.File]::WriteAllText($probeFile, $probe, $utf8)
try {
    Invoke-QaProcess 'editor_attach' $Godot ($common + @('--editor')) 'EDITOR_ATTACH_OK' 60
} finally {
    [IO.File]::WriteAllText($probeFile, $plugin, $utf8)
}

# A companion plugin can disable and re-enable NodeForge without unloading itself.
$cycleFolder = Join-Path $project 'addons/nodeforge_qa_cycle'
[void][IO.Directory]::CreateDirectory($cycleFolder)
$cycleConfig = @'
[plugin]
name="NodeForgeQA"
description="Check NodeForge dock cleanup"
author="NodeForge"
version="1.0"
script="plugin.gd"
'@
[IO.File]::WriteAllText((Join-Path $cycleFolder 'plugin.cfg'), $cycleConfig, $utf8)
Copy-Item -LiteralPath (Join-Path $testFolder 'export8/cycle_probe.gd.in') -Destination (Join-Path $cycleFolder 'plugin.gd')
$cycleProject = $config.Replace('"res://addons/nodeforge/plugin.cfg"', '"res://addons/nodeforge/plugin.cfg","res://addons/nodeforge_qa_cycle/plugin.cfg"')
[IO.File]::WriteAllText($projectFile, $cycleProject, $utf8)
Invoke-QaProcess 'editor_cycles' $Godot ($common + @('--editor')) 'EDITOR_CYCLES_OK' 60

# Build a second minimal project. Only fixture scripts, scene, assets and input map ship.
$fixture = Join-Path $testFolder 'export8'
foreach ($actor in @('player', 'trap')) {
    Copy-Item -LiteralPath (Join-Path $project "qa_output/$actor.gd") -Destination $runtime
}
Copy-Item -LiteralPath (Join-Path $fixture 'fixture.tscn.in') -Destination (Join-Path $runtime 'main.tscn')
Copy-Item -LiteralPath (Join-Path $fixture 'release_probe.gd') -Destination $runtime
Copy-Item -LiteralPath (Join-Path $fixture 'export_presets.cfg.in') -Destination (Join-Path $runtime 'export_presets.cfg')
[void][IO.Directory]::CreateDirectory((Join-Path $runtime 'vfx'))
Copy-Item -LiteralPath (Join-Path $project 'vfx/hit_sparks_vfx.tscn') -Destination (Join-Path $runtime 'vfx')
$inputSection = [regex]::Match($config, '(?ms)^\[input\].*?(?=^\[|\z)')
if (-not $inputSection.Success) { throw 'Input map missing' }
$runtimeConfig = @"
config_version=5

[application]
config/name="${qaName}_Runtime"
run/main_scene="res://main.tscn"

[rendering]
renderer/rendering_method="gl_compatibility"

$($inputSection.Value)
"@
[IO.File]::WriteAllText((Join-Path $runtime 'project.godot'), $runtimeConfig, $utf8)
$runtimeArgs = @('--headless', '--audio-driver', 'Dummy', '--path', $runtime)
Invoke-QaProcess 'import_runtime' $Godot ($runtimeArgs + @('--editor', '--import'))
$game = Join-Path $build 'NodeForge8QA.exe'
Invoke-QaProcess 'export_windows' $Godot ($runtimeArgs + @('--export-release', 'Windows QA', $game))
if (-not (Test-Path -LiteralPath $game) -or -not (Test-Path -LiteralPath (Join-Path $build 'NodeForge8QA.pck'))) {
    throw "Missing Windows executable or resource pack in $build"
}
Invoke-QaProcess 'exported_game' $game @('--headless', '--audio-driver', 'Dummy', '--fixed-fps', '60') 'EXPORTED_GAME_OK hp=100->75 entered=1' 30
Write-Host "Release: $game"
Write-Host "Logs: $logs"
