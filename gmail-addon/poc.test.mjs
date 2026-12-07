import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import test from 'node:test';
import vm from 'node:vm';

const source = await readFile(new URL('./Code.gs', import.meta.url), 'utf8');
const manifest = JSON.parse(await readFile(new URL('./appsscript.json', import.meta.url), 'utf8'));
const fixture = await readFile(new URL('./fixtures/indexfixture.eml', import.meta.url), 'utf8');
const plainFixture = await readFile(new URL('./fixtures/plainfixture.eml', import.meta.url), 'utf8');
const contextId = 'synthetic-current-message';
const eventToken = 'synthetic-current-message-token';
const event = { gmail: { messageId: contextId, accessToken: eventToken } };

function harness(raw = fixture, options = {}) {
  const reads = [];
  let tokenSet = false;
  let blockedCalls = 0;
  const forbidden = () => { blockedCalls++; throw new Error('Forbidden capability'); };
  const object = (type, setters = {}) => ({
    type,
    ...Object.fromEntries(Object.entries(setters).map(([method, property]) => [method, function(value) { this[property] = value; return this; }])),
    build() { return this; },
  });
  const CardService = {
    newCardHeader: () => object('header', { setTitle: 'title' }),
    newCardSection: () => ({ ...object('section'), widgets: [], addWidget(value) { this.widgets.push(value); return this; } }),
    newTextParagraph: () => object('paragraph', { setText: 'text' }),
    newTextButton: () => object('button', { setText: 'text', setOnClickAction: 'action' }),
    newAction: () => object('action', { setFunctionName: 'functionName' }),
    newCardBuilder: () => ({ ...object('card', { setHeader: 'header' }), sections: [], addSection(value) { this.sections.push(value); return this; } }),
    newNavigation: () => object('navigation', { updateCard: 'card' }),
    newActionResponseBuilder: () => object('response', { setNavigation: 'navigation' }),
  };
  const GmailApp = new Proxy({
    setCurrentMessageAccessToken(token) {
      reads.push('activateCurrentMessage');
      assert.equal(token, eventToken);
      if (options.activateFailure) throw new Error('Sensitive platform error: ' + fixture + eventToken);
      tokenSet = true;
    },
    getMessageById(id) {
      assert.equal(tokenSet, true, 'must activate the temporary token first');
      assert.equal(id, contextId, 'must only read the ID from the trusted Gmail event');
      reads.push('currentMessageOnly');
      return new Proxy({ getRawContent() {
        reads.push('raw');
        if (options.readFailure) throw new Error('Sensitive platform error: ' + fixture + eventToken);
        return raw;
      } }, { get(target, property) { return property in target ? target[property] : forbidden; } });
    },
  }, { get(target, property) { return property in target ? target[property] : forbidden; } });
  const sandbox = vm.createContext({ CardService, GmailApp,
    Utilities: { newBlob(value) { return { getBytes: () => Buffer.from(value, 'utf8') }; } },
    Logger: { log: forbidden }, console: { log: forbidden, error: forbidden, warn: forbidden },
    UrlFetchApp: { fetch: forbidden }, PropertiesService: { getUserProperties: forbidden, getScriptProperties: forbidden },
    CacheService: { getUserCache: forbidden, getScriptCache: forbidden }, DriveApp: { createFile: forbidden },
    ScriptApp: { getOAuthToken: forbidden, getIdentityToken: forbidden },
  });
  vm.runInContext(source, sandbox, { timeout: 1000 });
  return { sandbox, reads, blockedCalls: () => blockedCalls };
}

const outputCard = response => response.navigation.card;
const outputText = response => outputCard(response).sections.flatMap(section => section.widgets).find(widget => widget.type === 'paragraph').text;

test('manifest grants only current-message action reading and add-on execution', () => {
  assert.deepEqual(manifest.oauthScopes, [
    'https://www.googleapis.com/auth/gmail.addons.execute',
    'https://www.googleapis.com/auth/gmail.addons.current.message.action',
  ]);
  assert.equal(manifest.exceptionLogging, 'NONE');
  assert.equal(manifest.addOns.gmail.contextualTriggers[0].onTriggerFunction, 'onGmailMessageOpen');
  assert.deepEqual(Object.keys(manifest.addOns), ['common', 'gmail']);
});

test('Gmail contextual trigger matches the official manifest field names, not compose or homepage fields', () => {
  // Google ContextualTrigger contract: https://developers.google.com/apps-script/manifest/gmail-addons#contextualtrigger
  // runFunction belongs to SelectAction, not ContextualTrigger.
  assert.equal(manifest.addOns.gmail.contextualTriggers.length, 1);
  const trigger = manifest.addOns.gmail.contextualTriggers[0];
  assert.deepEqual(Object.keys(trigger).sort(), ['onTriggerFunction', 'unconditional']);
  assert.deepEqual(trigger.unconditional, {});
  assert.equal(typeof trigger.onTriggerFunction, 'string');
  const probe = harness();
  assert.equal(typeof probe.sandbox[trigger.onTriggerFunction], 'function');
  probe.sandbox[trigger.onTriggerFunction](event);
  assert.deepEqual(probe.reads, []);
});

test('opening the contextual card never reads any Gmail data', () => {
  const probe = harness();
  const card = probe.sandbox.onGmailMessageOpen(event);
  assert.deepEqual(probe.reads, []);
  assert.equal(card.sections[0].widgets.at(-1).action.functionName, 'testCurrentMessageRaw');
  assert.equal(probe.blockedCalls(), 0);
  assert.equal(JSON.stringify(card).includes(eventToken), false);
  assert.equal(JSON.stringify(card).includes(contextId), false);
});

test('explicit action reads only the event message and returns three derived values', () => {
  const probe = harness();
  const response = probe.sandbox.testCurrentMessageRaw(event);
  assert.deepEqual(probe.reads, ['activateCurrentMessage', 'currentMessageOnly', 'raw']);
  assert.equal(outputText(response), `byteCount: ${Buffer.byteLength(fixture)}<br>hasMime: true<br>hasHTML: true`);
  assert.equal(probe.blockedCalls(), 0);
  for (const secret of [eventToken, contextId, 'sender@example.invalid', 'Synthetic preheader', fixture]) assert.equal(JSON.stringify(response).includes(secret), false);
});

test('action and form parameters cannot substitute a different message ID', () => {
  const probe = harness();
  probe.sandbox.testCurrentMessageRaw({ ...event, parameters: { messageId: 'other-message' },
    commonEventObject: { parameters: { messageId: 'other-message' }, formInputs: { messageId: 'other-message' } } });
  assert.deepEqual(probe.reads, ['activateCurrentMessage', 'currentMessageOnly', 'raw']);
  assert.equal(probe.blockedCalls(), 0);
});

test('mailbox list/search/thread helpers are unavailable to the probe', () => {
  const probe = harness();
  for (const helper of ['getInboxThreads', 'search', 'getThreads', 'getUserLabels']) {
    assert.throws(() => probe.sandbox.GmailApp[helper](), /Forbidden capability/);
  }
  assert.deepEqual(probe.reads, []);
});

test('plain text has no HTML flag and byte count uses UTF-8 bytes', () => {
  const probe = harness(plainFixture + '\nMensaje sintético: á€');
  const response = probe.sandbox.testCurrentMessageRaw(event);
  assert.match(outputText(response), new RegExp(`^byteCount: ${Buffer.byteLength(plainFixture + '\nMensaje sintético: á€')}<br>hasMime: true<br>hasHTML: false$`));
});

test('a simple RFC822 message without MIME headers has neither flag', () => {
  const raw = 'From: synthetic@example.invalid\r\nSubject: Synthetic\r\n\r\nPlain';
  const probe = harness(raw);
  assert.equal(outputText(probe.sandbox.testCurrentMessageRaw(event)), `byteCount: ${Buffer.byteLength(raw)}<br>hasMime: false<br>hasHTML: false`);
});

test('missing Gmail context fails without touching Gmail', () => {
  for (const invalid of [undefined, {}, { gmail: {} }, { gmail: { messageId: contextId } }, { gmail: { accessToken: eventToken } }]) {
    const probe = harness();
    assert.equal(outputText(probe.sandbox.testCurrentMessageRaw(invalid)), 'NO_GMAIL_CONTEXT');
    assert.deepEqual(probe.reads, []);
  }
});

test('permission failures are fixed errors with no broad-token fallback or leaked data', () => {
  for (const options of [{ activateFailure: true }, { readFailure: true }]) {
    const probe = harness(fixture, options);
    const response = probe.sandbox.testCurrentMessageRaw(event);
    assert.equal(outputText(response), 'RAW_READ_FAILED');
    assert.equal(probe.blockedCalls(), 0);
    assert.equal(JSON.stringify(response).includes(eventToken), false);
    assert.equal(JSON.stringify(response).includes(fixture), false);
  }
});

test('empty or missing raw content fails with a fixed result', () => {
  for (const raw of ['', null, undefined, {}]) {
    const probe = harness(raw === undefined ? null : raw);
    assert.equal(outputText(probe.sandbox.testCurrentMessageRaw(event)), 'RAW_UNAVAILABLE');
    assert.equal(probe.blockedCalls(), 0);
  }
});

test('both character and actual byte limits reject oversized originals', () => {
  for (const raw of ['x'.repeat(5 * 1024 * 1024 + 1), '€'.repeat(2 * 1024 * 1024)]) {
    const probe = harness(raw);
    assert.equal(outputText(probe.sandbox.testCurrentMessageRaw(event)), 'RAW_TOO_LARGE');
    assert.equal(probe.blockedCalls(), 0);
  }
});

test('each new context remains unread until its explicit action', () => {
  const probe = harness();
  probe.sandbox.testCurrentMessageRaw(event);
  const priorReads = [...probe.reads];
  probe.sandbox.onGmailMessageOpen({ gmail: { messageId: 'different-context', accessToken: 'different-token' } });
  assert.deepEqual(probe.reads, priorReads);
});

test('explicit privacy notice remains immediately before the action on initial, success and error cards', () => {
  const notice = 'Leeremos el original de este mensaje solo para esta prueba, sin analizarlo, guardarlo ni enviarlo a nuestra API/IA.';
  const probe = harness();
  const cards = [probe.sandbox.onGmailMessageOpen(event),
    outputCard(probe.sandbox.testCurrentMessageRaw(event)),
    outputCard(probe.sandbox.testCurrentMessageRaw({}))];
  for (const card of cards) {
    const widgets = card.sections[0].widgets;
    assert.equal(widgets.at(-2).type, 'paragraph');
    assert.equal(widgets.at(-2).text, notice);
    assert.equal(widgets.at(-1).type, 'button');
  }
});

test('source cannot persist, fetch, log, search or upgrade Gmail authorization', () => {
  assert.doesNotMatch(source, /(?:Logger|console|UrlFetchApp|PropertiesService|CacheService|DriveApp|ScriptApp)\s*\./);
  assert.doesNotMatch(source, /(?:GmailApp\s*\.\s*(?:getInboxThreads|search|getThreads)|\.getThread\s*\(|\.getMessages\s*\(|\.getPlainBody\s*\(|\.getBody\s*\(|gmail\.readonly|mail\.google\.com|current\.message\.readonly|current\.message\.metadata)/);
});
