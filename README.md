# IAM-Identity-Lifecycle-Automation

A hybrid identity lab demonstrating joiner, mover, and leaver workflows across Active Directory Domain Services and Microsoft Entra ID. The project combines a manual application access demonstration with five PowerShell scripts for repeatable identity administration.

**Verified outcomes:** users were provisioned and synchronized, department changes reached Entra ID, group access was granted and removed, disabled accounts were blocked from cloud sign-in, and repeated script runs returned explicit no-change results.

Built on [IAM Lab Foundation](https://github.com/JORGEBAYUELO/IAM-Lab-Foundation).

## Scope and architecture

| Component | Purpose |
| --- | --- |
| CYBER-DC01 | AD DS for `cybersoc.lab`; user creation, attributes, and account status |
| IAM-SYNC01 | Microsoft Entra Connect Sync with Password Hash Synchronization |
| IAM-CLIENT02 | Domain and hybrid joined Windows client; Microsoft Graph administration |
| Microsoft Entra ID | Synchronized identities, cloud security groups, and sign-in logs |
| IAM Finance Portal | Enterprise application using the external Azure AD SAML Toolkit |

New identities remain in the existing synchronization scope:

```text
OU=IAM-Pilot,OU=Finance,OU=User  Accounts,DC=cybersoc,DC=lab
```

There are **two spaces** in `User  Accounts`. Users stay in this OU during department changes and offboarding so their objects remain in scope. The OU's Finance parent does not determine application access.

| Department attribute | Cloud security group |
| --- | --- |
| Finance | `SG-Finance-Users` |
| IT | `SG-IT-Users` |

Both groups use assigned membership. The add script reads the synchronized department and selects the corresponding group. It does not remove previous memberships. The removal script takes an explicit group name.

`SG-Finance-Users` is assigned to the IAM Finance Portal. No IT application assignment was established in this project.

## Repository contents

- `Scripts/`: the five PowerShell scripts used in the lab.
- `Images/`: numbered screenshots documenting the manual workflow and script validation.
- `README.md`: setup, execution examples, results, and limitations.

## Prerequisites

The scripts were exercised with Windows PowerShell 5.1. Microsoft Graph modules used in the lab were version 2.41.2.

| Execution location | Requirements |
| --- | --- |
| CYBER-DC01 or an authorized AD management host | ActiveDirectory module and permissions to create, update, and disable the target AD users |
| IAM-CLIENT02 | Microsoft.Graph.Authentication, Microsoft.Graph.Users, and Microsoft.Graph.Groups modules |
| IAM-SYNC01 | ADSync module for manually starting a synchronization cycle |

Graph operations use a delegated connection with `User.Read.All` and `GroupMember.ReadWrite.All`, with consent and an appropriate administrator role. The scripts do not establish the Graph connection themselves.

```powershell
Connect-MgGraph `
    -TenantId '<TENANT_ID>' `
    -Scopes 'User.Read.All','GroupMember.ReadWrite.All' `
    -ContextScope Process `
    -LoginHint '<ADMIN_UPN>'
```

The examples below assume the scripts are copied to `C:\IAM-Lab\Scripts` on the appropriate host. They describe the recorded lab run; the named test accounts already exist, so creation examples are not intended to be rerun unchanged.

## Script reference

| Script | Behavior | Results |
| --- | --- | --- |
| [New-IAMLabUser.ps1](Scripts/New-IAMLabUser.ps1) | Creates an enabled AD user in IAM-Pilot with department, title, and cloud UPN; prompts for a secure temporary password and requires a password change at next logon | Created user properties; creation preview with `-WhatIf`; duplicate identifiers raise an error |
| [Set-IAMLabDepartment.ps1](Scripts/Set-IAMLabDepartment.ps1) | Updates department and title for an enabled AD user without moving the object | `Preview`, `Updated`, `AlreadyConfigured` |
| [Disable-IAMLabUser.ps1](Scripts/Disable-IAMLabUser.ps1) | Disables an AD account | `Preview`, `Disabled`, `AlreadyDisabled` |
| [Add-IAMLabGroupMember.ps1](Scripts/Add-IAMLabGroupMember.ps1) | Adds an enabled, synchronized user to the group mapped from department | `Preview`, `Added`, `AlreadyMember` |
| [Remove-IAMLabGroupMember.ps1](Scripts/Remove-IAMLabGroupMember.ps1) | Removes a synchronized user's direct membership from either supported lab group; accepts disabled users | `Preview`, `Removed`, `AlreadyNotMember` |

All five scripts support `-WhatIf` through `SupportsShouldProcess` and stop on errors. The Graph scripts check the tenant and validate that the target is a cloud-managed, assigned security group without role assignment. The create script checks for an existing SAM account name, UPN, and user object name before creating an account.

## 1. Joiner: provision identity and grant access

### Manual baseline: Sofia

Sofia was created in AD with Finance attributes, synchronized to Entra ID, and added to the Finance group. The group was assigned to the Finance Portal, and SAML sign-in and MFA success were recorded.

![Sofia AD onboarding attributes](Images/01-Sofia-AD-Onboarding-Attributes.png)

![Finance Portal group assignment](Images/04-Finance-Portal-Group-Assignment.png)

![Sofia Finance Portal SSO success](Images/06-Sofia-Finance-Portal-SSO-Success.png)

Additional evidence: [synchronized identity](Images/02-Sofia-Entra-Synchronization.png), [group membership](Images/03-Sofia-Finance-Group-Membership.png), [SAML configuration](Images/05-Finance-Portal-SAML-Configuration.png), [successful sign-in](Images/07-Sofia-Finance-Portal-Signin-Log-Success.png), and [MFA result](Images/08-Sofia-Finance-Portal-MFA-Success.png).

### Scripted provisioning: Daniel

On the AD management host, preview creation first:

```powershell
C:\IAM-Lab\Scripts\New-IAMLabUser.ps1 `
    -SamAccountName 'daniel.reyes' `
    -GivenName 'Daniel' `
    -Surname 'Reyes' `
    -Department 'Finance' `
    -Title 'Finance Analyst' `
    -UpnSuffix '<your-tenant>.onmicrosoft.com' `
    -WhatIf
```

Run the same command without `-WhatIf` to create the user. The temporary password is entered through `Read-Host -AsSecureString`; it is not stored in the script.

![Daniel creation preview](Images/21-Daniel-AD-Onboarding-WhatIf.png)

![Daniel created in AD](Images/22-Daniel-AD-Onboarding-Created.png)

On **IAM-SYNC01**, start a delta cycle when an immediate synchronization is needed:

```powershell
Import-Module ADSync
Start-ADSyncSyncCycle -PolicyType Delta
```

A successful start does not establish that the cycle has finished. Verify the cloud properties after synchronization, from the connected Graph session:

```powershell
Get-MgUser `
    -UserId 'daniel.reyes@jorge3designgmail.onmicrosoft.com' `
    -Property DisplayName,Department,JobTitle,AccountEnabled,OnPremisesSyncEnabled |
    Select-Object DisplayName,Department,JobTitle,AccountEnabled,OnPremisesSyncEnabled
```

Then preview and apply membership using `Add-IAMLabGroupMember.ps1`:

```powershell
C:\IAM-Lab\Scripts\Add-IAMLabGroupMember.ps1 `
    -UserPrincipalName 'daniel.reyes@jorge3designgmail.onmicrosoft.com' `
    -ExpectedTenantId '<TENANT_ID>' `
    -WhatIf
```

Omit `-WhatIf` to apply the addition. Subsequent runs return `AlreadyMember` when the membership already exists.

Evidence: [Daniel synchronization](Images/23-Daniel-Entra-Synchronization.png) and [Graph Finance membership validation](Images/24-Daniel-Finance-Group-Graph-Assignment.png).

Daniel successfully signed in to Microsoft services. His Finance Portal launch reached an external Azure page stating **“Error 403 - This web app is stopped.”** End-to-end SAML success for Daniel was therefore not established. Sofia's earlier SAML success is the application authentication evidence for this lab.

## 2. Mover: update attributes and replace access

The mover workflow changes AD attributes, waits for synchronization, adds the destination group, and explicitly removes the previous group. Attribute changes alone do not remove assigned memberships.

Emma was used to validate the department script independently:

```powershell
C:\IAM-Lab\Scripts\Set-IAMLabDepartment.ps1 `
    -SamAccountName 'emma.collins' `
    -Department 'IT' `
    -Title 'IT Support Analyst' `
    -WhatIf
```

The preview left her Finance attributes unchanged. Running without `-WhatIf` returned `Updated`, and an independent query confirmed the IT values:

```powershell
Get-ADUser emma.collins -Properties Department,Title |
    Select-Object SamAccountName,Department,Title
```

Repeating the update returned `AlreadyConfigured`.

![Emma department update and verification](Images/28-Emma-AD-Department-Update.png)

For a synchronized, enabled user transferring to IT, run the add script after the cloud department reflects IT, then preview removal from Finance:

```powershell
C:\IAM-Lab\Scripts\Remove-IAMLabGroupMember.ps1 `
    -UserPrincipalName 'daniel.reyes@jorge3designgmail.onmicrosoft.com' `
    -GroupName 'SG-Finance-Users' `
    -ExpectedTenantId '<TENANT_ID>' `
    -WhatIf
```

Omit `-WhatIf` to apply removal. Daniel's earlier Finance removal was performed with inline Graph commands; the reusable removal script was subsequently validated with Emma.

The manual Sofia baseline demonstrated loss of Finance Portal access after Finance membership removal, including sign-in error **50105**.

![Sofia Finance access denied in sign-in logs](Images/14-Sofia-Finance-Portal-Signin-Denied.png)

Additional mover evidence: [AD department transfer](Images/09-Sofia-AD-Department-Transfer.png), [Entra department transfer](Images/10-Sofia-Entra-Department-Transfer.png), [Finance membership before removal](Images/11-Sofia-Finance-Membership-Before-Removal.png), [Finance group after removal](Images/12-Finance-Group-After-Sofia-Removal.png), [application denial](Images/13-Sofia-Finance-Portal-Access-Denied.png), and [IT membership](Images/15-Sofia-IT-Group-Membership.png).

## 3. Leaver: disable identity and remove access

Preview the AD disable operation:

```powershell
C:\IAM-Lab\Scripts\Disable-IAMLabUser.ps1 `
    -SamAccountName 'emma.collins' `
    -WhatIf
```

Run without `-WhatIf`, then verify:

```powershell
Get-ADUser emma.collins |
    Select-Object SamAccountName,Enabled
```

The actual run returned `Disabled`, the query returned `Enabled: False`, and a repeated run returned `AlreadyDisabled`.

![Emma disabled account and repeated execution](Images/29-Emma-AD-Disable-And-Repeat-Check.png)

After a synchronization cycle, verify the cloud status:

```powershell
Get-MgUser `
    -UserId 'emma.collins@jorge3designgmail.onmicrosoft.com' `
    -Property DisplayName,AccountEnabled,OnPremisesSyncEnabled |
    Select-Object DisplayName,AccountEnabled,OnPremisesSyncEnabled
```

![Emma disabled status synchronized to Entra](Images/30-Emma-Entra-Disabled-Sync.png)

Remove remaining lab group memberships explicitly. The removal script accepts disabled users so access cleanup can follow account disablement.

```powershell
C:\IAM-Lab\Scripts\Remove-IAMLabGroupMember.ps1 `
    -UserPrincipalName 'emma.collins@jorge3designgmail.onmicrosoft.com' `
    -GroupName 'SG-IT-Users' `
    -ExpectedTenantId '<TENANT_ID>' `
    -WhatIf
```

For the removal test, disabled Emma was temporarily placed in the IT lab group. Preview returned `Preview`; actual execution returned `Removed`; a repeated execution returned `AlreadyNotMember`. An independent membership query returned `False`. Her account remained disabled.

![Emma membership removal and independent verification](Images/31-Emma-Group-Removal-And-Repeat-Check.png)

Session revocation was performed manually in the Entra portal for Daniel. It is not implemented by these five scripts. His subsequent My Apps sign-in failed with **50057**, with the explicit failure reason **“The user account is disabled.”** The generic browser message about a locked account was resolved by checking the sign-in log.

![Daniel disabled account sign-in failure](Images/25-Daniel-Disabled-Account-Signin-Log.png)

Manual Sofia leaver evidence: [AD disabled](Images/16-Sofia-AD-Account-Disabled.png), [Entra disabled](Images/17-Sofia-Entra-Account-Disabled.png), [IT membership removed](Images/18-Sofia-IT-Membership-Removed.png), [browser sign-in blocked](Images/19-Sofia-Microsoft-Signin-Blocked.png), and [disabled account sign-in log](Images/20-Sofia-Disabled-Account-Signin-Log.png).

## Validation summary

| Check | Observed result |
| --- | --- |
| New user creation preview and actual creation | Daniel previewed, created in AD, and synchronized |
| Group addition and repeat run | Department-based group addition and `AlreadyMember` observed |
| Department preview | Emma remained Finance after `-WhatIf` |
| Department update and repeat run | IT attributes verified; `AlreadyConfigured` observed |
| Disable preview | Emma remained enabled after `-WhatIf` |
| Disable and repeat run | `Enabled: False` and `AlreadyDisabled` observed |
| Disabled status synchronization | Emma: `AccountEnabled: False`, `OnPremisesSyncEnabled: True` |
| Disabled account guard for addition | Daniel rejected by the add script |
| Disabled account guard for department update | Daniel rejected by the department script |
| Removal preview, actual removal, and repeat run | Emma: `Preview`, `Removed`, and `AlreadyNotMember` |
| Independent membership verification | Emma absent from IT group |
| Cloud sign-in after disablement | Daniel failure 50057: user account disabled |
| Application access removal | Sofia failure 50105 after Finance membership removal |

Guard evidence: [disabled user group addition blocked](Images/26-Daniel-Disabled-Account-Group-Guard.png) and [disabled user department change blocked](Images/27-Daniel-Disabled-Account-Department-Guard.png).

## Skills demonstrated

Hybrid identity administration, AD user provisioning, attribute synchronization, department-based access assignment, explicit access removal, account disablement, Microsoft Graph delegated administration, PowerShell preview support, repeatable operations, and sign-in log investigation.
