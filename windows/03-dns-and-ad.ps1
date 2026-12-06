# Run after the DC has restarted (log in as CORP\Administrator).
Import-Module ActiveDirectory

# Send linux.lab queries to the RHEL BIND server
Add-DnsServerConditionalForwarderZone -Name "linux.lab" -MasterServers 192.168.50.20

# OU structure: Corp > IT / HR / Sales
$base = "DC=corp,DC=lab"
New-ADOrganizationalUnit -Name "Corp" -Path $base
foreach ($dept in "IT","HR","Sales") {
    New-ADOrganizationalUnit -Name $dept -Path "OU=Corp,$base"
    New-ADGroup -Name "GG-$dept" -GroupScope Global -Path "OU=$dept,OU=Corp,$base"
}

# One test user per department, added to the department group
$pw = Read-Host "Password for lab users (needs upper, lower, number, symbol; 10+ chars)" -AsSecureString
foreach ($dept in "IT","HR","Sales") {
    $sam = "$($dept.ToLower()).user1"
    New-ADUser -Name $sam -SamAccountName $sam -UserPrincipalName "$sam@corp.lab" `
        -Path "OU=$dept,OU=Corp,$base" -AccountPassword $pw -Enabled $true
    Add-ADGroupMember -Identity "GG-$dept" -Members $sam
}

# Domain password and lockout policy
Set-ADDefaultDomainPasswordPolicy -Identity corp.lab `
    -MinPasswordLength 10 -ComplexityEnabled $true `
    -LockoutThreshold 5 -LockoutDuration 00:15:00 -LockoutObservationWindow 00:15:00
