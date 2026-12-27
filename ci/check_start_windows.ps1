# Starts the exported launcher with its window and closes it again. Usage: check_start_windows.ps1 <launcher>
# The runner has no OpenGL 3.3, like some computers of players, so this also shows that the launcher
# can draw through Direct3D 11. A launcher that cannot start shows a message box and ends with 1 once
# that is closed.
param([Parameter(Mandatory)][string]$Launcher)
$ErrorActionPreference = 'Stop'
$exe = (Resolve-Path $Launcher).Path
$work = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid())
New-Item -ItemType Directory $work | Out-Null
$env:APPDATA = $work
$p = Start-Process $exe -WorkingDirectory $work -PassThru -RedirectStandardOutput "$work\out.txt" -RedirectStandardError "$work\err.txt"
$null = $p.Handle # Without this the exit code is lost.
$ended = $p.WaitForExit(20000)
if (-not $ended) {
    $p.Refresh()
    "Window: '$($p.MainWindowTitle)'"
    $null = $p.CloseMainWindow()
    $closed = $p.WaitForExit(20000)
    if (-not $closed) { $p.Kill(); $p.WaitForExit() }
}
Get-Content "$work\out.txt", "$work\err.txt" | Select-Object -Last 20
if ($ended) { throw "The launcher ended by itself with $($p.ExitCode)." }
if (-not $closed) { throw 'The launcher did not close within 20 seconds.' }
if ($p.ExitCode -ne 0) { throw "The launcher could not start and ended with $($p.ExitCode)." }
'The launcher started with its window and closed cleanly.'
