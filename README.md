# Security Projects

I use this repository to document hands-on cybersecurity labs. Each write-up shows the control I built, how I tested it, and the evidence I collected in an isolated lab with synthetic data. I review screenshots before including them in the repository.

## Projects

| Project | Status | Control or test |
| --- | --- | --- |
| [Active Directory Joiner, Mover, Leaver](iam/active-directory-jml/README.md) | Completed | Department access through AD security groups, removal of old access after an internal transfer, and blocking a fresh sign-in after offboarding |
| [Active Directory Access Review and Remediation](iam/ad-access-review/README.md) | Planned · Mon–Tue · 3–4 hr | Review 25 generated employees across five departments, document exceptions, and verify manual remediation |
| [Keycloak SSO and Role-Based Access](iam/keycloak-sso-rbac/README.md) | Planned · Wed–Thu · 4–6 hr | Connect one app with OpenID Connect and test server-side approval for two user roles |
| [Backup and Restore Control Assessment](grc/backup-restore-assessment/README.md) | Planned · Fri · 3–4 hr | Assess the control design and verify one sample restore against a file manifest |

For the week of **30 November–4 December 2026**, the access review and restore assessment take priority if time is tight.

The [IAM lab setup guide](iam/IAM-Lab-Setup.md) covers the VMware, Active Directory, SMB, and audit policy setup.

**Using the generated employees?** Start with the [DC01 access-review walkthrough](iam/ad-access-review/README.md). The [VM transfer disc](iam/EmployeeLabs.iso) includes the corrected generator, the approved roster, and the review script. The JML walkthrough includes a practice run with a generated account. The Keycloak and restore labs reuse employee names on the host.
