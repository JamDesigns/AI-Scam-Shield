import { afterEach, describe, expect, it, vi } from "vitest";
import { GeminiAiProvider } from "./gemini-ai-provider.js";

const config = { baseUrl: "https://generativelanguage.googleapis.com/v1beta", model: "fixture", apiKey: "synthetic" };
const request = { prompt: "synthetic", schema: { type: "object", properties: {} } };
const unavailable = (headers?: HeadersInit) => new Response(JSON.stringify({ error: { status: "UNAVAILABLE", message: "High demand" } }), { status: 503, headers });
const success = () => new Response(JSON.stringify({ candidates: [{ finishReason: "STOP", content: { parts: [{ text: '{"result":"ok"}' }] } }], usageMetadata: { promptTokenCount: 2, candidatesTokenCount: 3 } }));
const setup = (fetchMock: ReturnType<typeof vi.fn>) => { vi.useFakeTimers(); vi.spyOn(Math, "random").mockReturnValue(0); vi.stubGlobal("fetch", fetchMock); };
afterEach(() => { vi.unstubAllGlobals(); vi.restoreAllMocks(); vi.useRealTimers(); });

describe("bounded Gemini saturation retries", () => {
  it("recovers after two 503s with increasing delays and reports usage once", async () => {
    const fetchMock = vi.fn().mockImplementationOnce(() => unavailable()).mockImplementationOnce(() => unavailable()).mockImplementationOnce(success);
    setup(fetchMock);
    const onUsage = vi.fn();
    const promise = new GeminiAiProvider(config).requestJson({ ...request, onUsage });
    await vi.advanceTimersByTimeAsync(999); expect(fetchMock).toHaveBeenCalledTimes(1);
    await vi.advanceTimersByTimeAsync(1); expect(fetchMock).toHaveBeenCalledTimes(2);
    await vi.advanceTimersByTimeAsync(1999); expect(fetchMock).toHaveBeenCalledTimes(2);
    await vi.advanceTimersByTimeAsync(1);
    await expect(promise).resolves.toEqual({ result: "ok" });
    expect(fetchMock).toHaveBeenCalledTimes(3); expect(onUsage).toHaveBeenCalledOnce();
    expect(fetchMock.mock.calls.map(call => call[1].body)).toEqual(Array(3).fill(fetchMock.mock.calls[0][1].body));
    expect(vi.getTimerCount()).toBe(0);
  });
  it("stops after three attempts when saturation persists", async () => {
    const fetchMock = vi.fn(() => unavailable()); setup(fetchMock);
    const assertion = expect(new GeminiAiProvider(config).requestJson(request)).rejects.toThrow("Gemini request failed (503)");
    await vi.advanceTimersByTimeAsync(3000); await assertion;
    expect(fetchMock).toHaveBeenCalledTimes(3); expect(vi.getTimerCount()).toBe(0);
  });
  it.each([400, 401, 403, 404, 429, 500, 502, 504])("does not replay HTTP %s", async status => {
    const fetchMock = vi.fn(() => new Response("{}", { status })); setup(fetchMock);
    await expect(new GeminiAiProvider(config).requestJson(request)).rejects.toThrow(`(${status})`);
    expect(fetchMock).toHaveBeenCalledOnce();
  });
  it("does not replay an ambiguous network failure", async () => {
    const fetchMock = vi.fn(() => Promise.reject(new TypeError("fetch failed"))); setup(fetchMock);
    await expect(new GeminiAiProvider(config).requestJson(request)).rejects.toThrow("fetch failed");
    expect(fetchMock).toHaveBeenCalledOnce();
  });
  it("honours Retry-After and declines a retry exceeding the original deadline", async () => {
    const fetchMock = vi.fn().mockImplementationOnce(() => unavailable({ "retry-after": "3" })).mockImplementationOnce(success); setup(fetchMock);
    const promise = new GeminiAiProvider(config).requestJson(request);
    await vi.advanceTimersByTimeAsync(2999); expect(fetchMock).toHaveBeenCalledOnce();
    await vi.advanceTimersByTimeAsync(1); await expect(promise).resolves.toEqual({ result: "ok" });
    fetchMock.mockReset().mockImplementation(() => unavailable({ "retry-after": "120" }));
    await expect(new GeminiAiProvider(config).requestJson(request)).rejects.toThrow("(503)");
    expect(fetchMock).toHaveBeenCalledOnce(); expect(vi.getTimerCount()).toBe(0);
  });
  it("honours a Retry-After HTTP date", async () => {
    const fetchMock = vi.fn(); setup(fetchMock);
    vi.setSystemTime(new Date("2026-12-11T12:00:00Z"));
    fetchMock.mockImplementationOnce(() => unavailable({ "retry-after": "Fri, 11 Dec 2026 12:00:04 GMT" })).mockImplementationOnce(success);
    const promise = new GeminiAiProvider(config).requestJson(request);
    await vi.advanceTimersByTimeAsync(3999); expect(fetchMock).toHaveBeenCalledOnce();
    await vi.advanceTimersByTimeAsync(1); await expect(promise).resolves.toEqual({ result: "ok" });
  });
  it("cancels the backoff without another provider call", async () => {
    const fetchMock = vi.fn(() => unavailable()); setup(fetchMock);
    const controller = new AbortController();
    const promise = new GeminiAiProvider(config).requestJson({ ...request, signal: controller.signal });
    const assertion = expect(promise).rejects.toThrow("cancelled");
    await vi.advanceTimersByTimeAsync(500); controller.abort(new Error("cancelled")); await assertion;
    await vi.advanceTimersByTimeAsync(5000); expect(fetchMock).toHaveBeenCalledOnce(); expect(vi.getTimerCount()).toBe(0);
  });
  it("keeps one deadline across attempts and aborts an in-flight retry", async () => {
    let ioSignal: AbortSignal | undefined;
    const fetchMock = vi.fn().mockImplementationOnce(() => unavailable()).mockImplementationOnce((_url, options) => {
      ioSignal = options.signal;
      return new Promise((_resolve, reject) => ioSignal!.addEventListener("abort", () => reject(ioSignal!.reason), { once: true }));
    }); setup(fetchMock);
    const assertion = expect(new GeminiAiProvider(config).requestJson({ ...request, timeoutMs: 1500 })).rejects.toThrow("timed out");
    await vi.advanceTimersByTimeAsync(1500); await assertion;
    expect(ioSignal?.aborted).toBe(true); expect(fetchMock).toHaveBeenCalledTimes(2); expect(vi.getTimerCount()).toBe(0);
  });
});
