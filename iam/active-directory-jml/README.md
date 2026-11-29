# Active Directory Joiner, Mover, Leaver Lab

I built a two-VM Windows lab to test how an employee's access changes when they join a team, move to another team, and leave. I used a synthetic employee, Alex, and two department file shares. I checked the result from the employee workstation and compared it with the administrative activity in the domain controller's Security log.

**Result:** The screenshots show Alex reading the IT Support test file before the move, reading the Finance test file and being denied the old IT Support file after the move, and being blocked from signing in after the account was disabled. The screenshots do not show a Finance denial before the move.

## Lab design

| Component | Role |
| --- | --- |
| VMware Workstation | Hosts DC01 and CL01 on the private lab network |
| DC01 | Windows Server domain controller for `corp.example.test`, hosting Active Directory, DNS, and the lab SMB shares |
| CL01 | Domain-joined Windows 11 workstation used to test access |
| `CORP\alex` | Synthetic employee account in the `IAM-Lab` organizational unit |
| `GG-IT-Support` and `GG-Finance` | Global security groups used to grant department-specific access |

I used separate SMB shares for IT Support and Finance and left their parent folder unshared. The intended rule was that each department group could read its own files. I used group membership to manage access rather than granting permissions directly to Alex. Both the SMB share permissions and the NTFS permissions on the backing folder and file must allow a network read.

The audit configuration uses a separate GPO linked to the **Domain Controllers** OU with Success auditing for **Security Group Management** and **User Account Management**. The audit events show that administrative actions were logged; the workstation screenshots show what Alex could actually do.

## Test results

| Stage | Check | Observed result |
| --- | --- | --- |
| Joiner | Read the IT Support test file | Allowed |
| Joiner | Read the Finance test file before the move | Not evidenced in the screenshots |
| Mover | Read the Finance test file after the move | Allowed |
| Mover | Open the old IT Support test file after the move | Denied |
| Leaver | Start a new Windows sign-in after disabling Alex | Blocked: Windows reported that the account had been disabled |

### 1. Joiner: provision IT Support access

Alex started in IT Support. The [initial group token](Screenshots/AlexITSupportWhoami.png) shows `CORP\GG-IT-Support`, and [the IT Support test file opened in Notepad](Screenshots/AlexITSupportNotepad.png).

The [initial 4728 event](Screenshots/AlexAccountCreation.png) shows that `CORP\Administrator` added `CORP\alex` to a global security group. The target group is below the visible crop, so I use the group token and file read as separate evidence of IT Support access. Event 4728 records a group addition, not account creation, despite the screenshot filename.

### 2. Mover: revoke the old role and grant Finance access

I removed Alex from IT Support and added him to Finance. At first, `whoami /groups` still showed IT Support because it reads the token for the current Windows sign-in session. After a full sign-out and fresh sign-in, [the new token](Screenshots/AlexFinanceWhoami.png) shows `CORP\alex` with `CORP\GG-Finance` and without `GG-IT-Support`.

- **New access:** [The Finance test file opened in Notepad](Screenshots/AlexFinanceNotepad.png).
- **Old access:** [Notepad showed a permission error for the IT Support file](Screenshots/AlexRestrictedFromIT.png).

On DC01, [event 4729](Screenshots/AlexRemovedEventViewer.png) shows that the administrator removed Alex from a global security group. The group name is outside the crop. A separate [event 4728](Screenshots/AlexFinanceChange.png) explicitly shows the addition of Alex to `GG-Finance`. Together with the before-and-after tokens and file tests, this shows both sides of the transfer: the new access worked, and the old file could no longer be opened.

### 3. Leaver: disable the account and test a new sign-in

I [disabled Alex in Active Directory Users and Computers](Screenshots/AlexDisabledAccount.png). [Event 4725](Screenshots/AlexAccountDisabledEventViewer.png) identifies `CORP\Administrator` as the actor and `CORP\alex` as the disabled account. When I tried to sign in again on CL01, [Windows reported that Alex's account had been disabled](Screenshots/AlexAccountDisabled.png).

This validates a new sign-in attempt under the tested conditions. I did not test whether disabling the account would terminate an already-open session, revoke all existing tickets, or block an offline cached sign-in.

## Audit trail

These are the selected events as displayed on DC01 on **29 November 2026**. The server and client screenshots show different clock times, so I kept the audit timeline in DC01's displayed time and did not infer cross-machine elapsed time.

| DC01 time | Event | What the screenshot establishes |
| --- | --- | --- |
| 00:15:53 | [4728](Screenshots/AlexAccountCreation.png) | Administrator added Alex to a global security group. Target group not visible. |
| 02:17:11 | [4729](Screenshots/AlexRemovedEventViewer.png) | Administrator removed Alex from a global security group. Target group not visible. |
| 02:17:41 | [4728](Screenshots/AlexFinanceChange.png) | Alex was added to `GG-Finance`. |
| 02:26:46 | [4725](Screenshots/AlexAccountDisabledEventViewer.png) | Administrator disabled Alex's account. |

## What I learned

- A transfer is only complete once the employee can use the new access **and** can no longer use the old access. Testing the Finance share alone would have missed a stale IT Support grant.
- A directory change and the permissions in an existing Windows session are different things. A fresh sign-in made the mover test meaningful.
- An audit log shows what an administrator changed. A user-side test shows whether that change had the intended effect. For a stronger evidence pack, I would also capture the full event details and record IDs, the pre-move Finance denial, and the approval or ticket behind each change.

This was a manual test of one synthetic user and two shares, not an assessment of a production environment. See [Microsoft's Windows audit policy reference](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration) for the audit categories and event definitions.

