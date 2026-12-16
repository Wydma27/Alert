// Pusta baza danych w jednym pliku SQL (baza/schemat.sql) – do wgrania na hostingu, np. przez panel albo psql.
// Zawiera wszystkie migracje (tabele, indeksy, ochronę dziennika zdarzeń) i wpisy w _prisma_migrations,
// dzięki czemu późniejsze `npm run db:deploy` (aktualizacje) wie, że te migracje są już wykonane.
// Bez żadnych danych: szablony SMS i rodzaje zdarzeń aplikacja dodaje sama przy pierwszym starcie.
// Użycie: npm run db:schema
import { createHash } from 'node:crypto';
import { mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const migrationsDir = join(root, 'apps', 'api', 'prisma', 'migrations');
const names = readdirSync(migrationsDir, { withFileTypes: true })
  .filter((d) => d.isDirectory())
  .map((d) => d.name)
  .sort();

// Stały identyfikator z nazwy migracji – ponowne wygenerowanie pliku nie zmienia go bez potrzeby.
const stableId = (name) => createHash('sha256').update(name).digest('hex').slice(0, 32).replace(/^(.{8})(.{4})(.{4})(.{4})/, '$1-$2-$3-$4-');
const quote = (s) => `'${s.replace(/'/g, "''")}'`;
const parts = [
  '-- Alert Szkolny – pusta baza danych (PostgreSQL 14+).',
  '-- Wygenerowane przez `npm run db:schema` z apps/api/prisma/migrations – nie edytuj ręcznie.',
  '-- Wgraj do NOWEJ, pustej bazy: psql -d alert -f baza/schemat.sql',
  '',
  'BEGIN;',
  '',
  // Tabela, w której Prisma zapisuje wykonane migracje (ta sama struktura, którą tworzy `prisma migrate deploy`).
  `CREATE TABLE "_prisma_migrations" (
    "id"                    VARCHAR(36) PRIMARY KEY NOT NULL,
    "checksum"              VARCHAR(64) NOT NULL,
    "finished_at"           TIMESTAMPTZ,
    "migration_name"        VARCHAR(255) NOT NULL,
    "logs"                  TEXT,
    "rolled_back_at"        TIMESTAMPTZ,
    "started_at"            TIMESTAMPTZ NOT NULL DEFAULT now(),
    "applied_steps_count"   INTEGER NOT NULL DEFAULT 0
);`,
];

for (const name of names) {
  // Repozytorium trzyma pliki z końcami linii LF – sumę kontrolną liczymy tak samo jak Prisma na serwerze.
  const sql = readFileSync(join(migrationsDir, name, 'migration.sql'), 'utf8').replace(/\r\n/g, '\n');
  const checksum = createHash('sha256').update(sql).digest('hex');
  parts.push(
    '',
    `-- ===== Migracja ${name} =====`,
    sql.trimEnd(),
    '',
    `INSERT INTO "_prisma_migrations" ("id", "checksum", "finished_at", "migration_name", "started_at", "applied_steps_count") ` +
      `VALUES (${quote(stableId(name))}, ${quote(checksum)}, now(), ${quote(name)}, now(), 1);`,
  );
}

parts.push('', 'COMMIT;', '');
mkdirSync(join(root, 'baza'), { recursive: true });
writeFileSync(join(root, 'baza', 'schemat.sql'), parts.join('\n'));
console.log(`baza/schemat.sql – ${names.length} migracji`);
