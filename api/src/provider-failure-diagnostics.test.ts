import { describe, expect, it } from "vitest";
import { providerFailureDiagnostic } from "./provider-failure-diagnostics.js";

describe("content-free provider diagnostics", () => {
  it.each([400, 401, 403, 429, 500, 503])("retains only an upstream HTTP status %s", status => {
    expect(providerFailureDiagnostic(new Error(`Gemini request failed (${status})`))).toEqual({ failureKind: "http", upstreamStatus: status });
  });
  it("distinguishes known refusal, incomplete response, JSON and timeout failures", () => {
    expect(providerFailureDiagnostic(new Error("Gemini blocked the request"))).toEqual({ failureKind: "blocked" });
    expect(providerFailureDiagnostic(new Error("Gemini response was blocked or incomplete"))).toEqual({ failureKind: "incomplete" });
    expect(providerFailureDiagnostic(new Error("Gemini response was not valid JSON"))).toEqual({ failureKind: "invalid_response" });
    expect(providerFailureDiagnostic(new Error("ai_unavailable timed out"))).toEqual({ failureKind: "timeout" });
    expect(providerFailureDiagnostic(new TypeError("fetch failed"))).toEqual({ failureKind: "network" });
  });
  it("never forwards arbitrary provider payloads, message excerpts, URLs, tokens or nested properties", () => {
    const secret="private-body sender@example.invalid Bearer token https://private.invalid";
    for (const error of [new Error(secret), new Error(`Gemini request failed (429) ${secret}`),
      { message: secret, status: 429, cause: secret }, secret, null]) {
      const diagnostic=providerFailureDiagnostic(error);
      expect(diagnostic).toEqual({ failureKind: "unknown" });
      expect(JSON.stringify(diagnostic)).not.toContain(secret);
    }
  });
});
