import { describe, expect, it, vi } from "vitest";
import { geminiHttpError } from "./gemini-http-error.js";
import { providerFailureDiagnostic } from "../../../provider-failure-diagnostics.js";
import { GeminiAiProvider } from "./gemini-ai-provider.js";

const response = (error: unknown, status = 503) => new Response(JSON.stringify({ error }), { status });
describe("bounded Gemini HTTP error diagnostics", () => {
  it.each(["This model is currently experiencing high demand. Please try again later.", "The model is overloaded."])("classifies capacity without retaining the message", async message => {
    const error = await geminiHttpError(response({ status: "UNAVAILABLE", message }));
    expect(providerFailureDiagnostic(error)).toEqual({ failureKind: "http", upstreamStatus: 503, upstreamRpcStatus: "UNAVAILABLE", upstreamReason: "capacity" });
    expect(JSON.stringify(error)).not.toContain(message);
  });
  it("recognizes Google's capacity detail and quota status", async () => {
    expect((await geminiHttpError(response({ details: [{ reason: "MODEL_CAPACITY_EXHAUSTED" }] }))).upstreamReason).toBe("capacity");
    expect((await geminiHttpError(response({ status: "RESOURCE_EXHAUSTED" }, 429))).upstreamReason).toBe("resource_exhausted");
    expect((await geminiHttpError(response({ status: "UNAVAILABLE" }))).upstreamReason).toBe("unavailable");
  });
  it("drops arbitrary messages, status strings, details and credentials", async () => {
    const secret = "sender@example.invalid Bearer private-token https://private.invalid";
    const error = await geminiHttpError(response({ status: secret, message: secret, details: [{ reason: secret }], nested: secret }));
    expect(providerFailureDiagnostic(error)).toEqual({ failureKind: "http", upstreamStatus: 503, upstreamReason: "unspecified" });
    expect(JSON.stringify(error)).not.toContain(secret);
  });
  it.each(["not JSON", "x".repeat(16_385)])("rejects malformed or oversized envelopes", async body => {
    expect((await geminiHttpError(new Response(body, { status: 503 }))).upstreamReason).toBe("unspecified");
  });
  it("cancels oversized streams instead of buffering the rest", async () => {
    const cancel = vi.fn();
    const stream = new ReadableStream({ start(controller) { controller.enqueue(new Uint8Array(16_385)); }, cancel });
    expect((await geminiHttpError(new Response(stream, { status: 503 }))).upstreamReason).toBe("unspecified");
    expect(cancel).toHaveBeenCalledOnce();
  });
  it("propagates safe diagnostics from the actual adapter without retrying", async () => {
    const fetchMock = vi.fn(async () => response({ status: "PERMISSION_DENIED", message: "private@example.invalid" }, 403));
    vi.stubGlobal("fetch", fetchMock);
    try {
      const provider = new GeminiAiProvider({ baseUrl: "https://generativelanguage.googleapis.com/v1beta", model: "fixture", apiKey: "synthetic" });
      await expect(provider.requestJson({ prompt: "synthetic", schema: { type: "object", properties: {} } })).rejects.toMatchObject({ upstreamRpcStatus: "PERMISSION_DENIED" });
      expect(fetchMock).toHaveBeenCalledOnce();
    } finally { vi.unstubAllGlobals(); }
  });
});
