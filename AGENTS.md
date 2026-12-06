# Project agent instructions

## Important operation records

For every important operation on this project, leave a durable, concise record in `docs/operations-log.md` or a linked task-specific runbook before finishing the task. Important operations include cloud account or project changes, billing changes, resource creation or deletion, deployments, DNS changes, data migrations or restores, production configuration changes, and credential rotation.

Record the date, purpose, affected environment or resource, actions taken, observed result, verification, and remaining work or rollback path. Distinguish completed actions from plans and failed attempts. Update the record as the work progresses so a later operator can resume safely.

Do not record passwords, tokens, private keys, `.env` contents, personal data unrelated to the operation, or full chat transcripts. Keep instructions and evidence in the repository; link to a task-specific runbook when detailed steps belong there.
