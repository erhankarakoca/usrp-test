# Opens the pages of the last run in Edge, without a window: saves pictures and checks the text.
$ErrorActionPreference = 'Stop'
$results = Join-Path (Split-Path $env:USRP_PROGRAM) 'results'; $out = 'C:\t\seen'; New-Item -ItemType Directory -Force $out | Out-Null
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"; $bad = 0
"browser processes started by the test: " + @(Get-Process msedge, chrome, firefox -ErrorAction SilentlyContinue).Count
Get-ChildItem -Recurse $results | Select-Object -ExpandProperty FullName
$report = (Get-ChildItem "$results\*USRP_report_*.html" | Sort-Object LastWriteTime | Select-Object -Last 1).FullName
$pages = @{ live = "$results\live\USRP_test.html"; report = $report }
$want = @{ live = 'SIM30AD2D5', 'SIM31AB0C7', 'SIM31AB0D2', '192.168.10.2', 'Open the report'; report = 'SIM30AD2D5', 'SIM31AB0C7', 'FPGA image 39.2', 'VIRTUAL' }
foreach ($page in 'live', 'report') {
    $address = ([Uri]$pages[$page]).AbsoluteUri; $common = '--headless=new', '--disable-gpu', '--no-first-run', "--user-data-dir=C:\t\edge-$page", '--allow-file-access-from-files', '--window-size=1000,1500', '--virtual-time-budget=4000'
    $text = "$out\$page.txt"
    Start-Process $edge ($common + '--dump-dom', "`"$address`"") -Wait -NoNewWindow -RedirectStandardOutput $text
    Start-Process $edge ($common + "--screenshot=$out\$page.png", "`"$address`"") -Wait -NoNewWindow
    $seen = [IO.File]::ReadAllText($text)
    foreach ($w in $want[$page]) { if ($seen.Contains($w)) { "ok    $page page shows: $w" } else { "FAIL  $page page does not show: $w"; $bad++ } }
}
Copy-Item -Recurse $results $out; if ($bad) { exit 1 }
