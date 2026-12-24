# Makes this Windows look like a Turkish one: regional settings, a folder and a network adapter
# with Turkish letters. Then puts the tool into that folder.
$ErrorActionPreference = 'Stop'
Set-Culture tr-TR; Set-WinHomeLocation -GeoId 235
$word = "$([char]0xD6)l$([char]0xE7)$([char]0xFC)m $([char]0x15E)ubat"                             # Olcum Subat, with its real letters
$cable = "A$([char]0x11F) Ba$([char]0x11F)lant$([char]0x131)s$([char]0x131)"                        # Ag Baglantisi, with its real letters
Get-NetAdapter | Where-Object InterfaceAlias -like 'vEthernet*' | Select-Object -First 1 | Rename-NetAdapter -NewName $cable
$tool = "C:\t\$word (1)\USRP_Test"; New-Item -ItemType Directory -Force $tool | Out-Null
Get-ChildItem -Force | Where-Object Name -notin '.git', '.github', 'results' | Copy-Item -Recurse -Destination $tool
[IO.File]::AppendAllText($env:GITHUB_ENV, "USRP_PROGRAM=$tool\program`nUSRP_MODE=virtual`nUSRP_CABLE=$cable`n", (New-Object Text.UTF8Encoding $false))
"tool in $tool"; Get-NetAdapter | Format-Table InterfaceAlias, LinkSpeed
