# Run in elevated PowerShell on the Windows Server VM (DC01).
# Sets a static IP and the hostname, then restarts.
$nic = (Get-NetAdapter | Where-Object Status -eq 'Up' | Select-Object -First 1).Name
New-NetIPAddress -InterfaceAlias $nic -IPAddress 192.168.50.10 -PrefixLength 24
Set-DnsClientServerAddress -InterfaceAlias $nic -ServerAddresses 127.0.0.1
Rename-Computer -NewName DC01 -Force
Restart-Computer
