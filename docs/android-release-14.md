# Android 3.4.2+14 — email authentication

Prepared on 11 December 2026 for the existing Alpha closed-testing track. Production access, testers, countries, signing and provider authorization settings are unchanged.

The API now checks original-message DKIM signatures and DMARC alignment against public DNS. SPF results are used only when authenticated by a trusted provider's verified ARC seal and complete message signature; an imported Received IP or Authentication-Results value is never sufficient. Missing evidence is reported as not verifiable. See [authentication scope and limits](email-authentication.md).

The app shows separate SPF, DKIM and DMARC results and their evidence sources. Conclusions, including copied/shared advice, explain that authentication is not proof of legitimate content or the sender's personal identity and include the fixed Google help URL. The pre-upload notice and all 25 public/in-app privacy translations disclose the domain/selector DNS queries. Email content is not sent in DNS queries.

## Validation

- API: 633 tests passed, including generated RSA DKIM/ARC signatures, tampering, forgery, alignment, limits and cancellation; TypeScript build and typecheck passed.
- Flutter: 619 tests passed, 25 optional older visual tests skipped; targeted email suite passed 63 tests. Analyzer reported no issues before the final test-formatting and version-only edits.
- New result UI checked in all 25 locales at 320 logical pixels wide with 1.3x text scaling; real-font captures saved in ignored local validation output. This is widget/visual evidence, not physical S22 acceptance.
- Seven legal generation/routing tests passed. Dependency installation reported zero vulnerabilities.

## Artifact configuration and acceptance

Build with the same flags as release 13:

```powershell
flutter build appbundle --release --no-pub --dart-define=API_BASE_URL=https://ai-scam-shield.onrender.com --dart-define=MAILBOX_CONNECTIONS_ENABLED=true --dart-define=MAILBOX_GOOGLE_READY=true
```

Use the existing signing key and verify the actual artifact's package, version, certificate, protected configuration, native alignment and bundled legal/catalog files before upload. Artifact validation, deployment and Play submission are recorded separately after observation; preparation does not establish availability.

After the Play update, test a synthetic original in the S22, inspect each protocol's status and source, check the Google help link and confirm that a missing/failed authentication result is not described as proof of fraud. Gmail OAuth remains subject to its existing verification/test-user restrictions. Microsoft and Yahoo mailbox connections remain disabled; signature verification of imported originals does not enable them.
