# Active Directory Joiner, Mover, Leaver Lab

I built a two-VM Windows lab to test how file access changes as an employee joins, transfers teams, and leaves. I moved a synthetic user, Alex, from IT Support to Finance and then disabled his account. I verified the outcomes from his workstation and checked the domain controller's Security log for the administrative changes.

**Result.** Alex could open the IT Support test file when he joined. After the transfer and a fresh sign-in, he could open the Finance test file and was denied access to the old IT Support file. After I disabled his account, Windows blocked his next sign-in.

## Lab setup

| Component | Configuration |
| --- | --- |
| VMware Workstation | Two Windows VMs on the private `IAM-LAB` network |
| `DC01.corp.example.test` | Windows Server domain controller for `corp.example.test`, hosting AD DS, DNS, and two SMB shares |
| `CL01` | Domain-joined Windows 11 workstation used for the file access and sign-in checks |
| `CORP\alex` | Synthetic employee account in the `IAM-Lab` organizational unit |
| `GG-IT-Support` and `GG-Finance` | Global security groups mapped to the read permissions on their respective shares |
| `IAM Lab Audit` | GPO linked to the Domain Controllers OU with Success auditing for Security Group Management and User Account Management |

I used two SMB shares, `IT-Support` and `Finance`, each containing a synthetic test file. I left the parent folder unshared. Each role group had read access through both the share permissions and the NTFS permissions. For the configuration steps, see the [IAM lab setup guide](../IAM-Lab-Setup.md).

## Test results

| Stage | Check from CL01 | Expected | Captured result |
| --- | --- | --- | --- |
| [Joiner](#joiner) | Open the IT Support test file | Allowed | Opened in Notepad |
| [Joiner](#joiner) | Open the Finance test file before the transfer | Denied | No screenshot available |
| [Mover](#mover) | Open the Finance test file after the transfer | Allowed | Opened in Notepad |
| [Mover](#mover) | Open the old IT Support test file after the transfer | Denied | Notepad showed a permission error |
| [Leaver](#leaver) | Start a fresh Windows sign-in after account disablement | Blocked | Windows reported that the account was disabled |

## Joiner

I provisioned Alex for IT Support and signed in as him on CL01. His session showed membership in `CORP\GG-IT-Support`, and I opened the test file from the IT Support share.

*CL01 showing the IT Support share in File Explorer and the test file contents in Notepad.*

![Notepad displays the IT Support test file with the DC01 IT-Support share visible behind it](Screenshots/AlexITSupportNotepad.png)

<details>

<summary>Joiner group membership and audit evidence</summary>

*`whoami /groups` shows `CORP\GG-IT-Support` in the initial Windows session.*

![PowerShell highlights CORP GG-IT-Support in the initial session's group list](Screenshots/AlexITSupportWhoami.png)

*DC01 event 4728 records `CORP\Administrator` adding `CORP\alex` to a global security group. The target group falls outside the visible portion of the event details.*

![Event Viewer shows event 4728 with CORP Administrator as the actor and CORP alex as the member](Screenshots/AlexAccountCreation.png)

</details>

## Mover

I removed Alex from `GG-IT-Support` and added him to `GG-Finance`. His original session still listed IT Support in `whoami /groups`. I signed out completely and signed back in to get a fresh Windows access token. The new session listed `GG-Finance`, and `GG-IT-Support` was absent.

*Finance access granted. The Finance test file opened in Notepad.*

![Notepad displays the Finance test file with the DC01 Finance share visible behind it](Screenshots/AlexFinanceNotepad.png)

*Old IT Support access revoked. Notepad denied access to `\\DC01.corp.example.test\IT-Support\test.txt`.*

![Notepad displays a permission error when Alex tries to open the old IT Support test file](Screenshots/AlexRestrictedFromIT.png)

<details>

<summary>Mover group membership and audit evidence</summary>

*`whoami` identifies `CORP\alex`, and `whoami /groups` shows `CORP\GG-Finance` after the fresh sign-in.*

![PowerShell shows Alex's account and the Finance security group in the updated session](Screenshots/AlexFinanceWhoami.png)

*DC01 event 4729 records the administrator removing Alex from a global security group. The target group falls outside the visible portion of the event details.*

![Event Viewer shows event 4729 with CORP Administrator as the actor and CORP alex as the member](Screenshots/AlexRemovedEventViewer.png)

*DC01 event 4728 records Alex's addition to `GG-Finance`.*

![Event Viewer shows event 4728 with CORP alex as the member and GG-Finance as the target group](Screenshots/AlexFinanceChange.png)

</details>

## Leaver

I disabled Alex in Active Directory Users and Computers on DC01. I then tried a fresh sign-in as Alex on CL01.

*Windows blocked the sign-in and identified the disabled account as the reason.*

![Windows sign-in screen reports that Alex's account has been disabled](Screenshots/AlexAccountDisabled.png)

<details>

<summary>Account disablement and audit evidence</summary>

*Active Directory Users and Computers confirms that the administrator disabled Alex's account.*

![Active Directory Users and Computers displays a confirmation that Alex's account was disabled](Screenshots/AlexDisabledAccount.png)

*DC01 event 4725 identifies `CORP\Administrator` as the actor and `CORP\alex` as the disabled account.*

![Event Viewer shows event 4725 with CORP Administrator as the actor and CORP alex as the target](Screenshots/AlexAccountDisabledEventViewer.png)

</details>

## Audit timeline

These timestamps are from DC01's Security log on **29 November 2026**. The workstation screenshots use a different clock, so the timeline uses only DC01's displayed times.

| DC01 time | Event | Recorded change |
| --- | --- | --- |
| 00:15:53 | [4728](Screenshots/AlexAccountCreation.png) | Administrator added Alex to a global security group. The group name is outside the visible event details. |
| 02:17:11 | [4729](Screenshots/AlexRemovedEventViewer.png) | Administrator removed Alex from a global security group. The group name is outside the visible event details. |
| 02:17:41 | [4728](Screenshots/AlexFinanceChange.png) | Alex was added to `GG-Finance`. |
| 02:26:46 | [4725](Screenshots/AlexAccountDisabledEventViewer.png) | Administrator disabled Alex's account. |

See [Microsoft's Windows security event reference](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/appendix-l--events-to-monitor) for the event definitions.

## What I learned

- A department transfer has two access checks. Opening the Finance file confirmed that the new grant worked. Attempting to open the old IT Support file verified revocation.
- A change in AD group membership can leave an existing Windows session with its original group list. Signing out and back in gave me a fresh token for the mover checks. [Microsoft's Windows access token documentation](https://learn.microsoft.com/en-us/windows/win32/secauthz/access-tokens)
- The domain controller's audit events show the administrative changes. The workstation checks show the effective file access and sign-in outcomes.

The evidence covers one user, two shares, and a fresh sign-in after disablement. Existing sessions, previously issued tickets, and offline cached sign-ins were outside the test scope.

## Optional practice with a generated employee

Alex's results above document the completed run. To repeat the workflow, use **Aisha Ho** (`lab.itsupport.002`) in **IAM-Lab → Employees → IT Support**. She is one of the 22 staged employees in the [access-review roster](../ad-access-review/approved-access.csv). Keep this rehearsal outside the interval between the two access-review exports.

| Stage | Action on DC01 | Check on CL01 |
| --- | --- | --- |
| Joiner | Confirm Aisha starts disabled with neither share group. Set a unique lab password, enable her and add `GG-IT-Support`. | Sign in as `CORP\lab.itsupport.002`. Open the IT Support file and check that Finance is denied. |
| Mover | For the simulated transfer, change her Department attribute to `Finance`, remove `GG-IT-Support` and add `GG-Finance`. Keep her logon and OU for this rehearsal. | Sign out fully and sign back in. Open the Finance file and check that IT Support is denied. |
| Leaver | Sign Aisha out of CL01, disable her account on DC01 and remove `GG-Finance`. | With DC01 reachable, try a fresh sign-in and record the actual outcome. |

After recording the evidence, restore Aisha's Department attribute to `IT Support` and verify she is disabled with neither share group. This returns her to her approved staged state for the review. Save rehearsal evidence under a separate name from Alex's screenshots.
