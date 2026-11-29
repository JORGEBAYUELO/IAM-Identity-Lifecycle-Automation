#Requires -Version 5.1
#Requires -Modules Microsoft.Graph.Authentication, Microsoft.Graph.Users, Microsoft.Graph.Groups

[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [string]$UserPrincipalName,

    [Parameter(Mandatory)]
    [guid]$ExpectedTenantId
)

$ErrorActionPreference = 'Stop'

$context = Get-MgContext
if (-not $context -or
    $context.TenantId -ne $ExpectedTenantId.ToString('D')) {
    throw 'Connect to the IAM lab tenant with Connect-MgGraph first.'
}

$user = Get-MgUser -UserId $UserPrincipalName -Property `
    Id,UserPrincipalName,AccountEnabled,Department,OnPremisesSyncEnabled

if (-not $user.AccountEnabled) {
    throw 'The user account is disabled.'
}
if (-not $user.OnPremisesSyncEnabled) {
    throw 'This script requires a user synchronized from on-premises AD.'
}

$groupMap = @{
    Finance = 'SG-Finance-Users'
    IT      = 'SG-IT-Users'
}

$groupName = $groupMap[$user.Department]
if (-not $groupName) {
    throw "Unsupported department: '$($user.Department)'."
}

$groups = @(Get-MgGroup -Filter "displayName eq '$groupName'" `
    -Property Id,DisplayName,SecurityEnabled,GroupTypes,
        OnPremisesSyncEnabled,IsAssignableToRole)

if ($groups.Count -ne 1) {
    throw "Expected exactly one group named '$groupName'."
}

$group = $groups[0]
if (-not $group.SecurityEnabled -or
    $group.OnPremisesSyncEnabled -or
    $group.IsAssignableToRole -or
    $group.GroupTypes -contains 'DynamicMembership') {
    throw 'The target must be a cloud-managed, assigned security group without role assignment.'
}

$members = Get-MgGroupMember -GroupId $group.Id -All
$result = 'AlreadyMember'

if ($user.Id -notin $members.Id) {
    $result = 'Preview'
    if ($PSCmdlet.ShouldProcess(
        "$($user.UserPrincipalName) -> $groupName",
        'Add group membership'
    )) {
        New-MgGroupMemberByRef -GroupId $group.Id `
            -OdataId "https://graph.microsoft.com/v1.0/directoryObjects/$($user.Id)"

        $result = 'Added'
    }
}

[pscustomobject]@{
    User       = $user.UserPrincipalName
    Department = $user.Department
    Group      = $groupName
    Result     = $result
}
