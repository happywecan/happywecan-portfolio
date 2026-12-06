# AGY handoff: new GCP deployment configuration

Date: 2026-12-06

Codex will delegate a bounded local code task to AGY using a scratch copy containing only deployment files. AGY must not read `.env`, credentials, Vault notes, resume files, unrelated source, or account data. It must not call cloud APIs, push, publish, or deploy.

## Objective

Prepare a reviewable draft that makes the existing VM deployment configuration target the new GCP project `angelo-portfolio-2026-1206` instead of the old project. Keep user-facing hostnames unchanged until DNS cutover. Avoid embedding secrets. Preserve the current production architecture unless a configuration value must be parameterized.

## Acceptance criteria

- No reference to old project ID or old Workload Identity provider remains in the draft deployment files.
- New project, registry region, VM name/zone and identity values are explicit or parameterized consistently.
- No command requires a plaintext service-account key.
- No deployment or account mutation is performed by AGY.
- AGY reports modified files, assumptions, and a static validation result; Codex reviews the draft before applying it to the real repository.

## Status

AGY completed a local draft in `output/agy-gcp-rebuild` after an initial headless permission denial. It used only file-view and file-edit tools on the scoped copies. Codex reviewed the exact diffs and applied the four intended changes to the real repository; `docs/nginx-vm.conf` was reviewed and left unchanged.

Verification: Docker Compose `config --quiet` passed, three YAML files parsed, `bash -n scripts/deploy-vm-pull.sh` passed, and `git diff --check` found no patch whitespace errors. A scan of the four changed deployment files found no old project ID, old project number, old registry region, old VM name, or old deploy service account. `actionlint` is not installed, so the GitHub workflow has not been validated by that tool.

Remaining setup: create Artifact Registry repository and VM; create WIF provider and deploy service account; set `GCP_WORKLOAD_IDENTITY_PROVIDER` and `GCP_DEPLOY_SERVICE_ACCOUNT` GitHub variables; confirm production database and upload sources. The manual deployment workflow must not run before these exist. Do not re-enable automatic push deployment until a manual deployment passes.

## 2026-12-06 follow-up: split deployment review

Codex supplied AGY with a new scratch workspace containing only six non-secret deployment files. The assignment prohibited terminal commands, cloud/network access, Git, parent directories, and `.env` inspection. AGY initially could not locate the files because it had no listing tool; Codex supplied the exact relative paths, then AGY completed the review.

AGY changed `scripts/deploy-vm-pull.sh` in the scratch copy only to normalize CRLF to LF. Codex compared the copy with the real file and checked `.gitattributes`: `*.sh text eol=lf` already ensures LF on GitHub checkout, so this byte-only change was not applied. AGY identified a genuine rate-limiting issue: Nginx keyed requests by the Cloudflare proxy IP. In a bounded follow-up, AGY added the 15 official Cloudflare IPv4 ranges and `real_ip_header CF-Connecting-IP` to the scratch Nginx config. Codex reviewed the exact diff and applied only that change to `docs/nginx-vm.conf`.

AGY also flagged untested runtime risks: the current health check does not verify Nginx routing, the production `.env` and Atlas connection are prerequisites, and e2-micro RAM remains unproven. Codex separately confirmed the backend Dockerfile installs `curl` and the Spring config reads `MONGODB_URI`, `CORS_ORIGINS`, upload, and mail variables. The API image and VM deployment have not been run yet. Do not represent these runtime risks as resolved by AGY's static review.

## 2026-12-06 follow-up: production environment installer

AGY received only an empty `scripts/install-production-env.ps1` stub in a separate scratch workspace. The task was to draft a PowerShell helper that validates a manually prepared, Git-ignored production env file and copies it to the new VM through IAP. AGY was prohibited from reading actual `.env` files, using terminal/network/cloud tools, or deploying. Its first draft exposed a temporary upload file directly under `/tmp`; Codex requested a private `0700` staging directory, and AGY revised the draft. Codex inspected the full script, applied it to the real repository, replaced recursive temporary-directory cleanup with deletion of the named file plus `rmdir`, and added checks for a 32-byte JWT secret and explicit production database name. PowerShell syntax parsing passed. No production env file has been created or uploaded, and the helper has not been run against the VM.
