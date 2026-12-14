import { describe, expect, it, vi } from 'vitest';
import { Timestamp } from 'firebase-admin/firestore';
import { createDeletionLedger, createFirestoreDeletionLedger, DELETION_LEDGER_COLLECTION } from './deletion-ledger.js';
import { createAccountDeletionWorker } from './account-deletion.js';

const id = '00000000-0000-4000-8000-000000000001';
const device = '00000000-0000-4000-8000-000000000002';
const acceptedAt = new Date('2026-12-14T10:00:00Z');

function storage() {
  const set = vi.fn(async () => {}), update = vi.fn(async () => {});
  const create = vi.fn(async () => {});
  const read = vi.fn(async () => ({ data: () => ({ schemaVersion: 1, startedAt: Timestamp.fromMillis(1) }) }));
  const doc = vi.fn(() => ({ set, update, create, get: read }));
  const snapshot = { empty: false, docs: [{ id, ref: { id }, updateTime: Timestamp.fromMillis(1) }] };
  const get = vi.fn(async () => snapshot);
  const where = vi.fn(() => ({ limit: vi.fn(() => ({ get })) }));
  const collection = vi.fn(() => ({ doc, where }));
  const remove = vi.fn(), commit = vi.fn(async () => {});
  const batch = vi.fn(() => ({ delete: remove, commit }));
  return { store: { collection, batch } as never, set, update, create, read, doc, where, remove, commit };
}

describe('minimal independent deletion ledger', () => {
  it('creates a baseline once and verifies write access without user data', async () => {
    const db = storage();
    await createDeletionLedger(db.store, vi.fn()).initialize();
    expect(db.doc).toHaveBeenCalledWith('baseline');
    expect(Object.keys(db.create.mock.calls[0][0]).sort()).toEqual(['schemaVersion', 'startedAt']);
    expect(db.update).toHaveBeenCalledWith(expect.objectContaining({ lastProbeAt: expect.anything() }));
  });
  it('preserves the original baseline across restarts', async () => {
    const db = storage();
    db.create.mockRejectedValueOnce(Object.assign(Error('already exists'), { code: 6 }));
    await createDeletionLedger(db.store, vi.fn()).initialize();
    expect(Object.keys(db.update.mock.calls[0][0])).toEqual(['lastProbeAt']);
  });
  it('fails initialization on a denied write rather than claiming readiness', async () => {
    const db = storage();
    db.create.mockRejectedValueOnce(Object.assign(Error('denied'), { code: 7 }));
    await expect(createDeletionLedger(db.store, vi.fn()).initialize()).rejects.toThrow();
    expect(db.update).not.toHaveBeenCalled();
  });
  it('is opt-in and does not initialize an app or client when disabled', () => {
    expect(createFirestoreDeletionLedger({ enabled: false, absentAccounts: vi.fn() })).toBeNull();
    expect(createFirestoreDeletionLedger({ enabled: true, projectId: 'missing-app', absentAccounts: vi.fn() })).toBeNull();
  });
  it('stores only replay identifiers, acceptance and server audit timestamps', async () => {
    const db = storage();
    const ledger = createDeletionLedger(db.store, vi.fn());
    await ledger.record({ accountId: id, deviceIds: [device], acceptedAt,
      email: 'must-not-copy@example.invalid', accessToken: 'must-not-copy-secret' } as never);
    expect(db.store.collection).toHaveBeenCalledWith(DELETION_LEDGER_COLLECTION);
    expect(db.doc).toHaveBeenCalledWith(id);
    expect(Object.keys(db.set.mock.calls[0][0]).sort()).toEqual(['acceptedAt', 'accountId', 'cleanupPreparedAt', 'deviceIds', 'recordedAt', 'schemaVersion']);
    expect(JSON.stringify(db.set.mock.calls)).not.toContain('must-not-copy');
    expect(db.set).toHaveBeenCalledWith(expect.objectContaining({ acceptedAt: acceptedAt.toISOString(), accountId: id }), { merge: true });
  });
  it('rejects invalid identifiers before writing', async () => {
    const db = storage();
    await expect(createDeletionLedger(db.store, vi.fn()).record({ accountId: 'bad', deviceIds: [device], acceptedAt })).rejects.toThrow();
    expect(db.set).not.toHaveBeenCalled();
  });
  it('retains the record if the primary account is still present', async () => {
    const db = storage();
    const absent = vi.fn(async () => new Set<string>());
    expect(await createDeletionLedger(db.store, absent).prune()).toBe(0);
    expect(absent).toHaveBeenCalledWith([id]);
    expect(db.remove).not.toHaveBeenCalled();
    expect(db.commit).not.toHaveBeenCalled();
  });
  it('does not remove records when primary verification is unavailable', async () => {
    const db = storage();
    await expect(createDeletionLedger(db.store, async () => { throw Error('offline'); }).prune()).rejects.toThrow();
    expect(db.remove).not.toHaveBeenCalled();
  });
  it('uses a bounded 30-day query and version precondition for retired accounts', async () => {
    const db = storage();
    const now = Date.parse('2026-12-14T12:00:00Z');
    expect(await createDeletionLedger(db.store, async () => new Set([id]), () => now).prune()).toBe(1);
    expect(db.where).toHaveBeenCalledWith('cleanupPreparedAt', '<=', Timestamp.fromMillis(now - 30 * 86400000));
    expect(db.remove).toHaveBeenCalledWith({ id }, { lastUpdateTime: Timestamp.fromMillis(1) });
    expect(db.commit).toHaveBeenCalledOnce();
  });
});

function jobPool(nextCustomer = 0, firebaseDeleted = false) {
  const order: string[] = [];
  const query = vi.fn(async (sql: string) => {
    order.push(sql);
    if (sql.startsWith('WITH candidate')) return { rows: [{ account_id: id, revenuecat_ids: [id, device], next_customer: nextCustomer,
      firebase_deleted: firebaseDeleted, created_at: acceptedAt }], rowCount: 1 };
    if (sql.startsWith('SELECT identity_subject')) return { rows: [{ identity_subject: 'private-subject' }], rowCount: 1 };
    return { rows: [{ account_id: id }], rowCount: 1 };
  });
  const release = vi.fn();
  const pool = { query, connect: async () => ({ query, release }) } as never;
  return { pool, query, order };
}

describe('deletion worker ledger barrier', () => {
  it('does not call providers if the ledger write fails and retains a sanitized retry', async () => {
    const db = jobPool();
    const providers = { deleteCustomer: vi.fn(), deleteFirebaseUser: vi.fn() };
    const retry = vi.fn();
    const ledger = { record: vi.fn(async () => { throw Error('private credential / provider body'); }), prepareCleanup: vi.fn(), prune: vi.fn() };
    const worker = createAccountDeletionWorker(db.pool, providers, retry, undefined, ledger);
    await worker.tick();
    expect(providers.deleteCustomer).not.toHaveBeenCalled();
    expect(providers.deleteFirebaseUser).not.toHaveBeenCalled();
    expect(retry).toHaveBeenCalledWith({ stage: 'recovery_ledger', status: 'retry', code: 'recovery_ledger_unavailable' });
    expect(JSON.stringify(retry.mock.calls)).not.toContain('private');
    expect(db.query).toHaveBeenLastCalledWith(expect.stringContaining("INTERVAL '5 minutes'"), [id, expect.any(String), 'recovery_ledger_unavailable']);
  });
  it('mirrors the original accepted request before provider deletion', async () => {
    const db = jobPool();
    const ledger = { record: vi.fn(async () => { db.order.push('ledger'); }), prepareCleanup: vi.fn(), prune: vi.fn() };
    const providers = { deleteCustomer: vi.fn(async () => { db.order.push('provider'); }), deleteFirebaseUser: vi.fn() };
    await createAccountDeletionWorker(db.pool, providers, undefined, undefined, ledger).tick();
    expect(ledger.record).toHaveBeenCalledWith({ accountId: id, deviceIds: [device], acceptedAt });
    expect(db.order.indexOf('ledger')).toBeLessThan(db.order.indexOf('provider'));
  });
  it('rolls back SQL cleanup if retention preparation fails', async () => {
    const db = jobPool(2, true);
    const ledger = { record: vi.fn(), prepareCleanup: vi.fn(async () => { throw Error('offline'); }), prune: vi.fn() };
    const retry = vi.fn();
    await createAccountDeletionWorker(db.pool, { deleteCustomer: vi.fn(), deleteFirebaseUser: vi.fn() }, retry, undefined, ledger).tick();
    expect(db.order).toContain('ROLLBACK');
    expect(db.order).not.toContain('COMMIT');
    expect(retry).toHaveBeenCalledWith(expect.objectContaining({ stage: 'recovery_ledger' }));
  });
  it('only commits cleanup after its independent record is acknowledged', async () => {
    const db = jobPool(2, true);
    const ledger = { record: vi.fn(), prepareCleanup: vi.fn(async () => { db.order.push('ledger-prepared'); }), prune: vi.fn() };
    await createAccountDeletionWorker(db.pool, { deleteCustomer: vi.fn(), deleteFirebaseUser: vi.fn() }, undefined, undefined, ledger).tick();
    expect(db.order.indexOf('ledger-prepared')).toBeLessThan(db.order.indexOf('COMMIT'));
  });
});
