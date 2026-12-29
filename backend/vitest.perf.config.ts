import path from 'node:path'
import { defineConfig } from 'vitest/config'

// The server's speed bench (tests/perf): real routes against a real database.
// Not part of `npm test`: it needs PERF_DATABASE_URL. See docs/10_operations/PERFORMANCE.md.
export default defineConfig({
  test: {
    environment: 'node',
    globals: true,
    include: ['tests/perf/**/*.perf.ts'],
    testTimeout: 600_000,
    hookTimeout: 600_000,
    fileParallelism: false,
  },
  resolve: { alias: { '@': path.resolve(__dirname, './src') } },
})
