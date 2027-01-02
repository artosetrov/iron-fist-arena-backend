import type { NextConfig } from 'next'
import { corsHeaderRules } from './src/lib/cors'

const nextConfig: NextConfig = {
  // API-only backend; keep Next server tracing away from optional sharp binaries.
  reactStrictMode: true,
  outputFileTracingExcludes: {
    'next-server': [
      '**/node_modules/sharp/**/*',
      '**/node_modules/@img/sharp*/**/*',
    ],
  },
  // CORS for /api/* as routing rules: no function stands in front of a request
  // to write them (src/lib/cors.ts).
  async headers() {
    return corsHeaderRules(process.env.CORS_ORIGINS)
  },
}

export default nextConfig
