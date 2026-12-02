# tf-ecs-skill-test-01

The deployment configuration targets Terraform 0.12.31 and HCS Provider 2.4.29. For deployment, use your approved Terraform 0.12.31 and unpack the matching HCS Provider ZIP from the Skill bundle into a local plugin directory. Initialize with `terraform init -plugin-dir=<plugin-directory>` and review the plan in the target HCS environment.

Offline validation uses the bundled Terraform 1.17.1. The validator adapts the Terraform and Provider declarations in a temporary copy. The generated test uses the local HCS mock provider and `command = plan`. The lock file and mock test support this verification workflow.

## Resources

- `ecs` (`hcs_ecs_compute_instance`)

## Verification

Run from this project directory with the package that generated it. The packaged executable locates its package root automatically.

Linux:

```sh
<package-root>/bin/<platform>/hcs-tf validate --project . --out ./runs --json
```

Windows PowerShell:

```powershell
<package-root>\bin\<platform>\hcs-tf.exe validate --project . --out ./runs --json
```

Mock plan success does not prove tenant permissions, quotas, available zones, image availability, or deployability. Review service limits and replace planned business inputs before a separately authorized real deployment.
