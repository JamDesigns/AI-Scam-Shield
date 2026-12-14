// Run only with traffic/workers stopped and an explicitly configured private source.
import { parseArgs } from 'node:util';
import { readFile, writeFile } from 'node:fs/promises';
import { pathToFileURL } from 'node:url';
import { resolve, dirname, relative, isAbsolute, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import { cert, initializeApp, deleteApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import pg from 'pg';
import { sha256, validateRecoveryEvidence } from './restore-quarantine.mjs';

export function validateExportWindow(backupAt, stoppedAt, ledgerStartedAt, now = Date.now()) {
  const parsed = [backupAt, stoppedAt, ledgerStartedAt].map(value => Date.parse(value));
  if (parsed.some(value => !Number.isFinite(value)) || parsed[0] < parsed[2] || parsed[0] > parsed[1]
      || parsed[0] < now - 30 * 86400000 || parsed[1] > now || parsed[1] < now - 300000) {
    throw Error('recovery_export_window_invalid');
  }
}

async function main() {
  const { values } = parseArgs({ options: { backup: { type: 'string' }, 'backup-created-at': { type: 'string' },
    'write-stopped-at': { type: 'string' }, out: { type: 'string' }, 'confirm-quiescent': { type: 'boolean', default: false } } });
  const source = process.env.RECOVERY_SOURCE_DATABASE_URL, credentialPath = process.env.GOOGLE_APPLICATION_CREDENTIALS;
  const projectId = process.env.FIREBASE_AUTH_PROJECT_ID;
  if (!source || !credentialPath || !projectId || !values.backup || !values['backup-created-at']
      || !values['write-stopped-at'] || !values.out || !values['confirm-quiescent']) throw Error('recovery_explicit_inputs_required');
  const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
  const output = resolve(values.out);
  const relativePath = relative(root, output);
  const inside = relativePath !== '..' && !relativePath.startsWith('..' + sep) && !isAbsolute(relativePath);
  if (inside && !relativePath.replaceAll('\\', '/').startsWith('local-validation/')) throw Error('recovery_private_output_required');
  const secret = JSON.parse(await readFile(credentialPath, 'utf8'));
  if (secret.project_id !== projectId || secret.type !== 'service_account') throw Error('recovery_project_mismatch');
  const app = initializeApp({ projectId, credential: cert(secret) }, 'recovery-ledger-export');
  const pool = new pg.Pool({ connectionString: source, max: 1, connectionTimeoutMillis: 10000 });
  try {
    const firestore = getFirestore(app);
    const baseline = (await firestore.collection('recovery_ledger_control').doc('baseline').get()).data();
    if (baseline?.schemaVersion !== 1 || !baseline.startedAt?.toDate) throw Error('recovery_ledger_baseline_required');
    const startedAt = baseline.startedAt.toDate().toISOString();
    validateExportWindow(values['backup-created-at'], values['write-stopped-at'], startedAt);
    const backupHash = sha256(await readFile(values.backup));
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      await client.query("SET LOCAL statement_timeout='15s'");
      // Wait for pre-existing deletion transactions; block new acceptance/cleanup.
      await client.query('LOCK TABLE premium_accounts, account_deletion_jobs IN ACCESS EXCLUSIVE MODE');
      const state = (await client.query(`SELECT
        (SELECT COUNT(*) FROM account_deletion_jobs) AS pending,
        (SELECT COUNT(*) FROM premium_accounts WHERE deletion_requested_at IS NOT NULL) AS marked,
        clock_timestamp() AS checked_at`)).rows[0];
      if (Number(state.pending) || Number(state.marked)) throw Error('recovery_pending_deletions_must_drain');
      const snapshot = await firestore.collection('recovery_deletions_v1').limit(100001).get();
      if (snapshot.size > 100000) throw Error('recovery_export_too_large');
      const deletions = snapshot.docs.map(doc => {
        const data = doc.data();
        if (data.schemaVersion !== 1 || data.accountId !== doc.id) throw Error('recovery_invalid_ledger');
        return { accountId: data.accountId, deviceIds: data.deviceIds, acceptedAt: data.acceptedAt };
      });
      const coveredFrom = new Date(Math.min(Date.parse(startedAt), ...deletions.map(entry => Date.parse(entry.acceptedAt)))).toISOString();
      const evidence = { version: 2, source: 'external_deletion_ledger', complete: true, backupSha256: backupHash,
        backupCreatedAt: values['backup-created-at'], ledgerStartedAt: startedAt, coveredFrom,
        coveredThrough: new Date(state.checked_at).toISOString(), sealedAt: new Date().toISOString(), deletions };
      validateRecoveryEvidence(evidence, backupHash, values['write-stopped-at']);
      const encoded = JSON.stringify(evidence, null, 2) + '\n';
      // Never replace an existing export or print its identifiers/connection strings.
      await writeFile(output, encoded, { flag: 'wx', mode: 0o600 });
      await client.query('COMMIT');
      console.log(JSON.stringify({ records: deletions.length, ledgerSha256: sha256(encoded), outputWritten: true }));
    } catch (error) { await client.query('ROLLBACK').catch(() => {}); throw error; }
    finally { client.release(); }
  } finally { await pool.end(); await deleteApp(app); }
}
if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main().catch(() => { console.error('Ledger export blocked. Verify the independent baseline, private inputs and drained deletion queue; keep recovery quarantined.'); process.exitCode = 1; });
}
