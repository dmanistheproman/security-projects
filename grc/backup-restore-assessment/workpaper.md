# BR-01 restore test workpaper

| Assessment field | Record |
| --- | --- |
| Control and objective | BR-01 v1. Recover the selected files into an empty folder and verify their integrity against the pre-backup baseline. [Control procedure and success criteria](control.md) |
| Roles and date | Donovan Ho performed the backup, restore and self-review on 7 December 2026 (Singapore time). Lab service owner and backup operator were simulated roles in this solo exercise. |
| Population and sample | One local ZIP archive containing three synthetic files. The sample covered all three files in that archive. |
| Run ID | `restore-control-b7fcb35a55894ce0bb1b69904047111f` |

## Design assessment

**Adequate for the sample restore objective.** Comparing the full list of relative paths in both directions detects missing and extra files. Checking each restored file against its saved SHA-256 hash detects changes even if the name and size still match. BR-01 assigns follow-up to the lab service owner and requires a documented action and retest for exceptions.

## Operating test

| Step | Observed evidence |
| --- | --- |
| Establish the baseline | Recorded relative paths, sizes and hashes for `finance\ledger.csv`, `readme.txt` and `settings.json` before backup. [Source manifest](evidence/restore-control-b7fcb35a55894ce0bb1b69904047111f/source-manifest.csv) |
| Identify and verify the archive | The backup job ran from 02:09:59.255 to 02:09:59.652 Singapore time. The SHA-256 hash of `backup.zip` matched the job record: `62620DCDE3186E8ACA55426E47E654BDD23F17172921FFB7C06805279E854033`. [Backup job record](evidence/restore-control-b7fcb35a55894ce0bb1b69904047111f/backup-job.csv) |
| Restore and compare | Extracted the ZIP into the empty restore folder from 02:10:56.340 to 02:10:56.458 Singapore time. All three paths, byte counts and hashes matched. [Restored manifest](evidence/restore-control-b7fcb35a55894ce0bb1b69904047111f/restored-manifest.csv) · [Comparison result](evidence/restore-control-b7fcb35a55894ce0bb1b69904047111f/comparison.json) |
| Spot-check the ledger | Opened the restored CSV and confirmed transaction `DEMO-001`, requester `lab.finance.001` and amount `42`. |

**Result — Pass.** Three source files, three restored files and zero differences. No exception required follow-up. The job and comparison files retain the original timestamps in UTC.

**Scope of assurance.** This evidence covers one restore on one host. Monthly performance, recovery after host loss and independent review were outside the sample.
