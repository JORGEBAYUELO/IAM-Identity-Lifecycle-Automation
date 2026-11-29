#Requires -Version 5.1
#Requires -Modules Microsoft.Graph.Authentication, Microsoft.Graph.Users, Microsoft.Graph.Groups

[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$UserPrincipalName,

    [Parameter(Mandatory)]
    [ValidateSet('SG-Finance-Users', 'SG-IT-Users')]
    [string]$GroupName,

    [Parameter(Mandatory)]
    [guid]$ExpectedTenantId
)

$ErrorActionPreference = 'Stop'

# Require a connection to the IAM lab tenant.
$context = Get-MgContext

if (-not $context -or
    $context.TenantId -ne $ExpectedTenantId.ToString('D')) {
    throw 'Connect to the IAM lab tenant with Connect-MgGraph first.'
}

$user = Get-MgUser -UserId $UserPrincipalName -Property `
    Id,UserPrincipalName,OnPremisesSyncEnabled

if (-not $user.OnPremisesSyncEnabled) {
    throw 'This script requires a user synchronized from on-premises AD.'
}

# Resolve and validate the target group.
$groups = @(Get-MgGroup -Filter "displayName eq '$GroupName'" `
    -Property Id,DisplayName,SecurityEnabled,GroupTypes,
    OnPremisesSyncEnabled,IsAssignableToRole)

if ($groups.Count -ne 1) {
    throw "Expected exactly one group named '$GroupName'."
}

$group = $groups[0]

if (-not $group.SecurityEnabled -or
    $group.OnPremisesSyncEnabled -or
    $group.IsAssignableToRole -or
    $group.GroupTypes -contains 'DynamicMembership') {
    throw 'The target must be a cloud-managed, assigned security group without role assignment.'
}

# Check direct membership before attempting removal.
$members = @(Get-MgGroupMember -GroupId $group.Id -All)
$result = 'AlreadyNotMember'

if ($user.Id -in $members.Id) {
    $result = 'Preview'

    if ($PSCmdlet.ShouldProcess(
        "$($user.UserPrincipalName) -> $($group.DisplayName)",
        'Remove group membership'
    )) {
        Remove-MgGroupMemberByRef `
            -GroupId $group.Id `
            -DirectoryObjectId $user.Id

        $result = 'Removed'
    }
}

[pscustomobject]@{
    User   = $user.UserPrincipalName
    Group  = $group.DisplayName
    Result = $result
}
