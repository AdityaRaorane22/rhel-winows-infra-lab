# Run after 01-network.ps1 and the restart.
# Installs AD DS + DNS and creates the corp.lab forest. The server restarts automatically.
Install-WindowsFeature AD-Domain-Services, DNS -IncludeManagementTools
$dsrm = Read-Host "Directory Services Restore Mode password" -AsSecureString
Install-ADDSForest `
    -DomainName "corp.lab" `
    -DomainNetbiosName "CORP" `
    -InstallDns `
    -SafeModeAdministratorPassword $dsrm `
    -Force
