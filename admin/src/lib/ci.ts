import 'server-only'

/**
 * What the autotests say. They run on GitHub after every push; this reads the
 * results from there, so the panel keeps no copy of its own that could go stale.
 *
 * `CI_GITHUB_TOKEN` (read-only) lifts GitHub's hourly limit and is needed once
 * the repository is private. Without it only the newest runs are read in detail.
 */

const REPO = process.env.CI_GITHUB_REPO || 'artosetrov/iron-fist-arena-backend'
const API = `https://api.github.com/repos/${REPO}`
const BRANCH = 'main'

/** The workflows that test. Every other workflow makes pictures. */
const BUILD_CHECK = '.github/workflows/ci.yml'
const SECRET_SCAN = '.github/workflows/secret-scan.yml'
const SECRET_SCAN_CHECK = 'Tracked Secret Scan'

export type Verdict = 'pass' | 'fail' | 'running' | 'queued' | 'cancelled' | 'skipped'

export interface Check {
  name: string
  verdict: Verdict
  /** How long it ran. Null until it has finished. */
  seconds: number | null
  url: string | null
}

export interface CommitRun {
  sha: string
  title: string
  at: string
  url: string
  verdict: Verdict
  checks: Check[]
  /** False when only the run as a whole was read, not its checks one by one. */
  detailed: boolean
}

export interface PullRun {
  number: number
  title: string
  branch: string
  draft: boolean
  url: string
  /** Null when the pull request has no run yet. */
  verdict: Verdict | null
  failed: string[]
  waiting: number
}

export interface OtherRun {
  workflow: string
  branch: string
  verdict: Verdict
  at: string
  url: string
}

export type CiState =
  | { ok: true; repo: string; hasToken: boolean; commits: CommitRun[]; pulls: PullRun[]; others: OtherRun[] }
  | { ok: false; repo: string; hasToken: boolean; reason: 'limit' | 'denied' | 'down'; resetAt: Date | null }

interface GhRun {
  id: number
  name: string
  path: string
  head_branch: string | null
  head_sha: string
  status: string | null
  conclusion: string | null
  created_at: string
  html_url: string
  display_title: string
  head_commit: { message: string; timestamp: string } | null
}
interface GhJob { name: string; status: string | null; conclusion: string | null; started_at: string | null; completed_at: string | null; html_url: string | null }
interface GhPull { number: number; title: string; draft: boolean; html_url: string; head: { ref: string; sha: string } }

class GitHubError extends Error {
  constructor(public reason: 'limit' | 'denied' | 'down', public resetAt: Date | null) { super(reason) }
}

const token = () => process.env.CI_GITHUB_TOKEN || process.env.GITHUB_TOKEN || ''

async function gh<T>(path: string, revalidate: number): Promise<T> {
  const key = token()
  let res: Response
  try {
    res = await fetch(`${API}${path}`, {
      headers: { Accept: 'application/vnd.github+json', 'X-GitHub-Api-Version': '2022-11-28', ...(key ? { Authorization: `Bearer ${key}` } : {}) },
      next: { revalidate },
      signal: AbortSignal.timeout(8000),
    })
  } catch {
    throw new GitHubError('down', null)
  }
  if (res.ok) return res.json() as Promise<T>
  const reset = Number(res.headers.get('x-ratelimit-reset'))
  if ((res.status === 403 || res.status === 429) && res.headers.get('x-ratelimit-remaining') === '0') throw new GitHubError('limit', reset ? new Date(reset * 1000) : null)
  if (res.status === 401 || res.status === 403 || res.status === 404) throw new GitHubError('denied', null)
  throw new GitHubError('down', null)
}

function verdictOf(status: string | null, conclusion: string | null): Verdict {
  if (status !== 'completed') return status === 'in_progress' ? 'running' : 'queued'
  if (conclusion === 'success') return 'pass'
  if (conclusion === 'cancelled') return 'cancelled'
  if (conclusion === 'skipped' || conclusion === 'neutral') return 'skipped'
  return 'fail'
}

/** One word for many checks: red wins, then what is still going, then what never ran. */
function overall(verdicts: Verdict[]): Verdict {
  for (const v of ['fail', 'running', 'queued', 'cancelled'] as const) if (verdicts.includes(v)) return v
  return verdicts.includes('pass') ? 'pass' : 'skipped'
}

const seconds = (from: string | null, to: string | null) => (from && to ? Math.max(0, Math.round((Date.parse(to) - Date.parse(from)) / 1000)) : null)
const firstLine = (text: string | null | undefined) => (text ?? '').split('\n')[0]

/** The checks of one Build Check run. A finished run no longer changes, so it is kept for an hour. */
async function jobsOf(run: GhRun): Promise<Check[]> {
  const { jobs } = await gh<{ jobs: GhJob[] }>(`/actions/runs/${run.id}/jobs?per_page=100`, run.status === 'completed' ? 3600 : 60)
  return jobs.map((j) => ({ name: j.name, verdict: verdictOf(j.status, j.conclusion), seconds: j.status === 'completed' ? seconds(j.started_at, j.completed_at) : null, url: j.html_url }))
}

const asCheck = (name: string, run: GhRun): Check => ({ name, verdict: verdictOf(run.status, run.conclusion), seconds: null, url: run.html_url })

/** The newest run of each testing workflow for every commit, newest commit first. */
function byCommit(runs: GhRun[]): Map<string, { build?: GhRun; scan?: GhRun }> {
  const commits = new Map<string, { build?: GhRun; scan?: GhRun }>()
  for (const run of runs) {
    const slot = run.path === BUILD_CHECK ? 'build' : run.path === SECRET_SCAN ? 'scan' : null
    if (!slot) continue
    const commit = commits.get(run.head_sha) ?? {}
    if (!commit[slot]) commit[slot] = run
    commits.set(run.head_sha, commit)
  }
  return commits
}

async function checksOf(commit: { build?: GhRun; scan?: GhRun }, detailed: boolean): Promise<{ checks: Check[]; detailed: boolean }> {
  const scan = commit.scan ? [asCheck(SECRET_SCAN_CHECK, commit.scan)] : []
  if (!commit.build) return { checks: scan, detailed }
  if (detailed) {
    try {
      return { checks: [...(await jobsOf(commit.build)), ...scan], detailed: true }
    } catch {
      // One run that would not open is no reason to lose the page.
    }
  }
  return { checks: [asCheck(commit.build.name, commit.build), ...scan], detailed: false }
}

async function mainCommits(hasToken: boolean): Promise<CommitRun[]> {
  const { workflow_runs } = await gh<{ workflow_runs: GhRun[] }>(`/actions/runs?branch=${BRANCH}&per_page=100`, hasToken ? 60 : 300)
  const commits = [...byCommit(workflow_runs)].slice(0, hasToken ? 20 : 8)
  const deep = hasToken ? 20 : 3
  return Promise.all(commits.map(async ([sha, commit], i) => {
    const lead = (commit.build ?? commit.scan)!
    const { checks, detailed } = await checksOf(commit, i < deep)
    return { sha, title: firstLine(lead.head_commit?.message) || lead.display_title, at: lead.head_commit?.timestamp ?? lead.created_at, url: `https://github.com/${REPO}/commit/${sha}`, verdict: overall(checks.map((c) => c.verdict)), checks, detailed }
  }))
}

async function openPulls(): Promise<PullRun[]> {
  const [pulls, { workflow_runs }] = await Promise.all([
    gh<GhPull[]>('/pulls?state=open&sort=updated&direction=desc&per_page=15', 60),
    gh<{ workflow_runs: GhRun[] }>('/actions/runs?event=pull_request&per_page=100', 60),
  ])
  const runs = byCommit(workflow_runs)
  return Promise.all(pulls.map(async (pull) => {
    const commit = runs.get(pull.head.sha)
    const { checks } = commit ? await checksOf(commit, true) : { checks: [] as Check[] }
    return {
      number: pull.number, title: pull.title, branch: pull.head.ref, draft: pull.draft, url: pull.html_url,
      verdict: checks.length ? overall(checks.map((c) => c.verdict)) : null,
      failed: checks.filter((c) => c.verdict === 'fail').map((c) => c.name),
      waiting: checks.filter((c) => c.verdict === 'running' || c.verdict === 'queued').length,
    }
  }))
}

/** The newest run of every workflow that is not a test. */
async function otherRuns(): Promise<OtherRun[]> {
  const { workflow_runs } = await gh<{ workflow_runs: GhRun[] }>('/actions/runs?per_page=100', 120)
  const seen = new Map<string, OtherRun>()
  for (const run of workflow_runs) {
    if (run.path === BUILD_CHECK || run.path === SECRET_SCAN || seen.has(run.path)) continue
    seen.set(run.path, { workflow: run.name, branch: run.head_branch ?? '', verdict: verdictOf(run.status, run.conclusion), at: run.created_at, url: run.html_url })
  }
  return [...seen.values()]
}

export async function getCi(): Promise<CiState> {
  const hasToken = token() !== ''
  try {
    const commits = await mainCommits(hasToken)
    // The rest is extra: if GitHub refuses it, the page still shows main.
    const [pulls, others] = hasToken ? await Promise.all([openPulls().catch(() => []), otherRuns().catch(() => [])]) : [[], []]
    return { ok: true, repo: REPO, hasToken, commits, pulls, others }
  } catch (error) {
    const known = error instanceof GitHubError ? error : new GitHubError('down', null)
    return { ok: false, repo: REPO, hasToken, reason: known.reason, resetAt: known.resetAt }
  }
}
