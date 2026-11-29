# Active Directory access review and remediation

**Mon–Tue · 3–4 hours · IAM and GRC · Planned**

Can a reviewer find access that outlived a transfer or a contract? Use DC01 from the [JML lab](../active-directory-jml/README.md). Compare six synthetic users with an approved roster, record the reviewer's decision, make the changes manually, and verify them with a second export.

## 1. Prepare DC01 and the review population

1. Start DC01 and sign in with your lab administrator account. The review runs entirely on DC01. CL01 is optional.
2. Copy this project folder into the guest as `C:\Lab\ad-access-review` using your usual VM file transfer. Keep the CSV and PowerShell script together. Open **Windows PowerShell** inside the guest.
3. Run the following preflight. Confirm the domain, then check that both group distinguished names end with `OU=IAM-Lab,DC=corp,DC=example,DC=test`. The review script uses those exact groups.

```powershell
Set-Location C:\Lab\ad-access-review
Import-Module ActiveDirectory
(Get-ADDomain).DNSRoot
Get-ADGroup GG-Finance | Select-Object DistinguishedName
Get-ADGroup GG-IT-Support | Select-Object DistinguishedName
```

4. Open **Server Manager → Tools → Active Directory Users and Computers**. Expand `corp.example.test`. Right-click **IAM-Lab → New → Organizational Unit** and name it `Access-Review`. Leave Alex in his existing OU.
5. Open the [approved-access CSV](approved-access.csv). Treat it as the mock business owner's roster, agreed **before** looking at AD. Its contract end date is the last approved day. The business record says Kai's contract ended on 27 November 2026 and the account should be disabled by review day. An AD account can still have its Enabled flag set after a business end date.

| Approved role | Accounts | Approved direct department group | Expected account state |
| --- | --- | --- | --- |
| Finance | `rev.maya`, `rev.noah`, `rev.leah` | `GG-Finance` | Enabled |
| IT Support | `rev.owen`, `rev.ava` | `GG-IT-Support` | Enabled |
| Former contractor | `rev.kai` | Neither department group | Disabled |

## 2. Build the six accounts and seed the exceptions

1. Right-click **Access-Review → New → User**. For the first user, enter `Maya` for first name, `Review` for last name, and `rev.maya` for user logon name. Enter a unique lab password. Finish the wizard with the account enabled. Repeat for Noah, Leah, Owen, Ava, and Kai using the logon names in the table. Use the same OU for all six accounts.
2. For each Finance and IT Support user, open **Properties → Member Of → Add**. Enter their approved group, choose **Check Names → OK → Apply**. Leave default membership such as `Domain Users` in place.
3. Seed the stale transfer by also adding **rev.maya** to **GG-IT-Support**. Keep her approved Finance membership.
4. Seed the contractor exception by leaving **rev.kai** enabled with neither department group. The CSV supplies the business end date. This test measures the AD Enabled flag and direct memberships.
5. Confirm that the child OU lists exactly six users. Group objects stay in the parent OU. The review excludes nested membership, other OUs, file ACLs, and the previous JML user.

## 3. Run the read-only review

Open [Review-Access.ps1](Review-Access.ps1). It reads the child OU with `Get-ADUser`, reads both groups with `Get-ADGroupMember`, and compares each user's Enabled flag and two direct memberships against the CSV. Its only writes are local report files. It stops if the OU and roster disagree or a query fails.

1. Keep these commands in the same PowerShell window. Use the same review date and CSV for both runs. Choose fresh output folder names for a repeat exercise.

```powershell
$reviewDate = (Get-Date).Date
.\Review-Access.ps1 -ReviewDate $reviewDate -OutputDirectory .\before
Import-Csv .\before\exceptions.csv | Format-Table Account,Check,Expected,Actual
```

2. Open `before\review.csv`. Expect 18 checks across six accounts. With the two seeds in place, expect **two** exceptions. Maya's IT Support membership and Kai's Enabled flag should each show `Expected=False` and `Actual=True`. Investigate any difference before changing access.
3. Keep both CSV files from this run. If PowerShell reports a missing module, check that you're on DC01 and have installed the AD DS management tools. If the roster check fails, compare `Get-ADUser -Filter * -SearchBase 'OU=Access-Review,OU=IAM-Lab,DC=corp,DC=example,DC=test' -SearchScope OneLevel | Select-Object SamAccountName` with the CSV.

## 4. Record the decisions and remediate manually

1. Create `decision-log.md` in the project folder. Use one row per actual finding. In a solo lab, identify yourself as the operator and label owner approval as simulated. Use your actual observation time.

| Account and check | Business basis | Decision and reason | Reviewer / decision time | Operator / change time | Retest evidence |
| --- | --- | --- | --- | --- | --- |
| | | | | | |

2. For Maya's stale access, compare the observed group with the Finance role. If the finding matches, record the decision to remove IT Support membership and retain Finance.
3. For Kai, compare the contract end with the review date and record the decision to disable the account.
4. In AD Users and Computers, open **rev.maya → Properties → Member Of**, select **GG-IT-Support**, and choose **Remove → Apply**. Check that Finance is still listed.
5. Right-click **rev.kai → Disable Account**. Confirm the name, accept the prompt, and record the change time. For optional screenshots, capture the membership or disable confirmation after the change.

## 5. Retest and assemble the write-up

```powershell
.\Review-Access.ps1 -ReviewDate $reviewDate -OutputDirectory .\after
Import-Csv .\after\review.csv | Where-Object Account -in 'rev.maya','rev.kai' |
    Format-Table Account,Check,Expected,Actual,Result
```

1. Check that `after\review.csv` contains all 18 checks. With both fixes applied, expect zero exceptions and a header-only `after\exceptions.csv`. Use the full review to confirm Maya retained Finance and Kai is disabled.
2. Add each retest row or report path to the decision log. If a finding persists, keep it open with an owner and next action.
3. Copy the before and after folders and decision log from DC01 into this repository project folder. For GitHub, include the approved CSV, read-only script, both report pairs, and the decision log. Summarise the actual counts and review scope at the top of this page after running the lab.

[Microsoft Learn — Get-ADGroupMember](https://learn.microsoft.com/en-us/powershell/module/activedirectory/get-adgroupmember)
