# Active Directory access review and remediation

I reviewed 25 synthetic employee accounts in Active Directory against the approved roster for **30 November 2026**. The first run found two exceptions. A Finance employee retained IT Support membership, and an Operations contractor’s account was still enabled after her contract ended. **The retest covered the same 100 checks and reported zero exceptions.**

## How I tested the control

On DC01, I ran a read-only PowerShell review of the five department OUs under `IAM-Lab\Employees`. The script first reconciles the AD account list with the roster. It then compares each employee’s department, enabled status and direct membership in the two groups `GG-Finance` and `GG-IT-Support`. I used the same review date for the before and after runs so the contractor’s eligibility was assessed on the same basis. [Approved roster](approved-access.csv) · [Review script](Review-Access.ps1)

## Findings and retest

| Account | Approved state and reason | Initial finding | Verified on retest |
| --- | --- | --- | --- |
| Jia Ho (`lab.finance.001`) | Active Finance employee approved for `GG-Finance` only. | `GG-IT-Support` membership was `True` (expected `False`). | IT Support membership was `False`. Finance membership and the account’s enabled flag both remained `True`. |
| Hana Goh (`lab.operations.005`) | Operations contractor whose last approved day was 27 November 2026. Her account should be disabled by the review date. | `Enabled` was `True` (expected `False`). | `Enabled` was `False`. The account remained in the review population and had neither department group. |

### Initial evidence

The first run reported **25 accounts, 100 checks, 2 exceptions**. A typo in the first command to display the report (`expectations.csv`) caused the red file error. The next command opened `before\exceptions.csv` and displayed both findings.

![Initial PowerShell review showing the two exceptions for Jia’s IT Support membership and Hana’s enabled account](Screenshots/ReviewAccessInitial.png)

### Retest evidence

The upper rows redisplay the **before** report. The new run is the command targeting `.\after`. It reported **25 accounts, 100 checks, 0 exceptions**. The eight rows from `after\review.csv` show all four checks matched for each affected account.

![Retest showing zero exceptions and eight matching checks across the two affected accounts](Screenshots/ReviewAccessAfter.png)

The screenshots establish the directory state at each review. The project folder contains the screenshots, roster and script. The raw report exports and a dated approval or change log are absent, so the operator, approval and exact change times cannot be verified from these files. Effective share access and sign-in behaviour were outside this test.

<details>
<summary>Reproduce the lab using the five-part walkthrough</summary>

Review the 25 synthetic employees under `IAM-Lab\Employees` on DC01. The mock business owner approved two employees for active access, staged 22 accounts for future hires, and recorded the last day of one contractor. Compare that decision with AD, investigate the exceptions, and retain evidence of the retest.

**Start here if you already ran the employee generator.** Use the accounts in their existing department OUs. Alex and both share groups stay in the parent `IAM-Lab` OU. This lab runs on DC01 and needs no sign-ins on CL01.

## 1. Open the kit on DC01

1. In VMware Workstation, open **DC01 → VM → Settings → CD/DVD → Use ISO image file**. On the host, select `C:\HomeLab\security-projects\iam\EmployeeLabs.iso`, check **Connected**, and click **OK**.
2. In DC01, open **This PC → DVD drive (EMPLOYEE_LABS)**. Copy the entire `ad-access-review` folder to `C:\Lab`. Open **Windows PowerShell** using your lab administrator account. Keep the CSV beside the review script.
3. Run the inventory below. Expect five users in each of Finance, HR, IT Support, Operations and Sales. On a fresh generator run all 25 start disabled. If the default generation stopped partway through, run the corrected `New-LabEmployees.ps1` from the DVD root with `-Apply`, then repeat the inventory. If you deliberately generated a different roster, reconcile the differences with the mock owner before issuing a report.

```powershell
Set-Location C:\Lab\ad-access-review
Import-Module ActiveDirectory
$server = 'DC01.corp.example.test'
$labOU = 'OU=IAM-Lab,DC=corp,DC=example,DC=test'
$employeesOU = "OU=Employees,$labOU"
Get-ADUser -Filter * -Server $server -SearchBase $employeesOU -SearchScope Subtree -Properties Department |
    Group-Object Department | Select-Object Name,Count
'GG-Finance','GG-IT-Support' | ForEach-Object {
    Get-ADGroup -Identity "CN=$_,$labOU" -Server $server | Select-Object Name,DistinguishedName
}
```

## 2. Prepare three accounts

Open [approved-access.csv](approved-access.csv). This is the signed-off roster for the exercise. Keep the same copy for both reviews. The **Approved setup** column below describes the expected state on 30 November 2026. The last column gives the two deliberate differences to introduce for the first review.

| Employee and logon | Approved setup | Set up for the first review |
| --- | --- | --- |
| Jia Ho · `lab.finance.001` | Enabled, Finance, direct member of `GG-Finance` | Also add `GG-IT-Support` to simulate access left over from a transfer |
| Ryan Goh · `lab.itsupport.001` | Enabled, IT Support, direct member of `GG-IT-Support` | Use the approved setup as a comparison |
| Hana Goh · `lab.operations.005` | Disabled, Operations, neither group. Her contract ended 27 November 2026 | Enable her account to simulate missed offboarding |
| Remaining 22 employees | Staged, disabled, neither group | Leave freshly generated accounts as they are |

1. In **Active Directory Users and Computers**, expand **IAM-Lab → Employees**. Find Jia in **Finance**, Ryan in **IT Support**, and Hana in **Operations**. Confirm the logon beside each display name.
2. For each of those three accounts that is disabled and has never had a password, right-click **Reset Password** and set a different lab password. Right-click **Enable Account**. Reuse any account you already enabled for testing. The other 22 need no passwords.
3. Under **Properties → Member Of**, add the groups listed above. Jia should have both groups, Ryan only IT Support, and Hana neither. Leave default membership such as `Domain Users` alone. Keep the employees in their original OUs.
4. If you previously used another generated account, its current settings might produce further findings. Record what you observe.

## 3. Run the first review

[Review-Access.ps1](Review-Access.ps1) reads all users beneath `Employees` and the direct members of the two groups at the root of `IAM-Lab`. For every employee it checks the **Department attribute**, **Enabled flag**, **Finance membership**, and **IT Support membership**. These checks cover directory state. Effective share access and nested membership are outside this review.

Use the same review date and CSV for both runs. The contract end date is the last approved day. Record the actual observation and action times in your decision log. For a repeat exercise, use fresh output directories to preserve earlier evidence.

```powershell
$reviewDate = [datetime]'2026-11-30'
.\Review-Access.ps1 -ReviewDate $reviewDate -OutputDirectory .\before
Import-Csv .\before\exceptions.csv | Format-Table Account,Check,Expected,Actual
```

Expect **25 accounts, 100 checks, two exceptions** if the starting state matches section 2. The script stops before reporting if the AD population and roster differ, and lists missing or unexpected logons. A missing account requires investigation even when the remaining accounts match.

| Account | Check | Expected | Seeded observation |
| --- | --- | --- | --- |
| `lab.finance.001` | GG-IT-Support | False | True |
| `lab.operations.005` | Enabled | False | True |

## 4. Record decisions and remediate

Create `decision-log.md` next to the reports. Record each **actual** finding and the business owner's decision before changing access. Label owner approval as simulated and identify who performed the change.

| Account / check | Business basis | Decision | Reviewer / time | Operator / change time | Retest evidence |
| --- | --- | --- | --- | --- | --- |
| | | | | | |

For the two seeded findings, carry out the approved decisions on DC01:

1. Open **Jia Ho → Properties → Member Of**. Remove **GG-IT-Support** and retain **GG-Finance**.
2. Right-click **Hana Goh → Disable Account**. The approved roster retains the account for review after her contract ends.

## 5. Retest and keep the evidence

```powershell
.\Review-Access.ps1 -ReviewDate $reviewDate -OutputDirectory .\after
Import-Csv .\after\review.csv | Where-Object Account -in 'lab.finance.001','lab.operations.005' |
    Format-Table Account,Check,Expected,Actual,Result
```

With both findings resolved and the rest of the roster matching, expect **100 checks and zero exceptions**. Confirm Jia retained Finance access and Hana is disabled. A zero-finding run produces a header-only `exceptions.csv` and a full `review.csv`. Keep both from each run alongside the decision log. Record open findings and actual counts in your portfolio when you have run the lab.

[Microsoft Get-ADUser reference](https://learn.microsoft.com/en-us/powershell/module/activedirectory/get-aduser) · [Microsoft Get-ADGroupMember reference](https://learn.microsoft.com/en-us/powershell/module/activedirectory/get-adgroupmember)

</details>
