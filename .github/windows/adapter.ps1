# Finds a network adapter of this machine that can be changed without losing the connection to GitHub.
# Docker's own adapter is the best one; it sometimes appears only a while after the start.
$adapter = $null; Start-Service docker -ErrorAction SilentlyContinue
foreach ($i in 1..45) {
    $adapter = Get-NetAdapter | Where-Object InterfaceAlias -like 'vEthernet*' | Select-Object -First 1
    if ($adapter) { break }; Start-Sleep 2
}
if (-not $adapter) { throw 'This machine has no spare network adapter.' }
$adapter
