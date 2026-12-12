# Public release profile. Mailbox providers remain disabled until separately approved.
# Google account sign-in, purchase recovery and importing .eml files are independent.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$appDirectory = Split-Path -Parent $PSScriptRoot
Push-Location -LiteralPath $appDirectory
try {
    & flutter build appbundle --release --no-pub `
        --dart-define=API_BASE_URL=https://ai-scam-shield.onrender.com `
        --dart-define=MAILBOX_CONNECTIONS_ENABLED=false `
        --dart-define=MAILBOX_GOOGLE_READY=false `
        --dart-define=MAILBOX_MICROSOFT_READY=false `
        --dart-define=MAILBOX_YAHOO_READY=false `
        --dart-define=MAILBOX_YAHOO_PROCESSING_APPROVED=false
    if ($LASTEXITCODE -ne 0) { throw "Production app bundle build failed (exit $LASTEXITCODE)." }
} finally {
    Pop-Location
}
