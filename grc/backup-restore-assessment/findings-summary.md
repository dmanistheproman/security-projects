# Backup and restore assessment findings

**BR-01 passed the sampled restore on 7 December 2026.** All three synthetic files were recovered from one local ZIP. Their paths, sizes and SHA-256 hashes matched the baseline, and the restored Finance ledger showed the expected transaction amount of 42 for requester `lab.finance.001`. [Comparison result](evidence/restore-control-b7fcb35a55894ce0bb1b69904047111f/comparison.json)

**Control design.** The procedure addresses the risk of an apparently successful backup containing missing or altered files. It requires extraction to an empty folder, comparison against a pre-backup inventory, and an owner to track exceptions through retest. [BR-01 v1](control.md)

**Finding and follow-up.** No exception was observed in run `restore-control-b7fcb35a55894ce0bb1b69904047111f`. Evidence from additional months or a separate recovery host would be needed to assess recurring operation or recovery after host loss. [Workpaper and evidence](workpaper.md)
