Import-Module GroupPolicy

# GPO 1: block Control Panel for users in the Sales OU (user policy)
New-GPO -Name "Sales-Block-ControlPanel" | Out-Null
New-GPLink -Name "Sales-Block-ControlPanel" -Target "OU=Sales,OU=Corp,DC=corp,DC=lab" | Out-Null
Set-GPRegistryValue -Name "Sales-Block-ControlPanel" `
    -Key "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" `
    -ValueName NoControlPanel -Type DWord -Value 1 | Out-Null

# GPO 2: lock every domain computer after 10 minutes idle (computer policy, linked at domain root)
New-GPO -Name "All-Machine-Inactivity-Lock" | Out-Null
New-GPLink -Name "All-Machine-Inactivity-Lock" -Target "DC=corp,DC=lab" | Out-Null
Set-GPRegistryValue -Name "All-Machine-Inactivity-Lock" `
    -Key "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System" `
    -ValueName InactivityTimeoutSecs -Type DWord -Value 600 | Out-Null

Get-GPO -All | Select-Object DisplayName, GpoStatus
