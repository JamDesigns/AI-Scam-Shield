# Production launch readiness — 12 December 2026

Google Play has granted production access. This is not a public release: the
dashboard still reports Production inactive, with no production release/countries
configured. Android 3.4.2 (14) was accepted visually and functionally on the S22 by
the owner, including email authentication and the Google help link.

## First public release scope agreed with the owner

Prepare Android 3.4.3 (15) using `app/tool/build_production.ps1`. Hide direct mailbox
connections for all providers pending their separate approvals. Keep the four
scan modes, original .eml import/share, email authentication and the permission
withdrawal help. Google account sign-in for Premium is independent and remains.
Do not promote bundle 14 to production: that bundle enables the experimental
Gmail mailbox connection. No OAuth permission or client registration is changed.

The public and bundled privacy policies now explicitly explain Google/Firebase
account identity and the existing deletion/subscription warnings in all 25 app
languages. This disclosure does not establish that provider deletion has passed.

## Findings and closure conditions

| Area | Observed evidence | Remaining condition |
| --- | --- | --- |
| Production access | Play dashboard explicitly grants access | Create a reviewed production release only after the remaining gates pass |
| Account/data declaration | Existing March declaration says no account creation, no deletion, no personal/purchase/message/photo/video/device-ID collection | Corrected OAuth, deletion URL and missing data categories saved as a draft; complete processing purposes and sharing/retention review before final submission |
| Reviewer access | Existing Play declaration says no restricted functionality despite Google sign-in and Premium | Provide a dedicated reusable review account and working instructions; no personal/developer or support account credentials |
| Account deletion | Render ACCOUNT_DELETION_ENABLED=true, firebase-admin.json present, GOOGLE_APPLICATION_CREDENTIALS configured | Validate actual Firebase/RevenueCat/live-data deletion using a new disposable app account; do not delete the owner's real account |
| Purchases | Render REVENUECAT_ENVIRONMENT=SANDBOX; backend deliberately rejects mismatched environments | Switch to PRODUCTION before accepting paid users and verify the production entitlement path; account for license-test purchases separately |
| Service execution | Render ANALYSIS_PROFILE=production; ALLOW_TEST_ADMIN=false; commit 37ec873 live | Preserve these controls; no test-admin overrides for reviewers |
| Public help | Deletion page HTTP 200, app name and support address present | Define backup retention and deletion handling; do not imply that live deletion erases backups |
| Gemini data processing | API uses Gemini; external terms require paid-service configuration for EEA users and restrict audience to adults | Scam Shield MVP shows no linked billing account; AI Studio lists its Gemini key as Free tier (visible suffix matches the deployed key). Owner must enable paid-service billing before EEA launch |
| Target audience | Play target audience already selects 18+ | Keep adult targeting consistent in store copy and product; content rating is a separate classification |
| Hosting | Existing Render web service is Free | Account for cold starts and delayed deletion workers; no paid upgrade or completion deadline promised |
| Final store release | Production inactive; trader-status banner visible | Review countries, store descriptions/screenshots, current privacy URL, trader declaration and release checks before submission |

## Data disclosure working inventory

Include account name/email/user ID handled by Google/Firebase, purchase history
handled by RevenueCat, installation identifiers, approximate location derived by
SDKs, submitted messages/email/photos/video/audio, user-generated analysis text,
usage interactions and diagnostics. Verify which crash/performance categories
actually apply; Firebase Analytics alone does not establish Crashlytics use.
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

