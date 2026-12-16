# Run from any directory with PowerShell 7. Godot should be the console version.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $Godot,
    [string] $Pack,
    [ValidateSet('All','Campaign','Smoke','Modes')][string] $Suite='All'
)
$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$godotPath = (Resolve-Path -LiteralPath $Godot).Path
$usePack = if ($Pack) { (Resolve-Path -LiteralPath $Pack).Path }
$label = if ($Pack) { 'export' } else { 'project' }
$logs = Join-Path $project ".godot/verification-$label"
New-Item -ItemType Directory -Path $logs -Force | Out-Null
$checks = [Collections.Generic.List[string]]::new()
if ($Suite -ne 'Modes') {
    foreach ($test in 'resources','layouts','navigation','world_tour','pink_step_run','campaign_profile','mechanics','interface') {
        $checks.Add($test)
    }
}
if ($Suite -eq 'Smoke') {
    $checks.Add('route 1')
}
if ($Suite -in 'Campaign','All') {
    $checks.Add('route')
    $checks.Add('route pills')
    $checks.Add('route flush')
    foreach ($n in 1..6) {
        $checks.Add("route $n")
    }
}
if ($Suite -in 'All','Modes') {
    foreach ($mix in 1..3) {
        $checks.Add("route mix=$mix")
    }
}
$failed = @()
foreach ($check in $checks) {
    $parts = $check.Split(' ')
    $scriptPath = Join-Path $project "tests/$($parts[0]).gd"
    $log = Join-Path $logs ($check.Replace(' ','-') + '.log')
    $options = @('--headless','--path',$project,'--fixed-fps','60','--quit-after','76000','--log-file',$log)
    if ($usePack) { $options += @('--main-pack',$usePack) }
    $options += @('--script',$scriptPath)
    if ($parts.Length -gt 1) { $options += @('--') + $parts[1..($parts.Length-1)] }
    $output = & $godotPath @options 2>&1
    $code = $LASTEXITCODE
    $result = ($output | ForEach-Object { "$_" }) -join "`n"
    $ok = $result -cmatch '(?m)^PASS '
    $diagnostic = $result -cmatch '(?m)^(?:FAIL\b|SCRIPT ERROR:|ERROR:|WARNING:)'
    if ($code -ne 0 -or -not $ok -or $diagnostic) {
        $failed += $check
        Write-Output "FAIL $check (code $code) $log"
        $output | Select-Object -Last 9 | ForEach-Object { Write-Output "$_" }
    } else {
        Write-Output "PASS $check"
    }
}
Write-Output "$label $(($checks.Count - $failed.Count))/$($checks.Count) passed"
if ($failed.Count) { throw "Failed checks: $($failed -join ', ')" }
