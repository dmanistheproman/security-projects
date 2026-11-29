# BR-01 · Sample restore control

**Proposed lab control** · Version 1 · Scope: the three synthetic files defined in the walkthrough.

| Element | Control design |
| --- | --- |
| Risk | A backup job can finish successfully while its archive is incomplete or its contents cannot be recovered. |
| Objective | Demonstrate that the operator can recover the selected dataset from a retained backup into an empty destination and verify each file against the source baseline. |
| Owner | Lab service owner. Schedules the test, reviews the workpaper, and tracks gaps to closure. |
| Operator | Lab backup operator. Creates the baseline, runs the backup and restore, and retains evidence. In this solo exercise, record who performed both roles. |
| Frequency | Proposed monthly restore test and after a material change to the backup process. This exercise samples one run. |
| Procedure | Freeze the source dataset, inventory its relative paths and SHA-256 hashes, create the ZIP, restore from that ZIP to a fresh folder, then compare the restored inventory with the saved baseline. |
| Success criteria | The archive opens, extraction succeeds, and all three expected relative paths and hashes match. Missing, extra, or changed files fail the integrity check. Incomplete evidence leaves the result inconclusive. |
| Evidence | Dated source and restore manifests, archive hash and job record, comparison result, operator conclusion, and reviewer/date. |
| Exception handling | Record the criterion affected, observed evidence, impact, action owner and due date. Preserve the original evidence and attach a separate retest before closing a finding. |
