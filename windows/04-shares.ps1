# One share per department; only that department's group (and Domain Admins) gets access.
foreach ($dept in "IT","HR","Sales") {
    $path = "C:\Shares\$dept"
    New-Item -ItemType Directory -Path $path -Force | Out-Null
    icacls $path /inheritance:r /grant "CORP\GG-${dept}:(OI)(CI)M" "CORP\Domain Admins:(OI)(CI)F" "SYSTEM:(OI)(CI)F" | Out-Null
    New-SmbShare -Name $dept -Path $path `
        -FullAccess "CORP\GG-$dept","CORP\Domain Admins" `
        -FolderEnumerationMode AccessBased | Out-Null
}
Get-SmbShare | Where-Object Name -in "IT","HR","Sales"
