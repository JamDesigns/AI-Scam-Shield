// Operator-only recovery tool. Never imported by the API or run on startup.
import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { pathToFileURL } from 'node:url';
import { parseArgs } from 'node:util';
import pg from 'pg';

const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const digest = /^[0-9a-f]{64}$/;
const date = value => {
  if (typeof value !== 'string' || !/^\d{4}-\d\d-\d\dT.*Z$/.test(value) || !Number.isFinite(Date.parse(value))) {
    throw Error('recovery_invalid_timestamp');
  }
  return Date.parse(value);
};
export const sha256 = bytes => createHash('sha256').update(bytes).digest('hex');

export function validateRecoveryEvidence(evidence, backupHash, stoppedAt) {
  if (!evidence || ![1, 2].includes(evidence.version) || evidence.source !== 'external_deletion_ledger' || evidence.complete !== true) {
    throw Error('recovery_complete_external_ledger_required');
  }
  if (!digest.test(backupHash) || evidence.backupSha256 !== backupHash) throw Error('recovery_backup_digest_mismatch');
  const backupAt = date(evidence.backupCreatedAt);
  const from = date(evidence.coveredFrom);
  const through = date(evidence.coveredThrough);
  const stopped = date(stoppedAt);
  if (evidence.version === 2 && date(evidence.ledgerStartedAt) > backupAt) throw Error('recovery_backup_predates_independent_ledger');
  if (from > backupAt || backupAt > stopped || through < stopped || date(evidence.sealedAt) < through) {
    throw Error('recovery_ledger_coverage_incomplete');
  }
  if (!Array.isArray(evidence.deletions) || evidence.deletions.length > 100000) throw Error('recovery_invalid_ledger');
  const accounts = new Set();
  const devices = new Set();
  for (const entry of evidence.deletions) {
    if (!entry || !uuid.test(entry.accountId) || !Array.isArray(entry.deviceIds) || entry.deviceIds.some(id => !uuid.test(id))) {
      throw Error('recovery_invalid_ledger');
    }
    const accepted = date(entry.acceptedAt);
    if (accepted < from || accepted > through) throw Error('recovery_invalid_ledger');
    // Include accepted requests still pending provider cleanup, not only completions.
    accounts.add(entry.accountId);
    for (const id of entry.deviceIds) devices.add(id);
  }
  return { accountIds: [...accounts], deviceIds: [...devices] };
}

export function validateRecoveryTarget(value) {
  const url = new URL(value);
  if (!['postgres:', 'postgresql:'].includes(url.protocol) || !['localhost', '127.0.0.1', '[::1]'].includes(url.hostname)
      || !/^\/shield_restore_rehearsal_[a-z0-9_]+$/.test(url.pathname) || url.search || url.hash) {
    throw Error('recovery_isolated_local_target_required');
  }
  return url.pathname.slice(1);
}

export async function inspectOrApplyQuarantine(client, plan, expectedDatabase, apply = false) {
  await client.query('BEGIN');
  try {
    const actual = (await client.query('SELECT current_database() AS name')).rows[0]?.name;
    if (actual !== expectedDatabase || !/^shield_restore_rehearsal_[a-z0-9_]+$/.test(actual)) {
      throw Error('recovery_database_identity_mismatch');
    }
    // Exclusive locks also prevent an in-flight local test writer from bypassing the scrub.
    await client.query('LOCK TABLE premium_accounts, devices, scan_operations, scan_events, media_analysis_jobs IN ACCESS EXCLUSIVE MODE');
    const ids = await client.query(`SELECT id FROM devices WHERE account_id=ANY($1::text[]) OR id=ANY($2::text[])`, [plan.accountIds, plan.deviceIds]);
    const deviceIds = [...new Set([...plan.deviceIds, ...ids.rows.map(row => row.id)])];
    const accounts = await client.query('SELECT id FROM premium_accounts WHERE id=ANY($1::text[])', [plan.accountIds]);
    const result = { mode: apply ? 'quarantine_applied' : 'dry_run', accountsToErase: accounts.rowCount, devicesToErase: ids.rowCount };
    if (apply) {
      // Revoke ALL restored sessions, including surviving accounts and anonymous devices.
      await client.query('UPDATE devices SET auth_token_hash=NULL');
      await client.query('UPDATE premium_accounts SET active_device_id=NULL');
      await client.query(`DELETE FROM scan_events WHERE device_id=ANY($1::text[]) OR operation_id IN
        (SELECT id FROM scan_operations WHERE account_id=ANY($2::text[]) OR device_id=ANY($1::text[]))`, [deviceIds, plan.accountIds]);
      await client.query('DELETE FROM media_analysis_jobs WHERE device_id=ANY($1::text[])', [deviceIds]);
      await client.query('DELETE FROM scan_operations WHERE account_id=ANY($1::text[]) OR device_id=ANY($2::text[])', [plan.accountIds, deviceIds]);
      await client.query('DELETE FROM devices WHERE id=ANY($1::text[])', [deviceIds]);
      await client.query('DELETE FROM premium_accounts WHERE id=ANY($1::text[])', [plan.accountIds]);
      const remaining = (await client.query(`SELECT
        (SELECT COUNT(*) FROM devices WHERE auth_token_hash IS NOT NULL) AS sessions,
        (SELECT COUNT(*) FROM premium_accounts WHERE id=ANY($1::text[])) AS accounts,
        (SELECT COUNT(*) FROM devices WHERE id=ANY($2::text[])) AS devices`, [plan.accountIds, deviceIds])).rows[0];
      if (Object.values(remaining).some(value => Number(value) !== 0)) throw Error('recovery_postcheck_failed');
    }
    await client.query(apply ? 'COMMIT' : 'ROLLBACK');
    return { ...result, publicTrafficAllowed: false, providerCleanupVerified: false };
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {});
    throw error;
  }
}

async function main() {
  const { values } = parseArgs({ options: {
    backup: { type: 'string' }, ledger: { type: 'string' }, 'ledger-sha256': { type: 'string' },
    'write-stopped-at': { type: 'string' }, 'apply-quarantine': { type: 'boolean', default: false },
  } });
  // No fallback to DATABASE_URL: that normally points to the live application database.
  const target = process.env.RECOVERY_DATABASE_URL;
  if (!target || !values.backup || !values.ledger || !values['ledger-sha256'] || !values['write-stopped-at']) {
    throw Error('recovery_explicit_inputs_required');
  }
  const expectedDatabase = validateRecoveryTarget(target);
  const ledger = await readFile(values.ledger);
  if (sha256(ledger) !== values['ledger-sha256']) throw Error('recovery_ledger_digest_mismatch');
  const plan = validateRecoveryEvidence(JSON.parse(ledger.toString('utf8')), sha256(await readFile(values.backup)), values['write-stopped-at']);
  const pool = new pg.Pool({ connectionString: target, max: 1, connectionTimeoutMillis: 10000 });
  try {
    const client = await pool.connect();
    try { console.log(JSON.stringify(await inspectOrApplyQuarantine(client, plan, expectedDatabase, values['apply-quarantine']))); }
    finally { client.release(); }
  } finally { await pool.end(); }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  main().catch(() => { console.error('Recovery blocked. Check the target, backup digest and complete independent ledger; do not enable public traffic.'); process.exitCode = 1; });
}
