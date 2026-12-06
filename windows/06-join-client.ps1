# Run in elevated PowerShell on the Windows client VM.
# The client gets its IP and DNS (DC first, then RHEL) from the RHEL DHCP server.
ipconfig /renew
nslookup corp.lab
Add-Computer -DomainName corp.lab -Credential (Get-Credential CORP\Administrator) -Restart
