# Android 3.4.1+13 — closed testing

Prepared on 11 December 2026 after the owner approved the Xiaomi visual review. This document describes the intended closed-testing build; submission and availability must be recorded separately after Google Play confirms them.

## Changes

- Place the text, image, video and email selector below the updated introduction. Keep it visible when scrolling. Use four columns when complete labels fit, two by two for longer labels, and one column at extreme text sizes.
- Move Premium actions to a compact toolbar menu and keep localized page titles readable.
- Refresh account status before displaying deletion guidance. Explain the difference between deleting an account, cancelling renewal, restoring a purchase and receiving a refund; display an expiry date only when current verified status supports it.
- Update all 25 translations and the existing public legal contact to aiscamshield@gmail.com.
- Retain the experimental mailbox clients from this branch. This closed-testing artifact enables the Google entry for the requested S22 acceptance test. Microsoft and Yahoo remain disabled. This is not provider verification or production readiness.

## Build configuration

Package: `com.jamdesigns.scamshield`. Version: `3.4.1+13`. Use the existing release keystore, Firebase configuration, RevenueCat configuration and HTTPS API endpoint `https://ai-scam-shield.onrender.com`.

```powershell
flutter build appbundle --release --no-pub --dart-define=API_BASE_URL=https://ai-scam-shield.onrender.com --dart-define=MAILBOX_CONNECTIONS_ENABLED=true --dart-define=MAILBOX_GOOGLE_READY=true
```

The Google OAuth project restrictions and test-user eligibility still apply. The user must authorize mailbox access themselves. Tokens remain in the selector's memory; no new authorization register is stored by our API. Selecting a message and confirming analysis are separate actions. Closing or cancelling the selector must not sign out Premium or other apps. Provider-managed permission withdrawal remains available.

The backend deletion feature flag is unchanged. No real account deletion, purchase, provider sign-in or mailbox reading was performed during the Xiaomi visual review. Do not claim that those functional checks passed.

## Validation before distribution

The corrected installed debug build was physically reviewed in all 25 languages: 17 accessible states per language, 425 PNG captures and 100 completed phases. Each phase restored Spanish, and the final device locale was verified as `es-ES`. Independent visual review found no confirmed clipped text or overflowing controls in those captured states. Screenshot hashes matched all review reports. Original evidence remains under ignored `local-validation/outputs/physical-ui-final-20261210/`.

The preceding targeted Flutter suite passed 239 tests. Release preparation repeats full Flutter analysis/tests and generated legal consistency checks. Verify the actual new AAB's version, package, upload certificate, protected configuration hashes, Android permissions and 16 KB ELF/ZIP alignment before upload. A version-12 audit does not establish version-13 compatibility.

## S22 acceptance after Play availability

Update the existing Play installation without uninstalling. Verify retained preferences, session, history and Premium identity. Test Google authorization, cancellation, selecting a synthetic message, cancelling analysis without quota consumption, explicit analysis confirmation, leaving the selector, and permission withdrawal. Validate subscription status using the actual Play account; the Xiaomi's local test entitlement is not a Play purchase.

Distribute only to the existing Alpha closed-testing track. Do not change production access, countries, testers, billing, provider approvals or signing keys as part of this release.

## Verified artifact and submission — 11 December 2026

- Code commit: `43ce621ae348634b0b707ab27ebd27350d281ad5`, merged into main through [PR #32](https://github.com/JamDesigns/AI-Scam-Shield/pull/32), merge commit `9a8834acf24c192d1a67360c0079c22543195aef`.
- [GitHub CI run 36](https://github.com/JamDesigns/AI-Scam-Shield/actions/runs/48768961068): all jobs passed. Final local Flutter suite: 594 passed; 25 optional visual tests skipped (separate physical evidence above). Full analyzer: no issues. Seven legal tests and generated-output checks passed.
- AAB: `AI-Scam-Shield-3.4.1-13-play.aab`, 129,915,879 bytes. SHA-256: `55b00863c87ccc04cbf598b0131f23f2c34107f50db9b70f1103295d8aa39867`.
- Upload certificate SHA-256: `7f6821d3c305dbaccd2b376cc8773c320fdea5c698a202e37d51a17b54fb5a77`, identical to version 12. All eight protected configuration/signing/environment files matched their previous hashes; Android permissions and SDK range remain unchanged. OAuth activities and Java dependencies are the reviewed additions from this branch.
- Bundle validation and signature verification passed. Bundle alignment is `PAGE_ALIGNMENT_16K`; all required 64-bit ELF checks passed; all 87 generated diagnostic APKs passed `zipalign -c -P 16 4`. No runtime 16 KB device acceptance is claimed.
- All 25 packaged catalogs/privacy documents matched source. All 50 public GitHub Pages legal documents matched the updated source after deployment.
- Google Play accepted the AAB as version `13 (3.4.1)`, API 24+, target 36, three ABIs. The review screen reported no lost compatible devices.
- Submitted one Alpha change at 100% of the existing closed-testing audience. Publication management was already disabled and was not changed. The observed final state was **Changes in review**, with automatic checks pending before Google's review. Submission is not approval or confirmed Play availability. No production rollout was requested.

Local verification outputs are retained under ignored `local-validation/outputs/release-13-*`. The S22 must wait for Play availability and then update its existing installation; mailbox, purchase and deletion acceptance remain pending as described above.
