import type { Limit } from '../types'

export const SESSION = 'five_hour'
export const WEEK = 'seven_day'

const KINDS: Record<string, string> = {
  '5-hour limit': SESSION,
  'Weekly · all models': WEEK,
}

/**
 * The limits in the desktop app's `get_usage` answer, or none when the answer
 * is not the expected one (unavailable, an error, a changed format).
 */
export const parseAppUsage = (text: string): Limit[] => {
  try {
    const plan = (
      JSON.parse(text) as {
        plan?: {
          status?: unknown
          windows?: { label?: unknown; percentUsed?: unknown; resetsAt?: unknown }[]
        }
      }
    ).plan
    if (plan?.status !== 'ok' || !Array.isArray(plan.windows)) return []

    const limits = plan.windows.flatMap(({ label, percentUsed, resetsAt }) => {
      const kind = typeof label === 'string' ? KINDS[label] : undefined
      if (kind === undefined || typeof percentUsed !== 'number') return []
      return typeof resetsAt === 'string'
        ? [{ kind, percentUsed, resetsAt }]
        : [{ kind, percentUsed }]
    })

    return limits.some(limit => limit.kind === SESSION) ? limits : []
  } catch {
    return []
  }
}

/**
 * Usage only rises within a window, so a lower figure for the same window is
 * a source lagging behind (the app answers a minute after a response), not news.
 */
export const keepHighest = (
  previous: readonly Limit[],
  limits: readonly Limit[],
): Limit[] =>
  limits.map(limit => {
    const old = previous.find(p => p.kind === limit.kind)
    const sameWindow =
      old?.resetsAt !== undefined &&
      limit.resetsAt !== undefined &&
      // shortcut: resets under 5 min apart count as one window, revisit if a window ever lasts under 5 min.
      Math.abs(Date.parse(old.resetsAt) - Date.parse(limit.resetsAt)) < 300_000
    return sameWindow && old.percentUsed > limit.percentUsed
      ? { ...limit, percentUsed: old.percentUsed }
      : limit
  })

/** True once the window this figure belongs to has ended. */
export const isOver = (limit: Limit, now: number): boolean =>
  limit.resetsAt !== undefined && Date.parse(limit.resetsAt) <= now

/** The percentage to show: 0 as soon as the window has been reset. */
export const percentOf = (limit: Limit, now: number): number =>
  isOver(limit, now)
    ? 0
    : Math.round(Math.min(100, Math.max(0, limit.percentUsed)))

export const duration = (ms: number): string => {
  const minutes = Math.max(1, Math.ceil(ms / 60_000))
  const days = Math.floor(minutes / 1440)
  const hours = Math.floor((minutes % 1440) / 60)
  const rest = minutes % 60

  if (days > 0) return `${days} j ${hours} h`
  if (hours > 0) return `${hours} h ${String(rest).padStart(2, '0')}`
  return `${rest} min`
}

export const resetText = (limit: Limit, now: number): string => {
  if (limit.resetsAt === undefined) return 'Limite en cours'
  if (isOver(limit, now)) return 'Réinitialisé'
  return `Réinit. dans ${duration(Date.parse(limit.resetsAt) - now)}`
}

// Three quarters of a circle, from lower left to lower right over the top:
// the missing quarter is the opening at the bottom.
const ARC = 'M9.27 34.73A18 18 0 1 1 34.73 34.73'

export const gaugeSvg = (percent: number | null): string => {
  const p = percent ?? 0
  // Same colours and thresholds as the usage page in the Claude app.
  const color = p >= 90 ? '#DC3C3D' : p >= 75 ? '#FBB315' : '#257DE0'
  const label = percent === null ? '–' : String(percent)
  const fill =
    p > 0
      ? `<path d="${ARC}" pathLength="100" stroke="${color}" stroke-dasharray="${p} 200"/>`
      : ''

  return (
    '<svg xmlns="http://www.w3.org/2000/svg" width="44" height="44" viewBox="0 0 44 44">' +
    '<g fill="none" stroke-width="4" stroke-linecap="round">' +
    `<path d="${ARC}" stroke="#8A8A85" stroke-opacity="0.3"/>${fill}</g>` +
    '<text x="22" y="26" text-anchor="middle" font-family="-apple-system, system-ui, sans-serif" ' +
    `font-size="12" font-weight="600" fill="#8A8A85">${label}</text></svg>`
  )
}
