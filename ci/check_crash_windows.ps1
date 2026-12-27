# Forces crashes in the exported launcher and counts crash files and crash windows. Only a yes may leave a
# file: none before an answer, after a no, or for a restricted account. Usage: check_crash_windows.ps1
# <launcher>. crash_reporter.exe must be beside it. Nobody presses Send, so no report is sent.
param([Parameter(Mandatory)][string]$Launcher)
$ErrorActionPreference = 'Stop'
$exe = (Resolve-Path $Launcher).Path
$env:APPDATA = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid())
New-Item -ItemType Directory $env:APPDATA | Out-Null
Add-Type -Namespace Win -Name Api -MemberDefinition @'
[DllImport("kernel32.dll", SetLastError = true)] public static extern IntPtr CreateRemoteThread(IntPtr process, IntPtr attributes, UIntPtr stack, IntPtr start, IntPtr parameter, uint flags, IntPtr id);
'@
function Start-Launcher { $p = Start-Process $exe -PassThru; $null = $p.Handle; Start-Sleep 15; if ($p.HasExited) { throw "the launcher ended with $($p.ExitCode)" }; $p }
function Close-Launcher($p) { $p.Refresh(); $null = $p.CloseMainWindow(); if (-not $p.WaitForExit(20000)) { $p.Kill() } }
# A thread that starts at an address without code crashes the launcher like a fault on a worker thread.
function Invoke-Crash { $p = Start-Launcher; if ([Win.Api]::CreateRemoteThread($p.Handle, 0, [UIntPtr]::Zero, [IntPtr]16, 0, 0, 0) -eq 0) { throw 'no crash forced' }; if (-not $p.WaitForExit(30000)) { $p.Kill(); throw 'the launcher survived' }; 'ended with 0x{0:X8}' -f $p.ExitCode }
function Get-Dumps { @(Get-ChildItem $env:APPDATA -Recurse -Filter *.dmp -ErrorAction Ignore) }
function Get-CrashWindow { @(Get-Process crash_reporter -ErrorAction Ignore) }
$script:bad = 0
function Assert-State($name, $dumps, $windows) {
    $d = (Get-Dumps).Count; $w = (Get-CrashWindow).Count; $ok = $d -eq $dumps -and $w -eq $windows
    if (-not $ok) { $script:bad++ }
    "$(if ($ok) { 'right' } else { 'WRONG' }): $name. Crash files $d (expected $dumps), crash windows $w (expected $windows)"
}
Invoke-Crash; Assert-State 'no answer, after the crash' 0 0
$p = Start-Launcher; Assert-State 'no answer, next start' 0 0; Close-Launcher $p
$data = (Get-ChildItem $env:APPDATA -Recurse -Directory -Filter BlaziumLauncher)[0].FullName
New-Item -ItemType Directory "$data\crash-reports" | Out-Null # The saved yes, see scripts/crash_choice.gd.
Invoke-Crash; Assert-State 'yes, after the crash' 1 0
$p = Start-Launcher; Assert-State 'yes, next start' 1 1; Close-Launcher $p
Get-CrashWindow | Stop-Process
New-Item -ItemType Directory "$data\crash-reports-restricted" | Out-Null # A student account without a confirmation of age.
$p = Start-Launcher; Assert-State 'yes, but restricted account, next start' 0 0; Close-Launcher $p
Invoke-Crash; Assert-State 'yes, but restricted account, after the crash' 0 0
Remove-Item "$data\crash-reports-restricted", "$data\crash-reports"
$p = Start-Launcher; Assert-State 'back to no, next start' 0 0; Close-Launcher $p
Invoke-Crash; Assert-State 'back to no, after the crash' 0 0
if ($script:bad) { throw "$script:bad states are wrong" }
