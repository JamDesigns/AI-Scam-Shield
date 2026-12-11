const MAX_ERROR_BYTES = 16_384;
const statuses = new Set(["UNAVAILABLE", "RESOURCE_EXHAUSTED", "INTERNAL", "INVALID_ARGUMENT", "PERMISSION_DENIED", "UNAUTHENTICATED", "NOT_FOUND", "DEADLINE_EXCEEDED", "FAILED_PRECONDITION"]);
export type GeminiFailureReason = "capacity" | "resource_exhausted" | "unavailable" | "unspecified";

/** Only fixed labels leave this boundary. Upstream messages may echo private input. */
export class GeminiHttpError extends Error {
  constructor(readonly upstreamStatus: number, readonly upstreamRpcStatus: string | undefined,
    readonly upstreamReason: GeminiFailureReason, readonly retryAfterMs?: number) {
    super(`Gemini request failed (${upstreamStatus})`);
  }
}

export async function geminiHttpError(response: Response): Promise<GeminiHttpError> {
  let rpcStatus: string | undefined;
  let reason: GeminiFailureReason = "unspecified";
  try {
    // Read a bounded error envelope, never a successful generated response.
    const reader = response.body?.getReader();
    if (reader) {
      const chunks: Uint8Array[] = [];
      let size = 0;
      try {
        while (true) {
          const next = await reader.read();
          if (next.done) break;
          size += next.value.byteLength;
          if (size > MAX_ERROR_BYTES) throw new Error("Error envelope too large");
          chunks.push(next.value);
        }
      } finally { await reader.cancel().catch(() => {}); }
      const bytes = new Uint8Array(size);
      let offset = 0;
      for (const chunk of chunks) { bytes.set(chunk, offset); offset += chunk.byteLength; }
      const payload = JSON.parse(new TextDecoder().decode(bytes));
      const error = payload?.error;
      if (typeof error?.status === "string" && statuses.has(error.status)) rpcStatus = error.status;
      const message = typeof error?.message === "string" ? error.message : "";
      const capacityDetail = Array.isArray(error?.details) && error.details.some((item: unknown) =>
        !!item && typeof item === "object" && "reason" in item && item.reason === "MODEL_CAPACITY_EXHAUSTED");
      if (response.status === 503 && (capacityDetail || /high demand|overload|no capacity|capacity.{0,30}exhausted/i.test(message))) reason = "capacity";
      else if (response.status === 429 && rpcStatus === "RESOURCE_EXHAUSTED") reason = "resource_exhausted";
      else if (response.status === 503 && rpcStatus === "UNAVAILABLE") reason = "unavailable";
    }
  } catch { /* Missing, malformed, oversized or cancelled bodies retain HTTP status only. */ }
  const retryAfter = response.headers?.get("retry-after");
  const seconds = retryAfter && /^\d{1,8}$/.test(retryAfter) ? Number(retryAfter) : undefined;
  const retryAt = retryAfter && seconds === undefined ? Date.parse(retryAfter) : NaN;
  const retryAfterMs = seconds !== undefined ? seconds * 1000 : Number.isFinite(retryAt) ? Math.max(0, retryAt - Date.now()) : undefined;
  return new GeminiHttpError(response.status, rpcStatus, reason, retryAfterMs);
}
