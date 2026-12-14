# Backup and recovery status — 14 December 2026

## Verified inventory

Read-only Neon inspection found one branch, `production`, in project
`dark-queen-81508722`. Backup & Restore reports a six-hour history window and no
snapshots or schedule. This is the branch's recovery configuration, not a
physical-erasure guarantee for every provider copy. No Neon settings changed.

Two existing local PostgreSQL custom archives were found in the named project
backup directories (this was not a whole-machine search):

| Archive | Size | State |
| --- | ---: | --- |
| `production-backups/neon-before-v3-20261122-233232-4a1311b1.dump` | 7,243 bytes | Existing SHA-256 sidecar verified; no complete independent deletion ledger |
| `delivery-20261122/db-backups/aiss-before-accounts-20261122-102328.dump` | 96,977 bytes | SHA-256 inventoried; no existing checksum sidecar or complete independent deletion ledger |

Both paths are under `C:/laragon/www/AI Scam Shield docs`. No archive contents
were exported or restored and neither original was removed, moved or rewritten.
Hashes remained unchanged. The custom archive format does not provide application
encryption; whole-drive encryption was not checked.

Both files initially inherited broad local-group allow rules (Users and
Authenticated Users). An initial permission change protected inheritance on the
first archive and retained owner access, but broad allow rules remain on both.
Automatic approval review rejected the final ACL restriction because it requires
specific owner authorization for the two files and authorized recipients. No
workaround was attempted. Final permission hardening is **not complete**.
Original descriptors and current status are stored only under ignored
`local-validation/outputs/backup-acl-rollback-20261214.private.json` and
`backup-acl-status-20261214.json`. Do not commit those private records.

Do not use either November archive to reopen public traffic: accepted deletions
since capture cannot currently be proven complete from an independent ledger.

## Guarded recovery tool

`api/tools/restore-quarantine.mjs` is an operator-only tool, not an API endpoint
or automatic startup hook. It defaults to a transaction rolled back after
inspection. Applying cleanup requires `--apply-quarantine`, an explicitly named
loopback PostgreSQL database prefixed `shield_restore_rehearsal_`, and a separate
`RECOVERY_DATABASE_URL`. It deliberately never falls back to `DATABASE_URL`.

The operator supplies the backup path, a separate deletion-ledger export and its
independently recorded SHA-256, plus the instant application writes were stopped.
The ledger must bind the backup digest and declare coverage from before capture
through the write-freeze point. Include accepted requests still pending provider
cleanup, not just completed deletions. Missing or incomplete evidence blocks the
tool. Timestamps, identifiers and hashes are validated before connecting.

The JSON `complete` field is an operator attestation, **not an automatic proof of
ledger completeness**. SHA-256 detects changes; it does not authenticate an
untrusted export. Keep the export, provenance and expected digest independently
restricted. The tool does not verify that the operator actually froze traffic or
restored this exact archive into the target; those remain runbook checkpoints.

Applying the plan within an isolated restored database:

1. Verifies the actual database name and locks affected tables.
2. Revokes every restored installation token and active-phone association.
3. Removes restored accounts/devices named in accepted deletions, including
   their scan events, operations, media jobs, quota and subscription rows.
4. Verifies no target accounts/devices or valid session hashes remain.
5. Commits atomically, or rolls back all changes on failure.

Output contains counts, not account identifiers, message text or credentials.
It always reports `publicTrafficAllowed: false` and does not contact Firebase,
RevenueCat or AI providers. Surviving asynchronous jobs and cached entitlements
still require operator reconciliation before any production cutover. The local
host/name restriction must not be widened simply to run against production.

CLI inputs, from the `api` directory (use a private environment for the URL):

```powershell
node tools/restore-quarantine.mjs --backup <archive-path> --ledger <independent-ledger-path> --ledger-sha256 <trusted-sha256> --write-stopped-at <UTC-ISO-timestamp>
```

Ledger shape (synthetic identifiers only; never commit a real ledger):

```json
{
  "version": 1,
  "source": "external_deletion_ledger",
  "complete": true,
  "backupSha256": "<64 lowercase hex characters>",
  "backupCreatedAt": "2026-12-14T10:00:00Z",
  "coveredFrom": "2026-12-14T09:00:00Z",
  "coveredThrough": "2026-12-14T12:00:00Z",
  "sealedAt": "2026-12-14T12:01:00Z",
  "deletions": [{
    "accountId": "00000000-0000-4000-8000-000000000001",
    "deviceIds": ["00000000-0000-4000-8000-000000000002"],
    "acceptedAt": "2026-12-14T11:00:00Z"
  }]
}
```

## Completed local rehearsal

A fresh PostgreSQL 18 container used loopback-only networking, the existing
local vendor image and synthetic data. The real application migrations created
the source schema; `pg_dump` produced a custom archive and `pg_restore` loaded a
second disposable database. No existing Docker database or production service
was touched. The container was stopped and automatically removed after testing.

Verified dry-run non-mutation; full rollback when a restrictive foreign key
deliberately blocked deletion; deletion replay; cascading quotas/subscriptions;
preservation of the unrelated account/history; revocation of all three restored
sessions (including anonymous); and an idempotent second cleanup. The report is
ignored `local-validation/outputs/backup-rehearsal-20261214.json`.

Twelve preflight tests and fifteen existing deletion/provider tests passed;
API type checking passed. This proves the guarded procedure on synthetic data,
not recovery of Neon storage, production provider cleanup or automatic backups.

## Remaining production gates

- Old-archive ACL hardening is deferred by the owner, who is the sole Windows
  user. Decide archive retention and
  secure disposition. Neither restricting permissions nor `.gitignore` encrypts
  or deletes them. Preserve originals until owner authorization is explicit.
- Firestore `(default)` was created on 14 December in `europe-southwest1` (Madrid),
  Standard edition, in the existing Firebase Spark project. Console still shows
  USD 0/month. Published client rules deny every read/write. Scheduled backups
  and paid features were not enabled. The existing Firebase Admin SDK service
  account already has `roles/firebase.sdkAdminServiceAgent`, which includes
  Firestore data operations; no IAM bindings or credentials were changed.
- Define retention for the ledger, archives, provider logs and other stores;
  align disclosures in all languages with the actual configuration.
- Reconcile pending work and provider entitlements in isolation, validate the
  chosen recovery point and approve cutover before serving users. If complete
  deletion evidence is unavailable, keep historical data quarantined.

There is no scheduled off-site export or approved production restoration at this
stage. The independent database is active. Render deployment `dep-dcg459a6fa4c73annip0`
(commit `b8bab1c6c765781fd6ff9d31725eecf2379d8176`) went live on 14 December at
20:26 Madrid with `DELETION_LEDGER_REQUIRED=true`. Firestore shows the server-written
`recovery_ledger_control/baseline`, schema 1, with both `startedAt` and `lastProbeAt`
at 20:26:11 UTC+1. This verifies server authentication and read/write access without
deleting a customer account. Database creation alone was not treated as runtime
verification; the separate server-written baseline is the evidence.

## Independent ledger implementation

`DELETION_LEDGER_REQUIRED=true` enables the optional Firestore adapter; the default
is false for compatibility until deployment is verified. It reuses the existing
server-only Firebase Admin app and secret file. It creates a server-timestamped
baseline once and probes access without customer data. A temporary initialization
failure is retried when jobs run; it never falls back to destructive cleanup
without the ledger. Missing structural configuration pauses deletion acceptance
and cleanup while the rest of the API remains available.

Every leased deletion job must acknowledge a Firestore record **before each
RevenueCat/Firebase/app-data removal step**. Fields are limited to schema version,
app account UUID, linked installation UUIDs, original acceptance timestamp and
technical processing timestamps. It contains no emails, names, message content,
Firebase subjects, passwords, bearer tokens or provider keys. Failure retains the
SQL job with a sanitized retry code and a five-minute retry delay.

The original accepted request is first persisted in the existing SQL outbox;
its independent copy is asynchronous. A SQL failure before that copy arrives
must not be treated as a complete external ledger. No historical restore may
be reopened on the assumption that an empty Firestore collection proves no
deletions occurred. Render Free sleeping can delay publishing pending jobs;
the cloud ledger itself does not depend on the owner's computer staying on.

Before final SQL COMMIT, `cleanupPreparedAt` is acknowledged externally. This is
not proof that COMMIT succeeded. An hourly, bounded retention sweep selects at
most 100 records prepared at least 30 days earlier and only removes those whose
accounts are absent from the current primary DB. An unavailable primary retains
records. A Firestore update-version precondition prevents removal if a retry has
changed a selected record. Pending records without a prepared timestamp are
retained. Startup catches up after sleep; 30 days is an eligibility threshold,
not a guaranteed maximum deletion deadline. No paid Firestore TTL was enabled.

The recovery disclosure is generated in all 25 languages, dated 14 December.
The next Android candidate must bundle it with a new version code before public
release; the already uploaded bundle 15 contains the earlier privacy document.

## Exporting authoritative recovery evidence

`api/tools/export-deletion-ledger.mjs` requires explicit private credentials,
`RECOVERY_SOURCE_DATABASE_URL`, the backup, its capture time, the write-freeze
time and `--confirm-quiescent`. Stop public traffic **and all workers first**.
The tool reads the external baseline, rejects pre-baseline/over-30-day backups,
locks primary acceptance/cleanup tables and refuses any pending or marked
deletions. Only then does it read the independent records and write a new private
version-2 evidence file, bound to the backup SHA-256. It prints a digest/count,
not user identifiers or connection details. It never replaces an existing file.

This procedure requires the authoritative primary to remain readable. If it is
lost with unmirrored outbox work, completeness cannot be attested and historical
data stays quarantined. No claim is made of zero-loss regional disaster recovery.
Version-2 recovery validation also rejects any archive predating the external
baseline, regardless of whether a caller supplies a matching checksum. The
November copies cannot become covered retroactively by this new ledger.

References: [Firestore quotas](https://firebase.google.com/docs/firestore/quotas),
[server IAM versus client rules](https://firebase.google.com/docs/firestore/security/rules-conditions),
[existing Admin SDK role](https://docs.cloud.google.com/iam/docs/roles-permissions/firebase#firebase.sdkAdminServiceAgent).
