#Requires -Version 5.1
#Requires -Modules ActiveDirectory

[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$SamAccountName
)

$ErrorActionPreference = 'Stop'
$user = Get-ADUser -Identity $SamAccountName
$result = 'AlreadyDisabled'

if ($user.Enabled) {
    $result = 'Preview'

    if ($PSCmdlet.ShouldProcess(
        $user.SamAccountName,
        'Disable AD account'
    )) {
        Disable-ADAccount -Identity $user.DistinguishedName
        $result = 'Disabled'
    }
}

[pscustomobject]@{
    User   = $user.SamAccountName
    Result = $result
}
