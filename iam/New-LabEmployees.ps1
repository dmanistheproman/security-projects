#requires -Version 5.1
<#
.SYNOPSIS
Generates a fictional employee roster for the corp.example.test lab.
.DESCRIPTION
With no switches, returns roster objects locally. Use -Apply on DC01 to create
department OUs under IAM-Lab/Employees and disabled users with a Department
attribute. The IAM-Lab OU must already exist. Existing generated users are
skipped, preserving later password, group and account-state changes.
.EXAMPLE
.\New-LabEmployees.ps1 | Format-Table DisplayName, SamAccountName, Department
.EXAMPLE
.\New-LabEmployees.ps1 -Departments 'Finance','IT Support','Legal' -EmployeesPerDepartment 3 -Apply
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string[]]$Departments = @('Finance', 'IT Support', 'HR', 'Operations', 'Sales'),

    [ValidateRange(1, 999)]
    [int]$EmployeesPerDepartment = 5,

    [switch]$Apply
)

$ErrorActionPreference = 'Stop'
$server = 'DC01.corp.example.test'
$domain = 'corp.example.test'
$labOU = 'OU=IAM-Lab,DC=corp,DC=example,DC=test'
$employeesOU = "OU=Employees,$labOU"
$givenNames = 'Aisha','Amir','Anika','Ben','Chloe','Daniel','Ethan','Farah','Grace','Hana','Isaac','Jia','Lucas','Mei','Nadia','Priya','Ryan'
$surnames = 'Chan','Chen','Chua','Das','Goh','Ho','Kaur','Koh','Lee','Lim','Menon','Ng','Ong','Rahman','Seah','Shah','Singh','Tan','Teo'

# Derive each login from the department and sequence so a larger run keeps
# the same employees. Reserve 12 characters for the department in a 20-character login.
$departmentCodes = @{}
$roster = foreach ($department in $Departments) {
    if ($department -notmatch '^[A-Za-z](?:[A-Za-z0-9 -]{0,58}[A-Za-z0-9])?$') {
        throw "Invalid department '$department'. Use up to 60 letters, digits, spaces or hyphens, starting with a letter."
    }
    $code = ($department -replace '[ -]', '').ToLowerInvariant()
    $code = $code.Substring(0, [Math]::Min(12, $code.Length))
    if ($departmentCodes.ContainsKey($code)) {
        throw "Departments '$department' and '$($departmentCodes[$code])' produce the same login prefix '$code'."
    }
    $departmentCodes[$code] = $department
    # AD limits employeeID to 16 characters. Keep the original LAB- prefix
    # where it fits so a retry recognises accounts created by the earlier script.
    $idPrefix = $code
    if ($code.Length -le 8) { $idPrefix = "LAB-$code" }
    $offset = 0
    foreach ($letter in $code.ToCharArray()) { $offset += [int]$letter }

    for ($number = 1; $number -le $EmployeesPerDepartment; $number++) {
        $first = $givenNames[($offset + $number) % $givenNames.Count]
        $last = $surnames[(2 * $offset + $number) % $surnames.Count]
        $login = 'lab.{0}.{1:000}' -f $code, $number
        [pscustomobject]@{
            DisplayName       = "$first $last"
            GivenName         = $first
            Surname           = $last
            SamAccountName    = $login
            UserPrincipalName = "$login@$domain"
            Department        = $department
            EmployeeID        = '{0}-{1:000}' -f $idPrefix, $number
            Path              = "OU=$department,$employeesOU"
        }
    }
}

if (-not $Apply) {
    $roster
    return
}

Import-Module ActiveDirectory
$null = Get-ADOrganizationalUnit -Identity $labOU -Server $server

function New-LabOUIfMissing ([string]$Name, [string]$Parent) {
    $existing = Get-ADOrganizationalUnit -Filter "Name -eq '$Name'" -SearchBase $Parent -SearchScope OneLevel -Server $server
    if (-not $existing) {
        New-ADOrganizationalUnit -Name $Name -Path $Parent -ProtectedFromAccidentalDeletion $true -Server $server
    }
}

New-LabOUIfMissing 'Employees' $labOU
foreach ($department in $Departments) {
    New-LabOUIfMissing $department $employeesOU
}

foreach ($employee in $roster) {
    $login = $employee.SamAccountName
    $upn = $employee.UserPrincipalName
    $commonName = "$($employee.DisplayName) ($login)"
    $expectedDN = "CN=$commonName,$($employee.Path)"
    $matchesByLogin = @(Get-ADUser -Filter "SamAccountName -eq '$login' -or UserPrincipalName -eq '$upn'" -Properties EmployeeID -Server $server)
    if ($matchesByLogin.Count -eq 0) {
        $properties = @{}
        foreach ($property in $employee.PSObject.Properties) {
            $properties[$property.Name] = $property.Value
        }
        New-ADUser @properties -Name $commonName -Enabled $false -Server $server
        $status = 'Created'
    } elseif ($matchesByLogin.Count -eq 1 -and $matchesByLogin[0].DistinguishedName -eq $expectedDN -and
              $matchesByLogin[0].SamAccountName -eq $login -and $matchesByLogin[0].EmployeeID -eq $employee.EmployeeID) {
        $status = 'Already exists'
    } else {
        throw "Login '$login' or '$upn' belongs to another or moved account. Review the match on $server before continuing."
    }
    [pscustomobject]@{ SamAccountName = $login; Department = $employee.Department; Status = $status }
}
