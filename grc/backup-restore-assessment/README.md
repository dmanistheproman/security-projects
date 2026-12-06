# Backup and restore control assessment

**Completed 7 December 2026 · GRC**

**Result: Pass for the sampled restore.** I restored three synthetic files from one local ZIP backup. All three matched their original paths, sizes and SHA-256 hashes. I also opened the recovered Finance ledger and confirmed the transaction the requester needed. [Findings summary](findings-summary.md)

## Risk and control design

Finance could receive a ledger with the expected filename and size but a changed transaction amount. I assessed whether control BR-01 would detect that error. The operator records each file’s path and hash before backup, restores the archive to an empty folder and compares the two inventories. The paths reveal missing or extra files, and the hashes reveal changed contents. I judged the design adequate for this file-level restore. The lab service owner is responsible for tracking any exception through correction and retest. [Control BR-01](control.md)

## What I tested

| Test | Observed result | Evidence |
| --- | --- | --- |
| Identify the backup | The ZIP’s SHA-256 hash matched the value recorded when the backup finished. | [Backup job](evidence/restore-control-b7fcb35a55894ce0bb1b69904047111f/backup-job.csv) |
| Recover the files | PowerShell extracted the ZIP into an empty folder. The restored inventory contained the Finance ledger, readme and settings file. | [Restored inventory](evidence/restore-control-b7fcb35a55894ce0bb1b69904047111f/restored-manifest.csv) |
| Compare the full inventory | All three paths, sizes and hashes matched the pre-backup inventory. The comparison returned zero differences. | [Source inventory](evidence/restore-control-b7fcb35a55894ce0bb1b69904047111f/source-manifest.csv) · [Comparison result](evidence/restore-control-b7fcb35a55894ce0bb1b69904047111f/comparison.json) |
| Check the requested record | I opened the restored ledger and confirmed transaction `DEMO-001`, requester `lab.finance.001` and amount `42`. | [Recorded spot check](workpaper.md) |

This test covered one archive on one Windows host. Assessing monthly performance would require evidence from additional runs. Assessing recovery after loss of the host would require a restore on another machine. [Test workpaper](workpaper.md)

<details>
<summary>PowerShell walkthrough for repeating the assessment</summary>

## 1. Set the assessment scope

1. Use Windows PowerShell 5.1 or PowerShell 7 on your host. All working files go in a new folder under your temporary directory. No VM, cloud account, admin rights, or backup product is required.
2. Read the [one-page control](control.md). Adopt it for this exercise or adjust the owner, frequency, and criteria before testing. Record the chosen version in a new `workpaper.md` next to this guide.
3. Start the workpaper with the following fields. For **Design conclusion**, decide whether the written procedure could detect missing, extra, or changed files and says who follows up. Explain what in the control supports your judgement. Leave the operating result pending.

| Workpaper field | Entry to complete |
| --- | --- |
| Control / version / owner | |
| Tester / reviewer / test date | Identify any simulated roles |
| Objective and criteria | Cite the control paragraph or table row |
| Population and sample | Local synthetic dataset, one archive, one restore |
| Design assessment | Adequate, gap, or inconclusive, with rationale |
| Steps performed and evidence references | Fill during the run |
| Operating test result | Pass, fail, or inconclusive, with actual counts |
| Limitations and follow-up | Sample size, exclusions, open finding or retest |

## 2. Create a small dataset

Jia Ho (`lab.finance.001`) is the fictional Finance requester for a ledger restore. Record her logon in the sample so you can verify the restored ledger belongs to the same request. You perform the backup and restore on the host under your own account.

Open one PowerShell window. Run the blocks in order in that same session. Each new run gets its own directory so that retests preserve prior evidence.

```powershell
$ErrorActionPreference = 'Stop'
$runId = 'restore-control-' + [guid]::NewGuid().ToString('N')
$runRoot = Join-Path $env:TEMP $runId
$source = Join-Path $runRoot 'source'
$restored = Join-Path $runRoot 'restored'
$evidence = Join-Path $runRoot 'evidence'
$archive = Join-Path $runRoot 'backup.zip'
New-Item -ItemType Directory -Path $source,$restored,$evidence | Out-Null
New-Item -ItemType Directory -Path (Join-Path $source 'finance') | Out-Null
'Mock restore test for BR-01' | Set-Content (Join-Path $source 'readme.txt')
'{"department":"Finance","synthetic":true}' | Set-Content (Join-Path $source 'settings.json')
'id,requested_by,amount','DEMO-001,lab.finance.001,42' | Set-Content (Join-Path $source 'finance\ledger.csv')
Get-ChildItem -LiteralPath $source -Recurse -File | Select-Object FullName,Length
```

Confirm you can see three files, including `finance\ledger.csv`. The nested file checks that the restore preserves folder structure. Keep the source fixed through the backup.

## 3. Freeze the source manifest and create the backup

1. Define the manifest function. Relative paths let you compare the two different directories. A SHA-256 hash lets you check file contents even if the names and sizes match.

```powershell
function Get-LabManifest {
    param([string]$Root)
    $files = Get-ChildItem -LiteralPath $Root -Recurse -File -Force
    foreach ($file in ($files | Sort-Object FullName)) {
        [pscustomobject]@{
            RelativePath = $file.FullName.Substring($Root.Length + 1)
            Bytes = $file.Length
            SHA256 = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
        }
    }
}

$baseline = @(Get-LabManifest -Root $source)
if ($baseline.Count -ne 3) { throw 'Expected three source files. Check the dataset.' }
$sourceManifest = Join-Path $evidence 'source-manifest.csv'
$baseline | Export-Csv $sourceManifest -NoTypeInformation
```

2. Create a ZIP of the source folder's contents. Save the archive identifier, hash, start time, and completion time. This is the backup job record.

```powershell
$backupStart = [datetime]::UtcNow
Compress-Archive -Path (Join-Path $source '*') -DestinationPath $archive
$archiveHash = (Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash
[pscustomobject]@{
    RunId = $runId
    Archive = 'backup.zip'
    SHA256 = $archiveHash
    StartedUTC = $backupStart.ToString('o')
    FinishedUTC = [datetime]::UtcNow.ToString('o')
} | Export-Csv (Join-Path $evidence 'backup-job.csv') -NoTypeInformation
```

## 4. Restore from the archive

1. Confirm the target is empty and check the archive against the saved job record. Extract the ZIP to `restored` and record the restore times. The separate target preserves the original files.
2. If extraction fails, stop here. Record the exact error, timestamp, and failed criterion in the workpaper. If a fix is needed, run a new sample and keep the original failure.

```powershell
if (@(Get-ChildItem -LiteralPath $restored -Force).Count) { throw 'Restore target must be empty.' }
$job = Import-Csv (Join-Path $evidence 'backup-job.csv')
if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $job.SHA256) {
    throw 'Archive hash differs from the job record.'
}
$restoreStart = [datetime]::UtcNow
Expand-Archive -LiteralPath $archive -DestinationPath $restored
$restoreEnd = [datetime]::UtcNow
$restoreManifest = Join-Path $evidence 'restored-manifest.csv'
$actual = @(Get-LabManifest -Root $restored)
if ($actual.Count) {
    $actual | Export-Csv $restoreManifest -NoTypeInformation
} else {
    (Get-Content -LiteralPath $sourceManifest -TotalCount 1) | Set-Content $restoreManifest
}
```

## 5. Verify the restore and retain the evidence

Reload both CSVs. Compare the entire set of relative paths, sizes, and hashes. For `Compare-Object`, `<=` identifies rows found only in the source manifest and `=>` identifies rows found only in the restored manifest. A changed file has a row on each side.

```powershell
$expectedRows = @(Import-Csv -LiteralPath $sourceManifest)
$restoredRows = @(Import-Csv -LiteralPath $restoreManifest)
$differences = @(Compare-Object -ReferenceObject $expectedRows -DifferenceObject $restoredRows -Property RelativePath,Bytes,SHA256)
$result = if ($expectedRows.Count -eq 3 -and $restoredRows.Count -eq 3 -and $differences.Count -eq 0) { 'Pass' } else { 'Fail' }
$comparison = [pscustomobject]@{
    RunId = $runId
    RestoreStartUTC = $restoreStart.ToString('o')
    RestoreEndUTC = $restoreEnd.ToString('o')
    SourceFiles = $expectedRows.Count
    RestoredFiles = $restoredRows.Count
    DifferenceRows = $differences.Count
    Differences = $differences
    Result = $result
}
$comparison | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $evidence 'comparison.json')
$comparison | Select-Object RunId,SourceFiles,RestoredFiles,DifferenceRows,Result
```

1. Open `comparison.json` and inspect both manifests. A pass needs three source files, three restored files, and zero differences. A file-count match alone cannot establish integrity.
2. Open `finance\ledger.csv` in the restored directory and confirm `DEMO-001` lists `lab.finance.001` and an amount of `42`. Record this as a spot check alongside the full comparison.
3. In File Explorer, open the path printed by the command below. Copy its four evidence files to a new `evidence/<run-id>/` directory inside this project. Keep the synthetic ZIP with your local run if you want to rerun the extraction. In the workpaper, record the run ID, times, archive hash, counts, conclusion, and links to those four files.

```powershell
$evidence
Get-ChildItem -LiteralPath $evidence | Select-Object Name,Length
```

## 6. Write a one-page findings summary

Create `findings-summary.md` alongside the workpaper. Use these prompts to write up your own run.

| Section | What to record |
| --- | --- |
| Scope | Identify BR-01, the test date, the run ID, and the one archive sampled. |
| Design | Give your judgement and the criterion or procedure supporting it. |
| Operating result | Record the actual outcome of extraction and comparison. Link to the workpaper and comparison file. |
| Finding and action | For each real gap, record the expected criterion, evidence, consequence, action, owner, due date and retest status. If every criterion passed, record that no exception was observed in this sample. |
| Assurance boundary | Limit the conclusion to this restore of three synthetic files on one host. Monthly operation, site recovery, and resilience to disk loss require separate evidence. |

The portfolio entry is complete when the one-page control, workpaper, four evidence files, and summary agree on the criteria and the observed result. The assessment approach adapts NIST's guidance on examining control design and testing operation. [NIST SP 800-53A Rev. 5](https://csrc.nist.gov/pubs/sp/800/53/a/r5/final) · [Microsoft Get-FileHash reference](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/get-filehash)

</details>
