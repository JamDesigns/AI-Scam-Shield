# Production launch readiness — updated 14 December 2026

## Verified progress on 14 December

- Account deletion: live Neon production query returned zero deletion jobs and zero accounts marked for deletion. Firebase Authentication search returned no QA account. After the owner signed in again, Firebase showed a new QA identity created on 14 December; Neon showed a new account created at 10:40:02 UTC, one linked device, zero scan operations/events and zero Premium devices. Historical pre-deletion UID was not recorded. RevenueCat cleanup is inferred from worker ordering and queue completion, not a separate provider query.
- Play Data Safety: completed all selected data-use questions, removed obsolete crash/diagnostic declarations (no crash/performance SDK in the app), and saved the final preview. Play confirmed the change is saved for the publishing overview; it has NOT been sent for review.
- Play privacy-policy URL: replaced the raw Markdown URL with the verified public HTML page at https://jamdesigns.github.io/AI-Scam-Shield/legal/privacy-policy.en.html, including its language selector. Play confirmed it is saved, not submitted.
- Reviewer access: owner entered the QA password directly in Play Console. The restricted-access declaration, English instructions and full-access attestation were saved successfully. Publishing overview lists the instructions under information used during review. Premium is verified in the mobile UI and server. No password was read or stored in this repository/chat. Google sign-in may independently request security verification on an unfamiliar device; successful owner sign-in does not guarantee its absence for reviewers.
- RevenueCat: signed in to the existing Scam Shield project, matched the recreated QA account through its Firebase identity and Neon account UUID, and granted `scam_shield_pro` for an unlimited duration without a purchase. Dashboard confirms an active granted entitlement and EUR 0 spent. Owner confirmed mobile Premium. Neon confirms a verified RevenueCat production entitlement and the active QA phone; provider expiry is 27 October 2226 for the Lifetime promotional product.
- Render: changed only `REVENUECAT_ENVIRONMENT` from `SANDBOX` to `PRODUCTION`; deploy `dep-dcft8qmgekts73eaj1n0` using existing main commit `94d123f` became live on 14 December at 12:35:45 Europe/Madrid. Sandbox store purchases no longer qualify for server Premium. No paid hosting upgrade or payment was made. QA restore/activation, server verification and saving reviewer credentials succeeded; unfamiliar-device Google sign-in remains unverified.
- Gemini billing: before the latest setup attempt on 14 December, project `scam-shield-mvp-e7cd5` had no linked billing account and the owner administered no billing accounts. The owner subsequently used AI Studio's billing setup but the bank app repeatedly failed during EUR 0 card verification. Setup is paused while the owner contacts the bank; a provisional billing account after that attempt has not been ruled out. Paid-service activation is not verified. Proposed initial setup: Prepay if offered, minimum USD 5/equivalent initial credits, automatic reload off, then review project-level spend cap. No spending authorization is recorded. Current Google documentation warns both prepaid balances and experimental project spend caps can overrun during approximately ten minutes of billing latency; neither is an absolute financial ceiling. Account creation, legal acceptance and payment are left to the owner.
- Release 15: Play's closed Alpha review page showed “Ya se puede publicar”, no errors, unchanged supported-device counts and no removed devices. Saved the release into Publishing overview. The overview subsequently reached nine unsent changes after the listing refresh. On the final check, Play explicitly reported that the changes can now be sent for review; no quick-check blockers were displayed. Nothing was submitted for review or publicly released. Managed publishing is OFF: review submission must be treated as potentially leading to automatic rollout after approval.
- Store listing: refreshed English and added Spanish (Spain) text plus 26 visually inspected screenshots (14 phone, 12 tablet). Saved both locale image sets and completed the listing review stage. Publishing overview explicitly shows nine unsent changes, including the new Spanish listing and English description/phone/tablet changes. Play confirmed the save and subsequently completed quick checks: “Tus cambios ya se pueden enviar a revisión”. No review submission or public rollout. See `docs/google-play-store-preparation.md`.
- Backup inspection: Neon production branch Backup & Restore explicitly shows a **6 hour history window**, **No snapshots, no schedule set** on 14 December. No backup settings were changed. This verifies the configured recovery window, not all provider-copy erasure periods. Restore safeguards and remaining ledger/inventory work are documented in `docs/account-deletion-operations.md`.

### Backup work completed and remaining

- Neon branch inventory: exactly one branch, production; six-hour recovery window,
  no snapshots or schedule. Two November local custom archives were inventoried;
  the existing checksum sidecar matched. Originals remain intact.
- Added operator-only `api/tools/restore-quarantine.mjs`: explicit local target,
  complete independent ledger and matching digests required; dry-run by default,
  atomic deletion replay and universal restored-session revocation when applied.
  It is not integrated into API startup or deployed to production.
- A real local PostgreSQL 18 dump/restore with synthetic data passed deletion
  replay, survivor preservation, universal session invalidation, rollback and
  idempotency. The disposable container was removed. Twenty-seven related tests
  and API type checking passed.
- Old-archive permission hardening is blocked by automatic approval review pending
  specific owner authorization. The first file's inheritance is protected, but
  broad local-group allow rules remain on both; content hashes are unchanged.
- Independent always-available production ledger, retention/disposition decisions
  and production recovery/cutover validation remain open. See backup-recovery.md.

### Data Safety saved configuration

Collection is encrypted in transit; Google OAuth account creation and the existing account-deletion URL are declared. Name, email and user IDs are optional, for functionality/account management (user IDs also support fraud prevention). Purchases are required, for functionality and analytics. Approximate location is required for analytics. Device/other IDs are required for functionality, analytics and fraud prevention. App interactions retain functionality/analytics. Submitted email, SMS/MMS, other messages, photos, video and voice/sound are optional; other user-generated text is required for the core text-scanning function. Submitted content is declared collected and shared for app functionality, accounting for analysis/translation providers. All selected data types are non-ephemeral; no advertising/marketing or personalization purpose was selected. No direct inbox-reading permission is implied by these categories.

Evidence: app/lib/core/analytics_service.dart; app/lib/features/scan/scan_service.dart; Android MainActivity.buildSharedContent; api/src/index.ts POST /scan; api/src/scan-operations.ts. Provider disclosures: [Firebase](https://firebase.google.com/docs/android/play-data-disclosure), [Analytics](https://support.google.com/analytics/answer/11582702), [RevenueCat](https://www.revenuecat.com/docs/platform-resources/google-platform-resources/google-plays-data-safety). Reassess sharing when deployed provider terms/configuration change; completing this form does not resolve the Gemini billing gate below.

Google Play has granted production access. This is not a public release: the
dashboard still reports Production inactive, with no production release/countries
configured. Android 3.4.2 (14) was accepted visually and functionally on the S22 by
the owner, including email authentication and the Google help link.

## First public release scope agreed with the owner

Release 15 was prepared locally. The new recovery-ledger privacy notice requires a fresh Android version code (16 or later) before public launch, using `app/tool/build_production.ps1`. Hide direct mailbox
connections for all providers pending their separate approvals. Keep the four
scan modes, original .eml import/share, email authentication and the permission
withdrawal help. Google account sign-in for Premium is independent and remains.
Do not promote bundle 14 to production: that bundle enables the experimental
Gmail mailbox connection. No OAuth permission or client registration is changed.

The public and bundled privacy policies now explicitly explain Google/Firebase
account identity and the existing deletion/subscription warnings in all 25 app
languages. Deletion evidence is recorded above; privacy wording alone is not
evidence of provider cleanup or backup expiry.

## Findings and closure conditions

| Area | Observed evidence | Remaining condition |
| --- | --- | --- |
| Production access | Play dashboard explicitly grants access | Create a reviewed production release only after the remaining gates pass |
| Account/data declaration | Corrected OAuth, deletion URL, categories and data purposes saved on 14 December | Send saved changes for review with the release once remaining gates pass; reassess provider sharing if deployment configuration changes |
| Reviewer access | Dedicated QA account with verified Premium and English instructions saved in Play Console on 14 December | Keep account and credentials valid for subsequent reviews; unfamiliar-device Google security verification is not independently validated |
| Account deletion | QA deletion and clean new registration verified on 14 December as recorded above | Preserve this behavior; isolated replay rehearsal passed, but Firestore ledger implementation and tests are complete; runtime activation and the server-written baseline were verified at 20:26 Madrid. Archive ACL tightening is deferred by the owner |
| Purchases | Render REVENUECAT_ENVIRONMENT=PRODUCTION deployed on 14 December; QA promotional entitlement granted | QA promotional production entitlement and reviewer phone activation verified; account for license-test purchases separately |
| Service execution | Render ANALYSIS_PROFILE=production; ALLOW_TEST_ADMIN=false; diagnostic commit 94d123f verified live on 13 December | Preserve these controls; no test-admin overrides for reviewers |
| Public help | Deletion page HTTP 200, app name and support address present | Six-hour Neon window verified; verify independent-ledger activation; old archives are inventoried and ACL tightening is deferred; do not imply that live deletion erases backups |
| Gemini data processing | API uses Gemini; external terms require paid-service configuration for EEA users and restrict audience to adults | Scam Shield MVP shows no linked billing account; AI Studio lists its Gemini key as Free tier (visible suffix matches the deployed key). Owner must enable paid-service billing before EEA launch |
| Target audience | Play target audience already selects 18+ | Keep adult targeting consistent in store copy and product; content rating is a separate classification |
| Hosting | Existing Render web service is Free | Account for cold starts and delayed deletion workers; no paid upgrade or completion deadline promised |
| Final store release | Production inactive; closed Alpha 15 and complete English/Spanish listings saved but unsent; trader-status banner visible | Decide production countries, complete trader declaration with owner, quick checks passed; resolve remaining provider/backup gates and build and validate the next Android bundle with the current privacy notices on S22 before production submission |

## Data disclosure working inventory

Include account name/email/user ID handled by Google/Firebase, purchase history
handled by RevenueCat, installation identifiers, approximate location derived by
SDKs, submitted messages/email/photos/video/audio, user-generated analysis text,
usage interactions. No app crash/performance SDK was found, so crash logs and
diagnostics were removed from the saved declaration. Server request logs are
distinct from app crash/performance SDK collection; reassess if instrumentation changes.
Do not claim submitted content is processed ephemerally if stored previews/results
or provider retention prevent that claim. Third-party transfer exemptions require
checking the actual processing arrangement, not just labelling vendors processors.

Mailbox OAuth tokens/consent are never part of server analytics or this inventory.
Disabling direct mailbox access does not remove collection of imported email.

## References

- https://support.google.com/googleplay/android-developer/answer/13327111
- https://support.google.com/googleplay/android-developer/answer/10787469
- https://firebase.google.com/docs/android/play-data-disclosure
- https://www.revenuecat.com/docs/platform-resources/google-platform-resources/google-plays-data-safety
- https://aistudio.google.com/docs/terms

This document records observed facts and outstanding gates, not a declaration
that the app is already ready for public release. Do not retain passwords or
provider credentials in this document or release evidence.

## Local release-15 validation

- 89 targeted Flutter tests passed, including all 25 locales at 320px with large text, hidden mailbox access, .eml availability and withdrawal help.
- Seven legal generation/routing tests passed; generated outputs match source.
- Signed 3.4.3 (15) AAB built; audit verified the existing upload certificate, unchanged Android permissions and protected configuration, bundled catalogs/privacy, native 16-KB alignment and 87 generated APK alignments.
- Artifact: ignored local-validation/outputs/AI-Scam-Shield-3.4.3-15-production.aab. No production submission or physical S22 acceptance of version 15 is claimed.


## Independent recovery ledger — 14 December

Firestore Standard `(default)` was created in `scam-shield-mvp-e7cd5`, Madrid (`europe-southwest1`), on Spark. Published rules deny all mobile/web reads and writes. Existing Firebase Admin service-account roles include Firestore access; no new IAM grant or credential was created. Render deployment `dep-dcg459a6fa4c73annip0` is live with `DELETION_LEDGER_REQUIRED=true`. Firestore baseline schema 1 records server-written `startedAt` and `lastProbeAt` on 14 December at 20:26:11 Madrid. No customer deletion was performed for this verification.

The API writes minimal deletion identifiers before destructive provider steps and refuses those steps if the ledger is unavailable. Removal eligibility begins after 30 days and also requires absence in the primary database. The isolated restore tool refuses backups preceding the independent baseline or unsupported/incomplete evidence. Export requires a reachable authoritative primary with no pending deletions and an explicit maintenance freeze; this is not a zero-loss disaster-recovery claim.

Validation: the full API suite passed (55 files, 663 tests); the final initialization-retry change passed 42 targeted tests and TypeScript build. Localised privacy notices regenerated and checked across all 25 languages. No new Android bundle containing this notice has been built or uploaded.
