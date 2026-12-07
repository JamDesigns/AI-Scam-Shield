# Email original import — release 12

Prepared 6 December 2026 for Android `3.4.0+12`. This is a local implementation and acceptance checklist. It does not record deployment, Play publication, completion of closed testing, approval for production, or a physical-device test.

## Scope and user action

The user selects or shares an original `.eml` file, reviews the file name, size and processing disclosure, and confirms before upload. Cancelling must send no analysis request and consume no quota. This feature does not connect to Gmail or any other mailbox, request mailbox permissions, or read an inbox automatically. Sharing text from a mail app still only supplies the text that app shares; an original file is needed to inspect MIME/HTML evidence.

The authenticated multipart `POST /email-analysis` accepts one field `email` and an `outputLanguage` value. The original file is limited to **5 MiB (5,242,880 bytes)**. Analysis uses the available Free AI analysis or verified Premium, following the existing quota, session and idempotency policy. A failed parse or provider operation must not consume a completed analysis. A completed partial assessment counts once; a retry of the same operation must not count twice.

The result is always a **partial email analysis**. It may inspect decoded headers, text/plain, inert HTML text, link destinations versus displayed URL-like labels, selected hiding styles and comments. A legitimate newsletter preheader, tracking redirect or hidden text is not proof of fraud. `From`, `Reply-To` and imported authentication headers are untrusted values. SPF/DKIM are **not independently authenticated**, and the feature cannot certify the sender or message as safe.

Attachment content is excluded, including inline/CID images, archives and attached or nested messages. Results list bounded attachment metadata with `not_analyzed`. `.msg`, fully encrypted or protected mail, malformed MIME and messages with no readable supported body are rejected or explicitly reported as uninspected. HTML is parsed as text, never rendered or executed; scripts, remote images, links and attachment content are not opened or fetched. Stylesheet-based or unusual hiding techniques can remain undetected.

## Data handling and translated disclosures

The route reads the bounded original into server memory; it does not persist the original or attachments to server disk. Its defensive cleanup and parser teardown run on failure as well as success. The Android import copy is temporary cache data and must be released after confirmation, cancellation, failure, success or disposal. Temporary processing does not promise immediate erasure of every memory allocation or removal of a user's original file.

Only bounded extracted body content and evidence go to AI. Current parser caps include a 32,000-character plain body, 256,000-character HTML input, a 32,000-character extracted HTML text, 50 links, 20 hidden-text excerpts, 40 attachments, 100 MIME parts and bounded nesting. These are inspection limits, not guarantees of complete mail coverage. Truncation must be visible. The AI prompt identifies the submitted evidence as untrusted data and warns against treating preheaders or tracking redirects alone as fraud.

Stored history and retry results may include a bounded summary, header values, link labels and destinations, hidden-text excerpts, attachment metadata and the assessment. They must not store the raw `.eml`, a full-body field or attachment bytes. This is not a promise that selected evidence is anonymous: addresses, URLs and excerpts can still be personal data. Do not log original files, body content or attachment bytes in request logs, provider errors or crash reports.

Provider retention and processing-location limitations, existing session/account deletion behavior, history retention and subscription terms remain applicable. The email change does not certify legal compliance or change provider contracts.

All 25 app catalogs include localized upload consent, the partial-analysis scope, errors and the eight known limitation codes. The authoritative legal JSON sources include the new email privacy and terms sections. Generate public HTML and bundled privacy Markdown with the existing pipeline:

```powershell
node docs/generate-legal.mjs
node docs/generate-legal.mjs --check
node --test docs/legal-documents.test.mjs docs/account-deletion-page.test.mjs
```

These commands cover 50 translated HTML pages, 25 bundled privacy documents and the English root privacy policy. Public legal pages must be deployed with the feature; local generation is not evidence that the remote pages have changed.

## Synthetic test matrix

Use only generated messages and example/reserved domains for verification. The local manual fixtures are preserved at `local-validation/outputs/correos-prueba-v12/`:

| Fixture | Expected evidence |
| --- | --- |
| `01-boletin-legitimo.eml` | Newsletter preheader can appear as hidden text; `opacity:0.5` remains visible. Hidden content alone does not force a scam classification. |
| `02-destino-distinto-y-texto-oculto.eml` | Displayed URL and actual destination are listed as distinct; selected hidden text is exposed; headers remain unverified. |
| `03-adjunto-no-analizado.eml` | Harmless text attachment is listed as not analyzed; its contents do not enter extracted text, AI input or persisted evidence. |

Additional parser, API, app and device cases:

| Case | Acceptance gate |
| --- | --- |
| RFC2047 headers, quoted-printable/base64, non-UTF-8 body, multipart alternatives | Decode readable text without treating alternate or attachment content as independently authenticated. |
| Benign same-domain and tracking links, IDN/private suffixes | Show actual targets; domain mismatch is evidence rather than a definitive fraud verdict. |
| Script, iframe, image beacon, `javascript:` URL, HTML event handler | No execution, browser navigation, DNS resolution or outbound resource fetch from imported content. |
| Inline image, ZIP, PDF, nested email | Metadata only, explicit not-analyzed status, no OCR, archive unpacking or nested-body processing. |
| 0 bytes, renamed `.msg`, unsupported body, encrypted mail, missing MIME closing boundary | Clear failure/limitation, no safe verdict and no successful usage charge. |
| File at/above size limit, excess parts, deep MIME/HTML, long lines, too many links or hidden excerpts | Bounded rejection or visible truncation; no resource exhaustion or silently complete result. |
| Header/body/file name containing prompt instructions or HTML | Treated as inert evidence; prompt instructions remain outside trusted system instructions. |
| Cold/warm Android share, document picker, denial, cancel/back, app disposal | Confirmation always precedes upload; cache released and loading state recovered. Original selected file retained. |
| Double tap, concurrent duplicate, response lost then retry | Same operation identity, one completed quota unit, correct in-progress/conflict behavior. |
| Provider unavailable, translation failure, timeout, malformed result | No low-risk fallback, no completed usage charge, reservation released and temporary resources cleaned. |
| Client disconnect or lost response | Retry reconciles the original operation. A server-side operation that completed successfully may count once even when the client did not receive its response; never charge twice. |
| Free AI unavailable, weekly limit, Premium expiry | Existing access policy retained; email cannot use the classic non-AI allowance. |
| History, statistics, deletion and reliable retry | Existing behavior retained; bounded evidence/results only, no raw mail/full-body field/attachment bytes. |
| Android 13/14/15/16, portrait/landscape, enlarged text, keyboard, gesture/three-button navigation | Confirmation and partial-scope notices remain readable and actions accessible, including native picker surfaces. |
| Phone and tablet, all 25 languages | Complete localized notices and errors, no raw limitation codes or overflowing required actions. |

Parser/API automation and widget tests provide useful evidence for these cases; they do not prove native share/picker behavior, real provider quality, Play installation or OS page-size compatibility.

## Release and compatibility order

1. Finish automated API/app/legal checks. Review the diff for unexpected dependency, permission, signing, endpoint, configuration or data-storage changes. Do not reset SharedPreferences or session credentials. Preserve all existing local folders and artifacts, including `local-validation`.
2. Deploy the additive API **before** distributing version 12. Its startup migration `20261206_006_email_scan_kind` extends the existing scan-operation constraint to accept `email`; confirm it completes without deleting rows or resetting counters. Verify the new endpoint with synthetic mail and the existing authentication, Free/Premium, quota, failure and retry behavior. Verify version 11 text/image/video flows still work against the new API. The migration has not been run against the production database during local validation.
3. Deploy updated public legal pages and check the actual remote language routes. Review Play Data Safety and app-content declarations against the actual data flow; do not assume generated policy text updates Play declarations.
4. Build the signed version-12 AAB with the existing package `com.jamdesigns.scamshield`, signing identity, API endpoint, Firebase/RevenueCat configuration, SDK settings and corrected DataStore dependency. Inspect its actual manifest/version, signature, packaged assets, dependency graph, 64-bit ELF/RELRO alignment and APK ZIP alignment. A previous version's passed audit is not a version-12 audit.
5. Upgrade an existing Play-installed version 11 to version 12 without uninstalling. A Play internal-test release can validate this before promotion to Alpha, using Google's existing app-signing identity. The local diagnostic APKs use a debug signature and cannot establish or perform an upgrade over a Play-signed installation; preservation of the upload certificate alone is not that device test. Check session, preferences, history, subscription/account link and purchases remain available. Exercise original mail import/share and cancel on an actual Android device. On a suitable 16 KB device/emulator, confirm `adb shell getconf PAGE_SIZE` returns `16384` and exercise runtime flows. These remain device acceptance gates until recorded.
6. Publish only to the intended closed-testing track after reviewing the concrete AAB and rollout. Confirm actual Play availability and version code, then ask testers to update and use the new flow. A release update does not itself prove the required closed-test participation or guarantee production access.

If the Android release needs to be stopped, halt or supersede its rollout while retaining the additive email API so already-upgraded version-12 clients continue to function and version 11 remains stable. Google Play version codes cannot be reused or downgraded; a corrective Android release needs a greater code. An API rollback must retain `/email-analysis` compatibility or show a clear unavailable error without charging quota. Do not restore an API predating the endpoint while version-12 clients remain active. Do not undo existing user data or delete diagnostic artifacts.

## Evidence status

At preparation time:

| Check | Status |
| --- | --- |
| Legal generation consistency | Passed: 25 locales, zero stale generated outputs. |
| Legal and account-deletion routing/content tests | Passed: 7 tests. |
| Explicit localized email notices and limitation catalog coverage | Passed for all 25 app locales, including `test/email_translation_catalog_test.dart`. |
| Independent static privacy/security review | Confirms explicit upload confirmation, inert text rendering, metadata-only attachments, bounded extraction and unconditional partial/header notices in the inspected implementation. |
| API suite, build, typecheck and dependency audit | Passed: 587 tests in 49 files, build and typecheck successful, zero npm audit vulnerabilities. The final local run used two workers and a 15-second test timeout because of build-time memory pressure; no repository timeout settings were changed. |
| Flutter suite | Passed: 424 tests, including 13 email tests and 25 email locale checks. The 25 opt-in visual audits were skipped; native-device checks remain separate. |
| Flutter analyzer | Passed: no issues found. Final cleanup was limited to equivalent braces/const style changes; application behavior is unchanged. |
| Signed AAB, certificate, 16 KB packaged-library and APK alignment | Passed for the actual `3.4.0+12` artifact: same upload certificate, all 13 required 64-bit ELF libraries, `PAGE_ALIGNMENT_16K`, and all 87 generated diagnostic APKs passing `zipalign -c -P 16 4`. |
| Physical-device upgrade, native mail sharing and runtime 16 KB check | Pending unless separately recorded with device/OS/page-size evidence. |
| Remote API/legal deployment, Play closed-track rollout and Google review | Not performed or certified by this document. |

### Local artifact verification, 6 December 2026

- AAB: `local-validation/outputs/AI-Scam-Shield-3.4.0-12-play.aab` (129,187,310 bytes).
- SHA-256: `d143d5e7cb33c04abf712df28db065c978bf74f14ef133c739a335b7de78d88a`.
- Upload certificate SHA-256, identical to version 11: `7F:68:21:D3:C3:05:DB:AC:CD:2B:37:6C:C8:77:3C:32:0F:DE:A5:C6:98:A2:02:E3:7D:51:A1:7B:54:FB:5A:77`.
- Package remains `com.jamdesigns.scamshield`, minimum SDK 24 and target SDK 36. Merged Android permissions are unchanged.
- Hashes of all nine protected configuration/signing files match the pre-change baseline. The three packaged DataStore libraries and three other unchanged non-legal/non-catalog assets match version 11. All 25 new privacy documents and email catalogs are packaged.
- `shared_preferences_android` remains pinned to `2.4.21`; no Flutter plugin dependency was added for email import.
- All three synthetic `.eml` files passed independent checks with the compiled parser, without any AI or external requests.
- Local machine memory pressure required restarting the first build with a process-only Gradle heap limit of 4 GB and two workers. Saved Gradle settings remain unchanged. The successful build completed in approximately 325 seconds.

Detailed evidence is preserved under `local-validation/outputs/`: `release-12-audit.json`, `release-12-manifest.xml`, `release-12-bundle-config.json`, `release-12-bundle-validation.txt`, `release-12-elf-16kb.json`, `release-12-apk-zipalign.json`, `release-12-synthetic-email-checks.json`, and `email-api-suite-validated-20261206.{json,log}`. Diagnostic APKs are for packaging checks only; they were not installed or uploaded and do not establish Play signing or runtime compatibility.
