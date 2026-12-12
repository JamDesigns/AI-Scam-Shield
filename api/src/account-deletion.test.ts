import { describe, expect, it, vi } from 'vitest';
import { requestAccountDeletion, createAccountDeletionWorker } from './account-deletion.js';

const identity = { issuer: 'issuer', subject: 'owner-subject', authenticatedAt: 1 };
function database(options: { busy?: boolean; device?: string; account?: boolean } = {}) {
  const query = vi.fn(async (sql: string) => {
    if (sql.includes('SELECT id, identity_issuer')) return { rows: options.account === false ? [] : [{ id: 'owner' }] };
    if (sql.includes("status='processing'")) return { rows: [], rowCount: options.busy ? 1 : 0 };
    if (sql.startsWith('SELECT id FROM devices')) return { rows: [{ id: options.device ?? 'installation' }, { id: 'second-phone' }] };
    return { rows: [], rowCount: 1 };
  });
  const release = vi.fn();
  return { query, release, pool: { connect: async () => ({ query, release }) } as never };
}
describe('account deletion ownership and transactional revocation', () => {
  it('refuses a different installation without revoking anyone', async () => {
    const db = database({ device: 'other' });
    await expect(requestAccountDeletion(db.pool, 'installation', identity)).rejects.toThrow('device_account_conflict');
    expect(db.query.mock.calls.some(([sql]) => sql.includes('UPDATE devices'))).toBe(false);
    expect(db.query).toHaveBeenCalledWith('ROLLBACK');
  });
  it('refuses an unknown principal', async () => {
    const db = database({ account: false });
    await expect(requestAccountDeletion(db.pool, 'installation', identity)).rejects.toThrow('account_required');
  });
  it('waits for a running scan and leaves sessions intact', async () => {
    const db = database({ busy: true });
    await expect(requestAccountDeletion(db.pool, 'installation', identity)).rejects.toThrow('scan_in_progress');
    expect(db.query.mock.calls.some(([sql]) => sql.includes('UPDATE devices'))).toBe(false);
  });
  it('records durable cleanup and revokes every linked session before accepting', async () => {
    const db = database();
    const result = await requestAccountDeletion(db.pool, 'installation', identity);
    expect(result).toMatchObject({ accepted: true, status: 'deletion_pending', subscriptionsCancelled: false });
    const sql = db.query.mock.calls.map(([text]) => text).join('\n');
    expect(sql).toContain('INSERT INTO account_deletion_jobs');
    expect(sql).toContain('auth_token_hash=NULL WHERE account_id=$1');
    expect(db.query.mock.calls.at(-1)).toEqual(['COMMIT']);
    expect(db.release).toHaveBeenCalledOnce();
  });
});
describe('durable provider cleanup', () => {
  it('retains the job on provider failure with a sanitized retry code', async () => {
    const query = vi.fn(async (sql: string) => sql.startsWith('WITH candidate')
      ? { rows: [{ account_id: 'owner', revenuecat_ids: ['owner'], next_customer: 0, firebase_deleted: false }] }
      : { rows: [], rowCount: 1 });
    const onRetry = vi.fn();
    const firebase = vi.fn();
    const worker = createAccountDeletionWorker({ query } as never, {
      deleteCustomer: async () => { throw Error('confidential provider details'); }, deleteFirebaseUser: firebase,
    }, onRetry);
    await worker.tick();
    expect(firebase).not.toHaveBeenCalled();
    expect(query.mock.calls.map(([sql]) => sql).join('\n')).toContain('last_error=$3');
    expect(query).toHaveBeenLastCalledWith(expect.any(String), ['owner', expect.any(String), 'deletion_step_unavailable']);
    expect(query.mock.calls.map(([sql]) => sql).join('\n')).not.toContain('confidential');
    expect(onRetry).toHaveBeenCalledOnce();
    expect(onRetry).toHaveBeenCalledWith({ stage: 'revenuecat', status: 'retry', code: 'deletion_step_unavailable' });
    await worker.stop();
  });
  it.each([
    ['revenuecat', 0, false, 'customer_deletion_http_403'],
    ['firebase', 1, false, 'identity_deletion_unavailable'],
  ] as const)('reports only fixed diagnostics for %s failures', async (stage, nextCustomer, firebaseDeleted, code) => {
    const query = vi.fn(async (sql: string) => {
      if (sql.startsWith('WITH candidate')) return { rows: [{ account_id: 'private-owner', revenuecat_ids: ['private-owner'], next_customer: nextCustomer, firebase_deleted: firebaseDeleted }] };
      if (sql.startsWith('SELECT identity_subject')) return { rows: [{ identity_subject: 'private-subject' }] };
      return { rows: [], rowCount: 1 };
    });
    const fail = async () => { throw Error(code); };
    const onRetry = vi.fn();
    const onProgress = vi.fn();
    const worker = createAccountDeletionWorker({ query } as never, { deleteCustomer: fail, deleteFirebaseUser: fail }, onRetry, onProgress);
    await worker.tick();
    expect(onRetry).toHaveBeenCalledWith({ stage, status: 'retry', code });
    expect(JSON.stringify(onRetry.mock.calls)).not.toContain('private-');
    expect(onProgress).not.toHaveBeenCalled();
    await worker.stop();
  });
  it('reports provider completion only after recording progress', async () => {
    const query = vi.fn(async (sql: string) => sql.startsWith('WITH candidate')
      ? { rows: [{ account_id: 'private-owner', revenuecat_ids: ['private-owner'], next_customer: 0, firebase_deleted: false }] }
      : { rows: [], rowCount: 1 });
    const onProgress = vi.fn();
    const worker = createAccountDeletionWorker({ query } as never, { deleteCustomer: vi.fn(), deleteFirebaseUser: vi.fn() }, undefined, onProgress);
    await worker.tick();
    expect(query).toHaveBeenCalledTimes(2);
    expect(onProgress).toHaveBeenCalledWith({ stage: 'revenuecat', status: 'completed' });
    expect(JSON.stringify(onProgress.mock.calls)).not.toContain('private-');
    await worker.stop();
  });
  it('does not overlap ticks on the same worker', async () => {
    let release!: () => void;
    const blocked = new Promise<void>(resolve => { release = resolve; });
    const query = vi.fn(async () => { await blocked; return { rows: [] }; });
    const worker = createAccountDeletionWorker({ query } as never, { deleteCustomer: vi.fn(), deleteFirebaseUser: vi.fn() });
    const one = worker.tick(); const two = worker.tick();
    expect(query).toHaveBeenCalledOnce();
    release(); await Promise.all([one, two]); await worker.stop();
  });
});
