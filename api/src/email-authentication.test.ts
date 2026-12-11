import { generateKeyPairSync } from "node:crypto";
import { arc, dkimVerify, dkimSign, sealMessage, type DNSResolver } from "mailauth";
import { afterEach, describe, expect, it, vi } from "vitest";
import { verifyEmailAuthentication } from "./email-authentication.js";

const keys = generateKeyPairSync("rsa", { modulusLength: 2048 });
const privateKey = keys.privateKey.export({ type: "pkcs8", format: "pem" }).toString();
const keyRecord = `v=DKIM1; k=rsa; p=${keys.publicKey.export({ type: "spki", format: "der" }).toString("base64")}`;
const mail = (extra = "", body = "Synthetic body") => Buffer.from(`From: Sender <sender@example.org>\r\nTo: recipient@example.net\r\nSubject: Synthetic test\r\nDate: Fri, 11 Dec 2026 12:00:00 +0000\r\nMessage-ID: <synthetic@example.org>\r\n${extra}\r\n${body}\r\n`);
const resolver: DNSResolver = async (name, type) => {
  if (type === "TXT" && name.includes("._domainkey.")) return [[keyRecord]];
  if (name === "_dmarc.example.org") return [["v=DMARC1; p=reject; adkim=s"]];
  throw Object.assign(new Error("No synthetic record"), { code: "ENODATA" });
};
const signed = async (raw = mail(), signingDomain = "example.org", maxBodyLength?: number) => {
  const result = await dkimSign(raw, { strict: true, signatureData: [{ signingDomain, selector: "fixture", privateKey, maxBodyLength }] });
  expect(result.errors).toEqual([]);
  return Buffer.concat([Buffer.from(result.signatures), raw]);
};
const arcMail = async (signingDomain = "google.com", raw = mail(), authResults = "mx.google.com; spf=pass smtp.mailfrom=example.org; dkim=pass header.d=example.org; dmarc=pass header.from=example.org") => Buffer.concat([await sealMessage(raw, {
  strict: true, signingDomain, selector: "fixture", privateKey,
  authResults,
}), raw]);
afterEach(() => vi.useRealTimers());

describe("independent email authentication", () => {
  it("verifies a real DKIM signature and DMARC alignment against DNS", async () => {
    const result = await verifyEmailAuthentication(await signed(), undefined, resolver);
    expect(result.dkim).toEqual({ status: "pass", source: "dns_signature", domain: "example.org" });
    expect(result.dmarc).toEqual({ status: "pass", source: "dns_signature", domain: "example.org" });
    expect(result.spf.status).toBe("not_verifiable");
    expect(result.helpUrl).toBe("https://support.google.com/mail/answer/180707");
  });
  it("detects body tampering without presenting incomplete DMARC as a definitive fail", async () => {
    const raw = Buffer.from((await signed()).toString().replace("Synthetic body", "Altered body"));
    const result = await verifyEmailAuthentication(raw, undefined, resolver);
    expect(result.dkim.status).toBe("fail");
    expect(result.dmarc.status).toBe("not_verifiable");
  });
  it("does not infer DMARC pass from an unrelated valid signing domain", async () => {
    const result = await verifyEmailAuthentication(await signed(mail(), "unrelated.org"), undefined, resolver);
    expect(result.dkim.status).toBe("pass"); expect(result.dmarc.status).toBe("not_verifiable");
  });
  it("never trusts forged plain authentication results, IPs or Return-Path", async () => {
    const result = await verifyEmailAuthentication(mail("Authentication-Results: mx.google.com; spf=pass; dkim=pass; dmarc=pass\r\nReceived: from mail.example.org ([203.0.113.1]) by mx.google.com; Fri, 11 Dec 2026 12:00:00 +0000\r\nReturn-Path: <sender@example.org>\r\n"), undefined, resolver);
    expect(result.spf.status).toBe("not_verifiable"); expect(result.dkim.status).toBe("none");
    expect(result.dmarc.status).toBe("not_verifiable"); expect(result.provider).toBeUndefined();
  });
  it("authenticates provider SPF and DMARC assertions only after verifying the ARC seal and entire message", async () => {
    const raw = await arcMail();
    const checked = await dkimVerify(raw, { resolver, strict: true });
    const checkedArc = await arc(checked.arc!, { resolver, strict: true });
    expect(checkedArc.status, JSON.stringify(checkedArc)).toMatchObject({ result: "pass" });
    const result = await verifyEmailAuthentication(raw, undefined, resolver);
    expect(result.spf).toEqual({ status: "pass", source: "signed_provider" });
    expect(result.dmarc).toEqual({ status: "pass", source: "signed_provider", domain: "example.org" });
    expect(result.provider).toBe("google");
    expect(result.dkim.status).toBe("none"); // ARC's reported DKIM is not our independent signature check.
  });
  it("rejects a valid ARC seal from an arbitrary domain impersonating Google", async () => {
    const result = await verifyEmailAuthentication(await arcMail("attacker.org"), undefined, resolver);
    expect(result.spf.status).toBe("not_verifiable"); expect(result.provider).toBeUndefined();
  });
  it("retains signed provider failures instead of turning ARC pass into SPF/DMARC pass", async () => {
    const result = await verifyEmailAuthentication(await arcMail("google.com", mail(), "mx.google.com; spf=fail smtp.mailfrom=example.org; dmarc=fail header.from=example.org"), undefined, resolver);
    expect(result.spf).toMatchObject({ status: "fail", source: "signed_provider" });
    expect(result.dmarc).toMatchObject({ status: "fail", source: "signed_provider" });
  });
  it("does not reuse a signed DMARC assertion for another author domain", async () => {
    const result = await verifyEmailAuthentication(await arcMail("google.com", mail(), "mx.google.com; spf=pass smtp.mailfrom=example.org; dmarc=pass header.from=unrelated.org"), undefined, resolver);
    expect(result.dmarc.status).toBe("not_verifiable");
  });
  it("does not reuse trusted ARC assertions after the body is modified", async () => {
    const raw = Buffer.from((await arcMail()).toString().replace("Synthetic body", "Altered body"));
    const result = await verifyEmailAuthentication(raw, undefined, resolver);
    expect(result.spf.status).toBe("not_verifiable"); expect(result.provider).toBeUndefined();
  });
  it("does not use a partial-body DKIM signature to authenticate the full email or pass DMARC", async () => {
    const result = await verifyEmailAuthentication(await signed(mail(), "example.org", 5), undefined, resolver);
    expect(result.dkim.status).not.toBe("pass"); expect(result.dmarc.status).not.toBe("pass");
    expect(result.limitations).toContain("partial_signature_coverage");
  });
  it("does not pass DMARC for duplicate From fields", async () => {
    const result = await verifyEmailAuthentication(await signed(mail("From: Attacker <attacker@unrelated.org>\r\n")), undefined, resolver);
    expect(result.dmarc.status).not.toBe("pass");
  });
  it("bounds ARC work before DNS or signature verification", async () => {
    const resolve = vi.fn(resolver);
    const result = await verifyEmailAuthentication(mail("ARC-Seal: i=1\r\n".repeat(11)), undefined, resolve);
    expect(resolve).not.toHaveBeenCalled(); expect(result.limitations).toContain("authentication_limits");
  });
  it("keeps analysis available after a bounded DNS timeout without claiming authentication passed", async () => {
    const raw = await signed(); vi.useFakeTimers();
    const pending = verifyEmailAuthentication(raw, undefined, () => new Promise(() => {}));
    await vi.advanceTimersByTimeAsync(8000);
    const result = await pending;
    expect(result.dkim.status).toBe("not_verifiable"); expect(result.limitations).toContain("authentication_unavailable");
  });
  it("propagates caller cancellation", async () => {
    const controller = new AbortController(); controller.abort(new Error("cancelled"));
    await expect(verifyEmailAuthentication(mail(), controller.signal, resolver)).rejects.toThrow("cancelled");
  });
});
