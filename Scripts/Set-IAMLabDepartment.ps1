#Requires -Version 5.1
#Requires -Modules ActiveDirectory

[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [string]$SamAccountName,

    [Parameter(Mandatory)]
    [ValidateSet('Finance', 'IT')]
    [string]$Department,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$Title
)

$ErrorActionPreference = 'Stop'

$user = Get-ADUser -Identity $SamAccountName `
    -Properties Department,Title

if (-not $user.Enabled) {
    throw 'The user account is disabled.'
}

$result = 'AlreadyConfigured'

if ($user.Department -ne $Department -or $user.Title -ne $Title) {
    $result = 'Preview'

    if ($PSCmdlet.ShouldProcess(
        $user.SamAccountName,
        "Set department to '$Department' and title to '$Title'"
    )) {
        Set-ADUser -Identity $user.DistinguishedName `
            -Department $Department -Title $Title

        $result = 'Updated'
    }
}

[pscustomobject]@{
    User       = $user.SamAccountName
    Department = $Department
    Title      = $Title
    Result     = $result
}
