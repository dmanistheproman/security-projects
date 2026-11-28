# Security Projects

I use this repository to document hands-on cybersecurity labs and how I test the controls I build. Each write-up covers the risk, the setup, what I observed, and what the evidence does and does not prove.

## Projects

### Active Directory IAM: Joiner, Mover, Leaver

**Status: Planned** · **Folder:** `iam/`

This VMware lab will use a Windows Server domain controller, a Windows client, and fictional user accounts to test how access changes when someone joins, transfers, or leaves. The main question: **After a transfer, can the employee still read their old team’s files?**

The test will compare access to both teams’ file shares before and after the role change, then compare the results with Windows audit events. The write-up will distinguish expected outcomes from observed results.

## Lab scope

All exercises use isolated lab environments and synthetic data. Only reviewed screenshots and written evidence summaries belong in this repository.
