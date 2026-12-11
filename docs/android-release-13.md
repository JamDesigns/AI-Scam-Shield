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
