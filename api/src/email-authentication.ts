import { Resolver } from "node:dns/promises";
import { domainToASCII } from "node:url";
import { dkimVerify } from "mailauth/lib/dkim/verify";
import { arc } from "mailauth/lib/arc";
import { dmarc } from "mailauth/lib/dmarc";
import type { DNSResolver } from "mailauth";
import { withDeadline } from "./runtime-deadline.js";

export const EMAIL_AUTH_HELP_URL = "https://support.google.com/mail/answer/180707";
type AuthStatus = "pass" | "fail" | "softfail" | "neutral" | "none" | "temperror" | "permerror" | "not_verifiable";
type AuthCheck = { status: AuthStatus; source: "dns_signature" | "signed_provider" | "unavailable"; domain?: string };
export type EmailAuthentication = {
  spf: AuthCheck; dkim: AuthCheck; dmarc: AuthCheck;
  provider?: "google" | "microsoft" | "yahoo";
  limitations: string[];
  helpUrl: typeof EMAIL_AUTH_HELP_URL;
};
const unknown = (): AuthCheck => ({ status: "not_verifiable", source: "unavailable" });
const empty = (): EmailAuthentication => ({ spf: unknown(), dkim: unknown(), dmarc: unknown(), limitations: ["smtp_context_unavailable"], helpUrl: EMAIL_AUTH_HELP_URL });
const status = (value: unknown): AuthStatus | undefined => typeof value === "string" && ["pass", "fail", "softfail", "neutral", "none", "temperror", "permerror"].includes(value) ? value as AuthStatus : undefined;
const domain = (value: unknown): string | undefined => {
  if (typeof value !== "string") return;
  const ascii = domainToASCII(value.toLowerCase().replace(/\.$/, ""));
  return ascii.length <= 253 && /^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$/.test(ascii) ? ascii : undefined;
};
const trustedSealers: Record<string, { provider: "google" | "microsoft" | "yahoo"; suffixes: string[] }> = {
  "google.com": { provider: "google", suffixes: ["google.com"] },
  "microsoft.com": { provider: "microsoft", suffixes: ["microsoft.com", "outlook.com"] },
  "yahoo.com": { provider: "yahoo", suffixes: ["yahoo.com"] },
};

/** No imported Received/Authentication-Results field establishes a trust boundary. */
export async function verifyEmailAuthentication(raw: Buffer, signal?: AbortSignal, testResolver?: DNSResolver): Promise<EmailAuthentication> {
  const fallback = empty();
  if (signal?.aborted) signal.throwIfAborted();
  const header = raw.subarray(0, Math.min(raw.length, 64_000)).toString("latin1").split(/\r?\n\r?\n/, 1)[0];
  // Bound signature work before the library parses the ARC chain (which otherwise allows 50 sets).
  if ((header.match(/^ARC-Seal:/gim)?.length ?? 0) > 10) return { ...fallback, limitations: [...fallback.limitations, "authentication_limits"] };
  const dns = new Resolver({ timeout: 1500, tries: 1 });
  try {
    return await withDeadline(async activeSignal => {
      let queries = 0;
      const resolve: DNSResolver = async (name, type) => {
        activeSignal.throwIfAborted();
        const dnsName = name.toLowerCase().replace(/\.$/, "");
        if (++queries > 24 || dnsName.length > 253 || !/^(?:[a-z0-9_][a-z0-9_-]{0,62}\.)+[a-z]{2,63}$/.test(dnsName) || /\.(?:localhost|local|internal|invalid|test)$/i.test(dnsName) || !["TXT", "A", "AAAA", "MX"].includes(type)) throw Object.assign(new Error("DNS check unavailable"), { code: "ETIMEOUT" });
        return testResolver ? testResolver(name, type) : await dns.resolve(name, type) as string[][] | string[];
      };
      const verified = await dkimVerify(raw, { resolver: resolve, strict: true, rejectRsaSha1: true, minBitLength: 1024, maxSignatures: 5 });
      activeSignal.throwIfAborted();
      const result = empty();
      const wholeSignatures = verified.results.filter(item => item.status.result === "pass" && !item.status.testing && !item.canonBodyLengthLimited && domain(item.signingDomain));
      const passed = wholeSignatures[0];
      if (passed) result.dkim = { status: "pass", source: "dns_signature", domain: domain(passed.signingDomain) };
      else {
        const codes = verified.results.map(item => status(item.status.result));
        const code = codes.includes("temperror") ? "temperror" : codes.includes("fail") ? "fail" : codes.includes("permerror") ? "permerror" : codes.every(value => value === "none") ? "none" : "not_verifiable";
        result.dkim = { status: code, source: "dns_signature" };
      }
      if (verified.results.some(item => item.canonBodyLengthLimited)) result.limitations.push("partial_signature_coverage");
      const arcResult = await arc(verified.arc ?? { chain: false }, { resolver: resolve, strict: true, minBitLength: 1024 });
      const last = Array.isArray(arcResult.chain) ? arcResult.chain.at(-1) : undefined;
      const sealDomain = domain(last?.["arc-seal"]?.parsed?.d?.value);
      const trusted = sealDomain ? trustedSealers[sealDomain] : undefined;
      const assertions = arcResult.authenticationResults;
      const mta = domain(assertions?.mta);
      // The newest seal AND message signature must belong to the trusted provider.
      const trustedArc = arcResult.status.result === "pass" && trusted && mta &&
        trusted.suffixes.some(suffix => mta === suffix || mta.endsWith(`.${suffix}`)) &&
        arcResult.signature && domain(arcResult.signature.signingDomain) === sealDomain &&
        !arcResult.signature.canonBodyLengthLimited && !arcResult.signature.status.testing;
      if (trustedArc) {
        result.provider = trusted.provider;
        const spfStatus = status(assertions?.spf?.result);
        if (spfStatus) {
          result.spf = { status: spfStatus, source: "signed_provider" };
          result.limitations = result.limitations.filter(value => value !== "smtp_context_unavailable");
        }
      }
      // Never use untrusted Return-Path, Received IPs or imported spf=pass for DMARC.
      const localDmarc = await dmarc({ headerFrom: verified.headerFrom, fromFields: verified.fromFields,
        fromSyntax: verified.fromSyntax, spfDomains: [], dkimDomains: wholeSignatures.map(item => ({ domain: item.signingDomain!, id: item.id })),
        resolver: resolve, strict: true });
      if (localDmarc && localDmarc.status.result === "pass") result.dmarc = { status: "pass", source: "dns_signature", domain: domain(localDmarc.status.header?.from) };
      else if (trustedArc && verified.headerFrom?.length === 1 && verified.fromFields === 1) {
        const fromDomain = domain(verified.headerFrom[0].slice(verified.headerFrom[0].lastIndexOf("@") + 1));
        const claimedDomain = domain(assertions?.dmarc?.header?.from);
        const dmarcStatus = status(assertions?.dmarc?.result);
        if (dmarcStatus && fromDomain && claimedDomain === fromDomain) result.dmarc = { status: dmarcStatus, source: "signed_provider", domain: fromDomain };
      }
      if (result.dmarc.source === "unavailable" && localDmarc && ["none", "temperror", "permerror"].includes(localDmarc.status.result)) {
        result.dmarc = { status: status(localDmarc.status.result)!, source: "dns_signature" };
      }
      if (result.dmarc.status === "not_verifiable") result.limitations.push("dmarc_incomplete");
      activeSignal.throwIfAborted();
      return result;
    }, { signal, timeoutMs: 8_000 }, "Email authentication");
  } catch {
    if (signal?.aborted) signal.throwIfAborted();
    return { ...fallback, limitations: [...fallback.limitations, "authentication_unavailable"] };
  } finally { dns.cancel(); }
}
