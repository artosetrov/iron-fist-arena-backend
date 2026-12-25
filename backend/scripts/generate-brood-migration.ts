// Writes prisma/migrations/20261225_brood_sets/migration.sql from BROOD_ITEMS.
// cd backend && npx tsx scripts/generate-brood-migration.ts
import { mkdirSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'
import { broodMigrationSql } from './brood-migration-sql'

const dir = join(__dirname, '../prisma/migrations/20261225_brood_sets')
mkdirSync(dir, { recursive: true })
writeFileSync(join(dir, 'migration.sql'), broodMigrationSql())
