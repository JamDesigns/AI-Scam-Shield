# Gemini availability retries

Implemented on 11 December 2026 for temporary upstream saturation observed during S22 email analysis.

The native Gemini adapter makes at most three attempts (the original request and two retries), only after an explicit HTTP 503 response. It waits 1 second then 2 seconds, each with 0–250 ms of random jitter. A valid Retry-After header (seconds or HTTP date) may extend the wait. If the wait would exhaust the original deadline, the adapter returns the last error instead of sending another request.

All attempts share the existing 80-second provider deadline and caller cancellation signal. The enclosing scan operation retains its existing 90-second total deadline. Cancellation during a wait or request stops further attempts. There is no provider/model fallback and no retry after a successful response, an ambiguous network error, timeout, malformed output, content refusal, HTTP 429 or other HTTP statuses.

Retries occur inside the same scan reservation. Successful completion records one result and consumes one user analysis; exhausted attempts use the existing failure/release path. Provider-side billing remains subject to Google's terms; these limits bound the number of submitted requests rather than promising free upstream attempts. No message content, credentials, raw upstream errors or retry headers are logged.

Verification covers saturation recovery, attempt limits, increasing waits, Retry-After, cancellation, the shared deadline, non-retryable errors, one usage callback, and integration with the existing atomic scan ledger to prevent duplicate user quota consumption.
