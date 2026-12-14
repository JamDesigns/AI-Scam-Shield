# Google Play store preparation — 14 December 2026

## Saved changes, not submitted

In Play Console > Store presence > Store listings > Default listing, English
(United States) and Spanish (Spain) text and graphics have passed the listing review stage and were saved to the publishing overview, not submitted.
The app name remains **AI Scam Shield** in both languages.

Short descriptions accepted by the form:

- en-US (69/80): Check texts, links, images, videos and email files for signs of scams
- es-ES (70/80): Busca señales de estafa en textos, enlaces, imágenes, vídeos y correos

Both long descriptions cover the four scan modes, importing original .eml files,
the review/confirmation step, exclusion of attachment contents, absence of direct
mailbox connections in this release, email authentication information and its
limitations, optional Premium, external processing, account deletion and its
independence from subscription cancellation. They explicitly describe results
as guidance and acknowledge that AI can make mistakes. Lengths: English 1,489;
Spanish 1,619 characters, against a 4,000-character limit.

Do not advertise mailbox synchronization, attachment-content analysis, guaranteed
fraud detection, or independent verification of every authentication claim.

## Graphics completed

Prepared, visually inspected and uploaded **26 screenshots** from release 15
widgets with synthetic HTTP/storage fixtures and no production requests or
purchases. The capture runners passed two phone locale cases and four tablet
locale/orientation cases. Phone PNGs are RGB, 1080 × 1920; tablet portrait PNGs
are 1440 × 2560, landscape PNGs 2560 × 1440. All are below Play's 8 MB limit.
No personal email, credentials or purchase receipts are present.

Each language (en-US and es-ES) has seven ordered phone screenshots:

1. Home and the current responsive scan-mode selector.
2. Text/link input containing a synthetic message and reserved example.com URL.
3. Example risk result and warning signs.
4. Original .eml import, with direct mailbox connections absent.
5. The real email confirmation dialog, including attachment and DNS explanations.
6. Statistics using synthetic data, not measured detection performance.
7. About/privacy access with version 3.4.3.

Each language also has three tablet images per size section: home, text input
and statistics. The 7-inch section uses portrait captures and the 10-inch section
uses landscape captures. Existing old tablet images were removed from the
listing, not deleted from the resource library. The icon and feature graphic
were retained.

Google Play deduplicated the English phone statistics PNG against the existing
`04-estadisticas.png` resource. Its older upload date/name therefore persists;
the newly rendered file was recognized as the same asset. The other phone
resources and all twelve uniquely named tablet resources are present. Spanish
has its own localized image set, rather than falling back to English.

Local review package:
`C:/laragon/www/AI Scam Shield docs/google-play-release15-2026-12-14/`
contains `index.html`, `manifest.json`, `en-US.zip`, `es-ES.zip`, `tablets.zip`,
full PNGs and contact sheets. The manifest includes dimensions, file sizes,
SHA-256 checksums, source commit and capture provenance. These are local renders,
not physical S22 acceptance evidence. The wider phone profile shows four scan
buttons in a row; the selector adapts to available width and text scale.

Runners are ignored local files:
`local-validation/work/generate_play_release15_test.dart` and
`local-validation/work/generate_play_tablet_release15_test.dart`.
No purchase or real AI result was validated by these rendering fixtures.

## Release handoff order

1. Resolve bank verification and verify Gemini paid-service activation under
   the owner project. Check actual billing account state after the interrupted
   setup rather than creating duplicate accounts blindly.
2. Completed: screenshots uploaded, localized and ordered; listing review stage saved.
3. Partly completed: Neon confirms a six-hour recovery window with no snapshots or schedule. Finish the separate-copy inventory, deletion ledger, restoration drill and corresponding disclosures; see account-deletion-operations.md.
4. Owner completes trader-status details and confirms first production countries.
5. Submit the prepared closed Alpha 15 and declarations when remaining gates pass;
   install from Play on S22 and validate sign-in, free/Premium status, each scan
   mode, .eml flow, authentication explanations, deletion help and Spanish UI.
6. Prepare the production release from the accepted bundle 15, never bundle 14.
   Review its exact countries, notes and rollout before public submission.

Publishing overview now has **nine changes not sent for review**: closed Alpha
15, new Spanish listing, English short/long descriptions and phone/7-inch/10-inch
screenshots, privacy URL and Data Safety. Reviewer access is saved as supplied
information. Play confirmed the listing changes were saved and ready to send.
Quick automatic checks subsequently completed. Play explicitly showed “Tus cambios
ya se pueden enviar a revisión”, without displayed quick-check blockers. This is
not approval of the release by Google reviewers. Managed publishing remains OFF. No review
submission or public rollout was performed.
