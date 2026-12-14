# Account deletion rollout

Status updated 14 December 2026: enabled on production; QA live cleanup and clean
registration were verified as detailed in production-launch-readiness.md. Backup
recovery remains a separate gate; see backup-recovery.md for the completed local
rehearsal and remaining operational requirements.

## Paid Premium time and user communication

The confirmation refreshes `/accounts/status` before showing a paid-through date.
Only active Premium with a valid future `expiresAt` and no pending subscription
sync displays that date, formatted by the app's selected locale. Missing,
expired, inactive or unverified dates direct the user to Google Play instead.
A failed refresh prevents the deletion confirmation from using cached state.

The user can keep the account, open Google Play to cancel renewal, or explicitly
continue deletion. Opening Google Play does not submit deletion or cancel a
subscription on the user's behalf. Cancelling renewal preserves the store's
verified entitlement until expiry; the API continues to enforce that expiry.
Accepted deletion closes linked sessions immediately, including when some paid
time remains. It neither cancels renewal nor requests a refund. The warning also
states that deleted data cannot be recovered; restoring any still-valid purchase
requires separate verification and is not promised to recover deleted data.
QA recreation after provider cleanup was verified on 14 December. This does not
establish that historical backups are safe to restore or that every provider was
queried independently; the recorded evidence distinguishes these limits.

These warnings and actions are translated into all 25 app languages. Confirmation
content and buttons scroll together; the two non-destructive actions share a row
when their words fit, otherwise stack without reducing text size. The final
deletion action uses its own full-width row. Public deletion help
and generated legal contact links use `aiscamshield@gmail.com`.

## Configuration

The API defaults to `ACCOUNT_DELETION_ENABLED=false`. Keep this value until the
Firebase Admin credential and RevenueCat deletion permission have been verified.
The existing public mobile Firebase configuration cannot delete server users.

Create a dedicated Firebase service account with only the required Authentication
user deletion permissions. Upload its JSON to the API's Render **Secret Files** as
`firebase-admin.json`; never send it in chat, commit it or package it with Flutter.
Set `GOOGLE_APPLICATION_CREDENTIALS=/etc/secrets/firebase-admin.json` and retain the
correct `FIREBASE_AUTH_PROJECT_ID`. The existing private RevenueCat V1 key must
authorize deleting customers. Then set `ACCOUNT_DELETION_ENABLED=true` and deploy
the reviewed backend. Status reports `deletionAvailable=false` if configuration is
disabled or unavailable; this does not validate live provider permissions.

## Behavior and recovery

`POST /accounts/delete` requires the linked installation session, explicit
confirmation and a Google Firebase ID token authenticated within five minutes.
An analysis still processing blocks the request. Acceptance creates a durable job
and revokes all linked installation sessions in one database transaction.
Acceptance is not completion and does not cancel Google Play subscriptions.

The worker deletes the account and linked installation RevenueCat identifiers,
then the Firebase Authentication user, then live app records. Missing external
users are treated idempotently. Provider failures retain the job and retry after
five minutes; work resumes after restart. Leases prevent overlapping job claims.
Only sanitized retry codes are persisted and logged.

A free Render API can sleep, delaying background work indefinitely until it wakes.
Use an always-running instance or a separately supervised worker before promising
a completion deadline. Monitor job age and failures through authenticated operator
access; never expose the job table or provider secrets publicly.

## Required acceptance checks before Play publication

1. Review and deploy backend migration and the external request page. Confirm
   `https://jamdesigns.github.io/AI-Scam-Shield/delete-account.html` is available.
   Put that URL in the Play account deletion declaration.
2. Test using a disposable Google account and synthetic history on two phones.
   Confirm cancellation preserves data, stale/foreign identities are rejected,
   both sessions are revoked, providers and live data disappear, and unrelated
   accounts remain intact. Do not use the owner's real Premium account.
3. Interrupt a provider step and restart the API. Confirm the persisted job
   completes on retry. Check the app starts a fresh anonymous installation and
   clears the previous account's local statistics and history.
4. Define and document backup retention, support-request response times, provider
   content retention and any mandatory billing retention. Historical database
   backups are **not** erased by the live-data worker. Maintain a restricted
   deletion ledger and reapply deletions after a restore before serving traffic;
   the independent production ledger remains to be configured. A guarded local
   replay tool and a real PostgreSQL dump/restore rehearsal now pass; see
   backup-recovery.md. This is not a production failover drill.
5. Review the privacy policy for the deployed Google identity and deletion flow.
   The external help page has 25 localized sections; its detailed operational
   scope is currently English. Native-language review is still required.
6. Build a new signed Android bundle with version code 10 or higher, test through
   Google Play with its app-signing certificate registered in Firebase, and
   validate test purchases/restoration separately. Keep version 9 in draft.

Web requests use the published support email and require ownership verification;
the page does not delete an account merely by opening an email link. Record and
handle these requests through the same verified cleanup process.

## Backup configuration observed on 14 December 2026

Read-only inspection of Neon project `dark-queen-81508722`, branch
`br-aged-rain-abetqq9l` (`production`), under **Backup & Restore**, showed:

- **6 hour history window** for point-in-time recovery.
- **No snapshots, no schedule set**.
- No restore, snapshot creation, retention-setting change or paid upgrade was made.

This establishes the configured recovery window of this branch, not a guarantee
that every physical/provider copy is erased within six hours. It does not cover
local SQL exports, other branches, logs, Firebase, RevenueCat, Google Play or AI
providers. Those stores must be inventoried separately. The live deletion worker
does not purge historical recovery data.

Operational rule for a future restore: keep public API traffic and background
workers stopped while restoring and validating. Do not reconnect production to
historical data until deletions accepted after the chosen restore point have
been reapplied and verified. Do not assume Firebase's missing identity prevents
old app history from being exposed through a restored session. If the set of
affected deletions cannot be established reliably, that historical restore must
not be used to serve users. Maintain the deletion ledger outside the database
being restored, with restricted access and a defined retention period. That
ledger and a restoration drill are still pending; this document does not claim
they are implemented.

Recheck the window and inventory whenever the Neon plan, branches, snapshot
schedule or export process changes. Do not promise a maximum deletion deadline
based on the current Free hosting worker or this console observation alone.
