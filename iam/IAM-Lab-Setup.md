# VMware IAM lab: Joiner, mover, leaver

**Goal:** Use Active Directory to grant, change and revoke access for a fictional employee, then prove what happened. The lab uses two new VMware Workstation guests and no paid services. Run the steps inside the guests unless a step explicitly says VMware. This is a walkthrough, not a completed installation or test.

**First session:** Download the two ISOs and get both guests installed, activated and isolated. Then build the domain and join CL01. Do the access tests in a second session if setup takes longer than expected.

## Part 1: Build the Windows lab

**1. Download two Microsoft x64 ISOs.** Get [Windows Server 2025 Evaluation](https://www.microsoft.com/en-us/evalcenter/download-windows-server-2025) (180 days) and [Windows 11 Enterprise Evaluation](https://www.microsoft.com/en-us/evalcenter/evaluate-windows-11-enterprise) (90 days). Save them outside OneDrive and iCloud. Use Enterprise, not Home, for the client.

**2. Create the VMs in VMware.** Go to **File → New Virtual Machine**. Choose **I will install the operating system later**, select the appropriate guest OS, and save to a local folder such as `C:\Users\swdon\HomeLab`. In each VM’s **Settings → CD/DVD**, select the matching ISO and enable **Connect at power on**.
- **DC01:** 2 virtual CPUs, 4 GB RAM, 80 GB growable disk. In Windows Setup choose **Windows Server 2025 Standard Evaluation (Desktop Experience)** so you get the GUI.
- **CL01:** 2 virtual CPUs, 6 GB RAM, 80 GB growable disk. Use UEFI, Secure Boot and a virtual TPM. If VMware hasn’t added the TPM, enable VM encryption in the VM settings, then add **Trusted Platform Module** under Hardware. Keep the VM encryption password somewhere safe. [Broadcom’s Windows 11 VM guide](https://knowledge.broadcom.com/external/article?legacyId=86207)

**3. Install and update, then isolate.** Start with **NAT** for initial setup, Windows Update and activation. Microsoft says Server evaluation needs internet activation in the first 10 days. Rename the guests themselves to `DC01` and `CL01` using **Win + R → sysdm.cpl → Computer Name → Change**, then reboot. Before shutting down, complete the CL01 local-admin check below. Then shut both down and change each VM’s only network adapter to **LAN Segment** in VMware. Create a segment called `IAM-LAB` and select it on both. Do not use Bridged or leave a second NAT adapter attached.

**Before switching CL01 to the isolated network:** Before moving **CL01** off NAT, finish Windows setup and activation, then make sure you can sign in with a **local administrator inside the VM**. If you don’t already have one, go to **Settings → Accounts → Other users → Add account**, choose **Add a user without a Microsoft account**, then change its account type to **Administrator**. Test signing in as `CL01\labadmin` before switching to `IAM-LAB`. That’s the account you’ll use to start the domain join in step 6. [Microsoft’s account setup guide](https://support.microsoft.com/en-us/windows/security/identity-signin/manage-user-accounts-in-windows)

If the VMware ISO boots again after setup, disconnect the virtual CD/DVD. Once switched to `IAM-LAB`, loss of internet access is expected.

**4. Set static IPs inside the guests.** In each VM, open **Win + R → ncpa.cpl → Ethernet Properties → Internet Protocol Version 4**. Use the following, or choose a different unused subnet if this one conflicts:
- **DC01:** IP `10.77.10.10`, mask `255.255.255.0`, preferred DNS `10.77.10.10`.
- **CL01:** IP `10.77.10.20`, same mask, preferred DNS `10.77.10.10`.
- Leave the gateway and alternate DNS blank on both. The client needs the domain controller’s DNS, not your router or public DNS.

**5. Create the domain on DC01.** Open **Server Manager → Manage → Add Roles and Features → Role-based installation**. Select DC01 and install **Active Directory Domain Services**, including the management tools. Then click the notification flag → **Promote this server to a domain controller → Add a new forest**. Enter `corp.example.test`. Leave DNS Server enabled, use `CORP` as the short domain name, and set a separate Directory Services Restore Mode password. Complete the prerequisite check, install, and let the VM reboot. [Microsoft’s AD DS installation guide](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/deploy/install-active-directory-domain-services--level-100-)

**6. Join CL01 to the domain.** As a local administrator on CL01, run `nslookup -type=SRV _ldap._tcp.dc._msdcs.corp.example.test`. It should return DC01. Then open **sysdm.cpl → Computer Name → Change → Domain** and enter `corp.example.test`. When prompted, enter `CORP\Administrator` with the original built-in Administrator password you set during Windows Server installation, not the separate DSRM recovery password from Step 5. Then restart. If the join fails, check the VMware segment and CL01’s DNS before changing firewall settings. If DNS returns DC01 but the join still fails, compare DC01 and CL01’s clocks and check the last join attempt in `C:\Windows\Debug\netsetup.log` on CL01. [Microsoft’s domain-join guide](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/manage/join-computer-to-domain)

## Part 2: Build and test the IAM controls

**7. Create Alex and two role groups.** On DC01, open **Server Manager → Tools → Active Directory Users and Computers**. Right-click `corp.example.test` → **New → Organizational Unit** and name it `IAM-Lab`. Inside it, create a standard user named Alex with logon `alex`, and two **Global / Security** groups: `GG-IT-Support` and `GG-Finance`. Don’t add Alex to either group yet. Use a unique lab password, not one you use elsewhere.

**8. Create two test shares.** For this two-VM lab only, put them on DC01. Create `C:\IAMLabShares\IT-Support` and `C:\IAMLabShares\Finance`, each with a harmless text file. For each folder:
- **Properties → Security → Advanced → Disable inheritance → Convert inherited permissions**. Remove broad access entries such as **Users**, **Authenticated Users** or **Everyone** if present. Keep **SYSTEM** and **Administrators**. Give only the matching CORP group **Read & execute**.
- **Properties → Sharing → Advanced Sharing → Share this folder → Permissions**. Remove **Everyone**, give the matching group **Read**, and keep administrator access. Both share and file-system permissions must allow access. If needed, enable **File and Printer Sharing (SMB-In)** for the DC’s domain firewall profile, scoped to CL01. Don’t disable the firewall.

**9. Turn on auditing before testing.** On DC01 open **Group Policy Management**. Right-click the **Domain Controllers** OU → **Create a GPO in this domain, and Link it here**. Name it `IAM Lab Audit` and edit it. Go to **Computer Configuration → Policies → Windows Settings → Security Settings → Advanced Audit Policy Configuration → Audit Policies → Account Management**. Enable **Success** for **Audit User Account Management** and **Audit Security Group Management**. Run `gpupdate /force` on DC01. [Microsoft’s audit policy reference](https://learn.microsoft.com/en-us/windows-server/identity/ad-ds/plan/security-best-practices/advanced-audit-policy-configuration)

**10. Run the three tests.** Use **Other user → CORP\alex** at the CL01 sign-in screen. Make sure the server stays on throughout.

1. **Joiner:** Add Alex to `GG-IT-Support` in AD Users and Computers. Sign in as Alex. In File Explorer, open `\\DC01.corp.example.test\IT-Support` and `\\DC01.corp.example.test\Finance`. Expect **IT Support allowed, Finance denied**.
2. **Mover:** Sign Alex out completely. On DC01, remove Alex from IT Support and add Alex to Finance. Sign in again so Alex gets fresh group permissions. Expect **Finance allowed, IT Support denied**. Use `whoami /groups` on CL01 if you need to verify which groups the new session picked up.
3. **Leaver:** Sign Alex out, then right-click the account in AD Users and Computers and choose **Disable Account**. With DC01 reachable, try a fresh sign-in using Alex’s known-good password. Expect **sign-in denied**. This proves new domain sign-ins are blocked, not that an already-open session was terminated.

**11. Save the evidence.** On DC01, open **Event Viewer → Windows Logs → Security → Filter Current Log**, and enter `4728,4729,4725`. These record a member added to a global security group, a member removed, and an account disabled. Save the timestamps, actor and target alongside screenshots of the allowed and denied outcomes. For each stage, write a mock ticket with **request → approval → expected result → actual result → evidence**. If both shares fail, first check `Test-NetConnection DC01.corp.example.test -Port 445` from CL01. A network failure isn’t proof the access control worked.

## Test record

Use new Explorer windows after signing in and open the test file, not just the folder. Record the actual outcome, not the expected one. Use the same time zone throughout.

| Stage | Action tested as Alex on CL01 | Expected | Actual / timestamp / evidence |
|---|---|---|---|
| Joiner | Open and read IT-Support test file | Allowed | |
| Joiner | Open Finance test file | Access denied | |
| Mover | Open IT-Support test file after full sign-out and fresh sign-in | Access denied | |
| Mover | Open and read Finance test file | Allowed | |
| Leaver | Fresh sign-in with correct password and DC01 reachable | Sign-in denied | |

**Mock ticket template:** Request and reason → approver and time → change and actor → expected checks → actual results → screenshots or event references → reviewer and follow-up. Save the evidence outside the VMs. Never include passwords or recovery keys.

**Interpret the evidence:** DC events 4728/4729 show group membership changes, not proof that access changed. Pair them with the two opposite share outcomes in the fresh mover session. Event 4725 shows that Alex was disabled; pair it with the fresh sign-in result. If both shares fail, troubleshoot DNS and SMB before recording a denial. If the DC is unreachable, the leaver test is inconclusive because Windows can cache prior domain sign-ins.

**Optional evidence:** Audit Logon failures on CL01 if you want a local 4625 event where generated; the DC GPO above does not configure the client. For an SMB share-permission failure, Audit Detailed File Share can produce 5145. For a file-system denial, use Audit File System plus a matching folder auditing entry (SACL) and look for 4656 failure; 4663 is a success event. This is optional; screenshots of actual outcomes and the core DC events are enough for v1.

## Stop point

You’re done with v1 once all five checks are observed and you can explain which control each piece of evidence supports. Keep the scope clear: this tests fresh domain sign-ins and two mock shares, not termination of existing sessions or offboarding across other apps. Add Wazuh or PowerShell automation only after the manual workflow works.

## Continue with the generated employees

After the original Alex exercise, expand **IAM-Lab → Employees** to find the five department OUs. The [employee generator](New-LabEmployees.ps1) previews the default 25 accounts and creates them when run with `-Apply` on DC01. Accounts begin disabled with no department group memberships. If you have already generated them, go directly to the [access-review walkthrough](ad-access-review/README.md). Its setup table identifies which three employees to enable for the exercise.
