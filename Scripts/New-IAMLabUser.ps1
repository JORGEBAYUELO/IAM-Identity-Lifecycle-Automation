#Requires -Version 5.1
#Requires -Modules ActiveDirectory

[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[a-z][a-z0-9.]{0,19}$')]
    [string]$SamAccountName,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$GivenName,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Surname,

    [Parameter(Mandatory)]
    [ValidateSet('Finance', 'IT')]
    [string]$Department,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Title,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$UpnSuffix
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

# Keep new identities within the existing sync scope.
$ou = 'OU=IAM-Pilot,OU=Finance,OU=User  Accounts,DC=cybersoc,DC=lab'
$upn = "$SamAccountName@UpnSuffix"
$name = "$GivenName $Surname"

# Verify the OU exists before attempting creation.
Get-ADOrganizationalUnit -Identity $ou | Out-Null

# Check both account identifiers across the domain.
$existing = Get-ADUser -Filter {
    SamAccountName -eq $SamAccountName -or UserPrincipalName -eq $upn
}

if ($existing) {
    throw "An account already uses SAM '$SamAccountName' or UPN '$upn'."
}

# Also prevent a duplicate object name within the target OU.
$nameMatch = Get-ADUser -SearchBase $ou -SearchScope OneLevel `
    -Filter { Name -eq $name }

if ($nameMatch) {
    throw "A user named '$name' already exists in the target OU."
}

if ($PSCmdlet.ShouldProcess("$upn in $ou", 'Create AD lab user')) {
    $password = Read-Host 'Enter the temporary password' -AsSecureString

    $parameters = @{
        Name                  = $name
        DisplayName           = $name
        GivenName             = $GivenName
        Surname               = $Surname
        SamAccountName        = $SamAccountName
        UserPrincipalName     = $upn
        Department            = $Department
        Title                 = $Title
        Path                  = $ou
        AccountPassword       = $password
        Enabled               = $true
        ChangePasswordAtLogon = $true
    }

    New-ADUser @parameters

    Get-ADUser -Identity $SamAccountName -Properties Department, Title |
        Select-Object SamAccountName, UserPrincipalName, Enabled,
            Department, Title, DistinguishedName
}
