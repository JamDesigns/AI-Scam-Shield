import { getApps } from 'firebase-admin/app';
import { FieldValue, Timestamp, getFirestore, type Firestore } from 'firebase-admin/firestore';
import { withDeadline } from './runtime-deadline.js';

export type DeletionLedgerEntry = { accountId: string; deviceIds: string[]; acceptedAt: Date };
export type DeletionLedger = {
  initialize(): Promise<void>;
  record(entry: DeletionLedgerEntry): Promise<void>;
  prepareCleanup(accountId: string): Promise<void>;
  prune(): Promise<number>;
};
export const DELETION_LEDGER_COLLECTION = 'recovery_deletions_v1';
export const DELETION_LEDGER_RETENTION_DAYS = 30;
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** No content, names, email, Firebase subject, bearer tokens or provider keys. */
export function createDeletionLedger(store: Pick<Firestore, 'collection' | 'batch'>,
  absentAccounts: (ids: string[]) => Promise<Set<string>>, now: () => number = Date.now): DeletionLedger {
  const collection = store.collection(DELETION_LEDGER_COLLECTION);
  let initialized = false;
  let initializing: Promise<void> | null = null;
  const initialize = async () => {
    if (initialized) return;
    if (!initializing) {
      initializing = withDeadline(async () => {
        const baseline = store.collection('recovery_ledger_control').doc('baseline');
        try { await baseline.create({ schemaVersion: 1, startedAt: FieldValue.serverTimestamp() }); }
        catch (error) { if ((error as { code?: number }).code !== 6) throw error; }
        const existing = await baseline.get();
        if (existing.data()?.schemaVersion !== 1 || !existing.data()?.startedAt?.toDate) throw Error('recovery_ledger_unavailable');
        await baseline.update({ lastProbeAt: FieldValue.serverTimestamp() });
      }, {}, 'Deletion ledger initialization', 15000).then(() => { initialized = true; }).finally(() => { initializing = null; });
    }
    await initializing;
  };
  return {
    initialize,
    async record(entry) {
      if (!uuid.test(entry.accountId) || !Array.isArray(entry.deviceIds) || entry.deviceIds.length > 1000
          || entry.deviceIds.some(id => !uuid.test(id)) || !Number.isFinite(entry.acceptedAt?.getTime())) {
        throw Error('recovery_ledger_unavailable');
      }
      await initialize();
      await withDeadline(async () => {
        await collection.doc(entry.accountId).set({ schemaVersion: 1, accountId: entry.accountId,
          deviceIds: entry.deviceIds.length ? FieldValue.arrayUnion(...new Set(entry.deviceIds)) : [],
          acceptedAt: entry.acceptedAt.toISOString(), recordedAt: FieldValue.serverTimestamp(),
          // A retried local job is not yet eligible for ledger removal.
          cleanupPreparedAt: FieldValue.delete() }, { merge: true });
      }, {}, 'Deletion ledger write', 15000);
    },
    async prepareCleanup(accountId) {
      if (!uuid.test(accountId)) throw Error('recovery_ledger_unavailable');
      await initialize();
      // This marks a prepared SQL transaction, NOT proof that its COMMIT succeeded.
      await withDeadline(async () => { await collection.doc(accountId).update({ cleanupPreparedAt: FieldValue.serverTimestamp() }); },
        {}, 'Deletion ledger cleanup preparation', 15000);
    },
    async prune() {
      await initialize();
      const cutoff = Timestamp.fromMillis(now() - DELETION_LEDGER_RETENTION_DAYS * 86400000);
      return withDeadline(async () => {
        const snapshot = await collection.where('cleanupPreparedAt', '<=', cutoff).limit(100).get();
        if (snapshot.empty) return 0;
        const ids = snapshot.docs.map(doc => doc.id);
        if (ids.some(id => !uuid.test(id))) throw Error('recovery_ledger_unavailable');
        // Never expire a tombstone if the primary account still exists or cannot be checked.
        const retired = await absentAccounts(ids);
        const batch = store.batch();
        let count = 0;
        for (const doc of snapshot.docs) if (retired.has(doc.id)) {
          batch.delete(doc.ref, { lastUpdateTime: doc.updateTime });
          count++;
        }
        if (count) await batch.commit();
        return count;
      }, {}, 'Deletion ledger retention', 15000);
    },
  };
}

export function createFirestoreDeletionLedger(options: {
  enabled: boolean; projectId?: string; absentAccounts: (ids: string[]) => Promise<Set<string>>;
}): DeletionLedger | null {
  if (!options.enabled) return null;
  // Reuse the server-only app initialized from the existing Render secret file.
  const app = getApps().find(app => app.name === 'account-deletion' && app.options.projectId === options.projectId);
  if (!app || !options.projectId) return null;
  try { return createDeletionLedger(getFirestore(app), options.absentAccounts); }
  catch { return null; }
}
