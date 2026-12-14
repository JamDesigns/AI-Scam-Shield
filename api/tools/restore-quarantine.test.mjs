import { describe, it, expect } from 'vitest';
import { validateRecoveryEvidence, validateRecoveryTarget } from './restore-quarantine.mjs';
import { validateExportWindow } from './export-deletion-ledger.mjs';

const hash = 'a'.repeat(64);
const evidence = () => ({ version: 1, source: 'external_deletion_ledger', complete: true, backupSha256: hash,
  backupCreatedAt: '2026-12-14T10:00:00Z', coveredFrom: '2026-12-14T09:00:00Z',
  coveredThrough: '2026-12-14T12:00:00Z', sealedAt: '2026-12-14T12:01:00Z', deletions: [
    { accountId: '00000000-0000-4000-8000-000000000001', deviceIds: ['00000000-0000-4000-8000-000000000002'], acceptedAt: '2026-12-14T11:00:00Z' },
  ] });
const stopped = '2026-12-14T12:00:00Z';

describe('isolated recovery preflight', () => {
  it('refuses backups older than the independent ledger activation', () => {
    expect(() => validateRecoveryEvidence({ ...evidence(), version: 2, ledgerStartedAt: '2026-12-14T10:01:00Z' }, hash, stopped)).toThrow('recovery_backup_predates_independent_ledger');
  });
  it('exports only a recent stopped window covered by the independent ledger', () => {
    const now = Date.parse(stopped);
    expect(() => validateExportWindow('2026-12-14T10:00:00Z', stopped, '2026-12-14T09:00:00Z', now)).not.toThrow();
    expect(() => validateExportWindow('2026-11-01T10:00:00Z', stopped, '2026-10-01T09:00:00Z', now)).toThrow();
    expect(() => validateExportWindow('2026-12-14T10:00:00Z', '2026-12-14T11:00:00Z', '2026-12-14T09:00:00Z', now)).toThrow();
  });
  it.each(['postgres://u:p@production.example/shield_restore_rehearsal_test', 'postgres://u:p@localhost/ai_scam_shield_db',
    'postgres://u:p@127.0.0.1/shield_restore_rehearsal_test?host=production.example'])('rejects unsafe target %s', target => {
    expect(() => validateRecoveryTarget(target)).toThrow('recovery_isolated_local_target_required');
  });
  it('accepts only an explicitly named local quarantine database', () => {
    expect(validateRecoveryTarget('postgres://u:p@127.0.0.1:55439/shield_restore_rehearsal_test')).toBe('shield_restore_rehearsal_test');
  });
  it('includes accepted deletions, without requiring that provider cleanup has finished', () => {
    expect(validateRecoveryEvidence(evidence(), hash, stopped)).toEqual({
      accountIds: ['00000000-0000-4000-8000-000000000001'], deviceIds: ['00000000-0000-4000-8000-000000000002'],
    });
  });
  it.each([
    { complete: false }, { source: 'restored_database' }, { backupSha256: 'b'.repeat(64) },
    { coveredFrom: '2026-12-14T10:01:00Z' }, { coveredThrough: '2026-12-14T11:59:59Z' },
    { sealedAt: '2026-12-14T11:00:00Z' }, { deletions: [{ accountId: 'invalid' }] },
  ])('refuses incomplete or mismatched evidence: %j', change => {
    expect(() => validateRecoveryEvidence({ ...evidence(), ...change }, hash, stopped)).toThrow();
  });
});
