import { GeminiHttpError, type GeminiFailureReason } from "./ai/providers/gemini/gemini-http-error.js";

/** Fixed labels only: never return provider payloads, mail, URLs or credentials. */
export function providerFailureDiagnostic(error: unknown): {
  failureKind: "http" | "blocked" | "incomplete" | "invalid_response" | "timeout" | "network" | "unknown";
  upstreamStatus?: number;
  upstreamRpcStatus?: string;
  upstreamReason?: GeminiFailureReason;
} {
  if (!(error instanceof Error)) return { failureKind: "unknown" };
  if (error instanceof GeminiHttpError) return {
    failureKind: "http", upstreamStatus: error.upstreamStatus,
    ...(error.upstreamRpcStatus ? { upstreamRpcStatus: error.upstreamRpcStatus } : {}),
    upstreamReason: error.upstreamReason,
  };
  const message = error.message.slice(0, 256);
  const http = /^(?:Gemini|OpenAI|Ollama) request failed \(([45]\d{2})\)$/.exec(message);
  if (http) return { failureKind: "http", upstreamStatus: Number(http[1]) };
  if (["Gemini blocked the request", "OpenAI refused the request"].includes(message)) return { failureKind: "blocked" };
  if (["Gemini response was blocked or incomplete", "Ollama response was incomplete"].includes(message)) return { failureKind: "incomplete" };
  if (["Gemini returned an invalid response body", "Gemini returned no single assessment", "Gemini returned empty content",
    "Gemini response was not valid JSON", "Gemini assessment must be a JSON object", "OpenAI returned empty content",
    "OpenAI response was not valid JSON", "Ollama returned empty content", "Ollama response was not valid JSON"].includes(message)) return { failureKind: "invalid_response" };
  if (["AbortError", "TimeoutError"].includes(error.name) || /^(?:ai_unavailable|translation_unavailable) timed out$/.test(message)) return { failureKind: "timeout" };
  if (message === "fetch failed") return { failureKind: "network" };
  return { failureKind: "unknown" };
}
