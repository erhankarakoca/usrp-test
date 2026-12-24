# Checks RUN_USRP_TEST.bat on a real Windows, with a small program in place of matlab.exe
# that writes down how it was started. Needs Windows PowerShell 5 and a computer without MATLAB.
param([string]$Tool = (Resolve-Path "$PSScriptRoot\..\..").Path)
$ErrorActionPreference = 'Stop'
$work = 'C:\t'; $log = "$work\stub.txt"; $usual = "$env:ProgramW6432\MATLAB"; $script:bad = 0; $script:n = 0
if (Test-Path $usual) { throw "There is a MATLAB in $usual" }
New-Item -ItemType Directory -Force $work | Out-Null
Add-Type -OutputType ConsoleApplication -OutputAssembly "$work\stub.exe" -TypeDefinition @'
using System; using System.IO;
class Stub { static int Main(string[] a) {
  using (var w = new StreamWriter(Environment.GetEnvironmentVariable("STUB_LOG"), false, new System.Text.UTF8Encoding(false))) {
    w.WriteLine("exe=" + System.Reflection.Assembly.GetExecutingAssembly().Location);
    w.WriteLine("args=" + string.Join("|", a));
    foreach (var n in new[] {"USRP_MODE","USRP_PROGRAM","USRP_OTHER_MATLAB"}) w.WriteLine(n + "=" + Environment.GetEnvironmentVariable(n));
    w.WriteLine("script=" + File.Exists(Path.Combine(Environment.GetEnvironmentVariable("USRP_PROGRAM"), "run_usrp_test.m"))); }
  return int.Parse(Environment.GetEnvironmentVariable("STUB_EXIT") ?? "0"); } }
'@
function Install($folder) { New-Item -ItemType Directory -Force "$folder\bin" | Out-Null; Copy-Item -LiteralPath "$work\stub.exe" "$folder\bin\matlab.exe" }
function Register($number, $folder) { New-Item -Force "HKLM:\SOFTWARE\MathWorks\MATLAB\$number" | Out-Null; New-ItemProperty -Force "HKLM:\SOFTWARE\MathWorks\MATLAB\$number" -Name MATLABROOT -Value $folder | Out-Null }
function Clean { Remove-Item -Recurse -Force $usual, 'HKLM:\SOFTWARE\MathWorks' -ErrorAction SilentlyContinue; Remove-Item -Recurse -Force -LiteralPath "$work\elsewhere" -ErrorAction SilentlyContinue }
function Place($name) { $d = "$work\$name"; if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Force $d | Out-Null
    Get-ChildItem -LiteralPath $Tool -Force | Where-Object Name -notin '.git','.github','results' | ForEach-Object { Copy-Item -Recurse -LiteralPath $_.FullName -Destination ([WildcardPattern]::Escape($d)) } }; $d }
function Seen { $r = @{}; if (Test-Path $log) { foreach ($l in [IO.File]::ReadAllLines($log)) { $k, $v = $l -split '=', 2; $r[$k] = $v } }; $r }
function Launch($file, $keys = '', $code = 0, $cmd = "$env:SystemRoot\System32\cmd.exe", $path = $env:Path) {
    Remove-Item $log -ErrorAction SilentlyContinue
    $i = New-Object Diagnostics.ProcessStartInfo $cmd, "/d /c `"`"$file`"`""
    $i.UseShellExecute = $false; $i.RedirectStandardInput = $true; $i.RedirectStandardOutput = $true; $i.RedirectStandardError = $true; $i.WorkingDirectory = $env:SystemRoot
    $i.EnvironmentVariables['STUB_LOG'] = $log; $i.EnvironmentVariables['STUB_EXIT'] = "$code"; $i.EnvironmentVariables['Path'] = $path
    $p = [Diagnostics.Process]::Start($i); $p.StandardInput.Write($keys); $p.StandardInput.Close()
    $out = $p.StandardOutput.ReadToEndAsync(); $err = $p.StandardError.ReadToEndAsync()
    if (-not $p.WaitForExit(40000)) { $p.Kill(); $exit = 'did not end' } else { $exit = $p.ExitCode }
    $r = Seen; $r.exit = $exit; $r.text = $out.Result + $err.Result; $r
}
function Check($what, $ok, $r) { $script:n++; if ($ok) { "ok    $what" } else { $script:bad++; "FAIL  $what"; ($r | Out-String).Trim() -replace '(?m)^', '        ' } }

$t = Place 'USRP_Test'; $bat = "$t\RUN_USRP_TEST.bat"
Clean; $r = Launch $bat
Check 'no MATLAB: says so, code 3' ($r.exit -eq 3 -and $r.text -match 'Neither MATLAB R2026a nor R2026b' -and -not $r.exe) $r
foreach ($one in 'R2026a','R2026b') {
    Clean; Install "$usual\$one"; $r = Launch $bat
    Check "only $one`: used without a question" ($r.exe -eq "$usual\$one\bin\matlab.exe" -and $r.exit -eq 0 -and $r.text -notmatch 'press Y' -and $r.USRP_OTHER_MATLAB -eq '') $r
    Check "only $one`: mode, folder and command are right" ($r.USRP_MODE -eq 'real' -and $r.USRP_PROGRAM -eq "$t\program" -and $r.script -eq 'True' -and $r.args -eq "-batch|cd(getenv('USRP_PROGRAM')); exit(run_usrp_test(getenv('USRP_MODE')).exitCode)") $r
}
$r = Launch "$t\RUN_VIRTUAL_TEST.bat"; Check 'the simulated test starts in simulated mode' ($r.USRP_MODE -eq 'virtual' -and $r.exit -eq 0) $r
foreach ($code in 1,2) { $r = Launch $bat '' $code; Check "exit code $code comes through" ($r.exit -eq $code) $r }
Clean; Install "$usual\R2026a"; Install "$usual\R2026b"
$r = Launch $bat;        Check 'both, nobody answers: R2026a'  ($r.exe -like '*\R2026a\*' -and $r.USRP_OTHER_MATLAB -eq 'R2026b' -and $r.exit -eq 0) $r
$r = Launch $bat "Y`r`n"; Check 'both, Y pressed: R2026b'       ($r.exe -like '*\R2026b\*' -and $r.USRP_OTHER_MATLAB -eq 'R2026a' -and $r.exit -eq 0) $r
$r = Launch $bat "N`r`n"; Check 'both, N pressed: R2026a'       ($r.exe -like '*\R2026a\*' -and $r.USRP_OTHER_MATLAB -eq 'R2026b') $r
Clean; Install "$usual\R2026b"; $far = "$work\elsewhere\Math & Works (x86) 100%\R2026a"; Install $far; Register '26.1' $far
$r = Launch $bat; Check 'R2026a in an unusual folder still comes before R2026b' ($r.exe -eq "$far\bin\matlab.exe" -and $r.USRP_OTHER_MATLAB -eq 'R2026b') $r
$r = Launch $bat '' 0 "$env:SystemRoot\SysWOW64\cmd.exe"; Check 'started from a 32-bit program: the same' ($r.exe -eq "$far\bin\matlab.exe" -and $r.USRP_OTHER_MATLAB -eq 'R2026b') $r
Clean; Install "$usual\R2026b"; Register '26.1' 'C:\gone\R2026a'
$r = Launch $bat; Check 'a removed R2026a that is still registered is ignored' ($r.exe -like '*\R2026b\*' -and $r.USRP_OTHER_MATLAB -eq '') $r
Clean; Install "$work\elsewhere\bin only"
$r = Launch $bat '' 0 "$env:SystemRoot\System32\cmd.exe" "$env:Path;$work\elsewhere\bin only\bin"; Check 'MATLAB that is only on the PATH' ($r.exe -eq "$work\elsewhere\bin only\bin\matlab.exe") $r

Clean; Install "$usual\R2026a"
$names = 'USRP Test (1)', 'a & b', '100% sure %TEMP%', 'wow! it''s', ([char]0xD6 + "l$([char]0xE7)$([char]0xFC)m $([char]0x15E)ubat $([char]0x11F)$([char]0x131)$([char]0x130)"), 'a^b=c;d,e', '[x] $y'
foreach ($n in $names) { $d = Place $n; $r = Launch "$d\RUN_USRP_TEST.bat" '' 2
    Check "folder name: $n" ($r.USRP_PROGRAM -eq "$d\program" -and $r.script -eq 'True' -and $r.exit -eq 2) $r }
$before = (Get-PSDrive -PSProvider FileSystem).Count
$r = Launch "\\localhost\C$\t\USRP_Test\RUN_USRP_TEST.bat"; Check 'started from a network folder' ($r.script -eq 'True' -and $r.exit -eq 0) $r
Check 'and the drive letter for it is given back' ((& "$env:SystemRoot\System32\net.exe" use | Out-String) -notmatch 'localhost') @{ text = (& "$env:SystemRoot\System32\net.exe" use | Out-String) }
New-Item -ItemType Directory -Force "$work\alone" | Out-Null; Copy-Item $bat "$work\alone"
$r = Launch "$work\alone\RUN_USRP_TEST.bat"; Check 'only the start file, no program folder: says so, code 3' ($r.exit -eq 3 -and $r.text -match 'extract the ZIP first' -and -not $r.exe) $r

# a real double-click: Windows opens the file itself, with its own black window and no keys pressed
function DoubleClick($file, $seconds) {
    Remove-Item $log -ErrorAction SilentlyContinue; $env:STUB_LOG = $log; $env:STUB_EXIT = '0'
    $p = Start-Process -FilePath $file -PassThru; $clock = [Diagnostics.Stopwatch]::StartNew()
    while (-not (Test-Path $log) -and $clock.Elapsed.TotalSeconds -lt $seconds) { Start-Sleep -Milliseconds 200 }
    $took = $clock.Elapsed.TotalSeconds; Start-Sleep 3; $r = Seen; $r.stays = -not $p.HasExited; $r.took = $took
    if (-not $p.HasExited) { & "$env:SystemRoot\System32\taskkill.exe" /t /f /pid $p.Id | Out-Null }; $r
}
$r = DoubleClick $bat 20; Check 'double-click: starts, and the window stays open at the end' ($r.exe -like '*\R2026a\*' -and $r.stays) $r
foreach ($n in $names) { $r = DoubleClick "$work\$n\RUN_USRP_TEST.bat" 20; Check "double-click in folder: $n" ($r.USRP_PROGRAM -eq "$work\$n\program" -and $r.stays) $r }
Install "$usual\R2026b"
$r = DoubleClick $bat 30; Check 'double-click with both: takes R2026a by itself after 10 seconds' ($r.exe -like '*\R2026a\*' -and $r.took -gt 8 -and $r.took -lt 16) $r
Clean
"$script:n checks, $script:bad failed"; if ($script:bad) { exit 1 }
