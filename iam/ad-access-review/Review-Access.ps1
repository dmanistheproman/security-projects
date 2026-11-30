[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$OutputDirectory,
    [Parameter(Mandatory)][datetime]$ReviewDate,
    [string]$ApprovedAccess = (Join-Path $PSScriptRoot 'approved-access.csv')
)

# Run in Windows PowerShell on DC01. All directory calls are reads.
$ErrorActionPreference = 'Stop'
$server = 'DC01.corp.example.test'
$labOU = 'OU=IAM-Lab,DC=corp,DC=example,DC=test'
$reviewOU = "OU=Employees,$labOU"
$groups = @('GG-Finance', 'GG-IT-Support')
$approved = @(Import-Csv -LiteralPath $ApprovedAccess)
if ($approved.Count -eq 0) { throw 'The approved roster is empty.' }
$required = 'SamAccountName', 'Department', 'Lifecycle', 'ApprovedGroup', 'ContractEnd'
foreach ($column in $required) {
    if ($column -notin $approved[0].PSObject.Properties.Name) { throw "Missing CSV column: $column" }
}
$names = @($approved | ForEach-Object { $_.SamAccountName })
if (@($names | Sort-Object -Unique).Count -ne $names.Count) { throw 'Duplicate account in the roster.' }
if (Test-Path -LiteralPath $OutputDirectory) { throw 'Choose a new output directory for this run.' }

$users = @(Get-ADUser -Filter * -Server $server -SearchBase $reviewOU -SearchScope Subtree -Properties Department)
$actualNames = @($users | ForEach-Object { $_.SamAccountName })
$missing = @($names | Where-Object { $_ -notin $actualNames })
$unexpected = @($actualNames | Where-Object { $_ -notin $names })
if ($missing.Count -or $unexpected.Count) {
    throw "Roster mismatch in Employees. Missing: [$($missing -join ', ')]. Unexpected: [$($unexpected -join ', ')]."
}
$members = @{}
foreach ($group in $groups) {
    $members[$group] = @(Get-ADGroupMember -Identity "CN=$group,$labOU" -Server $server |
        ForEach-Object { $_.DistinguishedName })
}

$runTime = [datetime]::UtcNow.ToString('o')
$report = foreach ($row in $approved) {
    if (-not $row.Department -or $row.Lifecycle -notin 'Active','Staged','Contractor' -or
        ($row.ApprovedGroup -and $row.ApprovedGroup -notin $groups) -or
        ($row.Lifecycle -eq 'Staged' -and $row.ApprovedGroup) -or
        (($row.Lifecycle -eq 'Contractor') -ne [bool]$row.ContractEnd)) {
        throw "Invalid department, lifecycle, group or contract date in the roster for $($row.SamAccountName)."
    }
    $user = $users | Where-Object SamAccountName -eq $row.SamAccountName
    $expectedEnabled = $row.Lifecycle -ne 'Staged'
    if ($row.ContractEnd) {
        $end = [datetime]::ParseExact($row.ContractEnd, 'yyyy-MM-dd', [cultureinfo]::InvariantCulture)
        $expectedEnabled = $ReviewDate.Date -le $end.Date
    }
    $checks = [ordered]@{
        Department = @($row.Department, $user.Department)
        Enabled = @($expectedEnabled, $user.Enabled)
    }
    foreach ($group in $groups) {
        $checks[$group] = @(($expectedEnabled -and $row.ApprovedGroup -eq $group), ($user.DistinguishedName -in $members[$group]))
    }
    foreach ($check in $checks.Keys) {
        $expected, $actual = $checks[$check]
        [pscustomobject]@{
            ObservedUTC = $runTime
            ReviewDate = $ReviewDate.ToString('yyyy-MM-dd')
            Account = $row.SamAccountName
            Lifecycle = $row.Lifecycle
            Check = $check
            Expected = $expected
            Actual = $actual
            Result = if ($expected -eq $actual) { 'Match' } else { 'Exception' }
        }
    }
}

$exceptions = @($report | Where-Object Result -eq 'Exception')
$folder = New-Item -ItemType Directory -Path $OutputDirectory
$report | Export-Csv (Join-Path $folder.FullName 'review.csv') -NoTypeInformation -Encoding UTF8
$file = Join-Path $folder.FullName 'exceptions.csv'
if ($exceptions.Count) {
    $exceptions | Export-Csv $file -NoTypeInformation -Encoding UTF8
} else {
    # Preserve the same CSV schema when every check matches.
    ($report[0] | ConvertTo-Csv -NoTypeInformation)[0] | Set-Content $file -Encoding UTF8
}
Write-Output "$($users.Count) accounts, $($report.Count) checks, $($exceptions.Count) exceptions."
