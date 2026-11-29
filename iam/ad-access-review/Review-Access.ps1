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
$reviewOU = "OU=Access-Review,$labOU"
$groups = @('GG-Finance', 'GG-IT-Support')
$roleGroups = @{ Finance = 'GG-Finance'; 'IT Support' = 'GG-IT-Support'; 'Former contractor' = '' }
$approved = @(Import-Csv -LiteralPath $ApprovedAccess)
if ($approved.Count -eq 0) { throw 'The approved roster is empty.' }
$required = 'SamAccountName', 'Role', 'ApprovedGroup', 'ContractEnd'
foreach ($column in $required) {
    if ($column -notin $approved[0].PSObject.Properties.Name) { throw "Missing CSV column: $column" }
}
$names = @($approved | ForEach-Object { $_.SamAccountName })
if (@($names | Sort-Object -Unique).Count -ne $names.Count) { throw 'Duplicate account in the roster.' }
if (Test-Path -LiteralPath $OutputDirectory) { throw 'Choose a new output directory for this run.' }

$users = @(Get-ADUser -Filter * -Server $server -SearchBase $reviewOU -SearchScope OneLevel)
if ($users.Count -ne $names.Count -or @($users | Where-Object { $_.SamAccountName -notin $names }).Count) {
    throw 'The review OU and approved roster differ. Reconcile the account lists before issuing a report.'
}
$members = @{}
foreach ($group in $groups) {
    $members[$group] = @(Get-ADGroupMember -Identity "CN=$group,$labOU" -Server $server |
        ForEach-Object { $_.DistinguishedName })
}

$runTime = [datetime]::UtcNow.ToString('o')
$report = foreach ($row in $approved) {
    if (-not $roleGroups.ContainsKey($row.Role) -or $roleGroups[$row.Role] -ne $row.ApprovedGroup) {
        throw "Check the approved role and group for $($row.SamAccountName)."
    }
    $user = $users | Where-Object SamAccountName -eq $row.SamAccountName
    $expectedEnabled = $true
    if ($row.ContractEnd) {
        $end = [datetime]::ParseExact($row.ContractEnd, 'yyyy-MM-dd', [cultureinfo]::InvariantCulture)
        $expectedEnabled = $ReviewDate.Date -le $end.Date
    }
    if ($row.Role -eq 'Former contractor' -and $expectedEnabled) {
        throw "The former contractor needs an end date before the review date."
    }
    $checks = [ordered]@{ Enabled = @($expectedEnabled, $user.Enabled) }
    foreach ($group in $groups) {
        $checks[$group] = @(($row.ApprovedGroup -eq $group), ($user.DistinguishedName -in $members[$group]))
    }
    foreach ($check in $checks.Keys) {
        $expected, $actual = $checks[$check]
        [pscustomobject]@{
            ObservedUTC = $runTime
            ReviewDate = $ReviewDate.ToString('yyyy-MM-dd')
            Account = $row.SamAccountName
            Role = $row.Role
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
