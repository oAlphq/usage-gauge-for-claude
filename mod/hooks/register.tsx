import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register } from 'claude-code'

import type { Limit, Reading } from '../types'
import {
  SESSION,
  WEEK,
  duration,
  gaugeSvg,
  isOver,
  keepHighest,
  parseAppUsage,
  percentOf,
  resetText,
} from './gauge'

const reading = atom(
  { plugin: 'jauge-utilisation', key: 'reading' } as const,
  null,
  { shape: 'reading-1' },
)
const tick = atom({ plugin: 'jauge-utilisation', key: 'tick' } as const, 0)
const isOpen = atom(
  { plugin: 'jauge-utilisation', key: 'isOpen' } as const,
  false,
)

// The widget version 0.2.0 opened, which may still be up after the reload.
const OLD_PANE = 'jauge-utilisation'

// The last reading is also kept across sessions, so every session that runs
// the mod shows the most recent figure any of them received.
const STORE = 'reading-1'
const TICK_MS = 15_000
const APP_MS = 60_000

const find = (r: Reading | null, kind: string): Limit | undefined =>
  r?.limits.find(limit => limit.kind === kind)

const stored = async ($: EngineInterface): Promise<Reading | null> => {
  const value = (await $.store.get(STORE)) as Partial<Reading> | undefined

  return typeof value?.at === 'number' && Array.isArray(value.limits)
    ? (value as Reading)
    : null
}

// For the menu bar app: the same reading (percentages and times only) in a
// local file. A newer reading already there is kept, and a failure here never
// touches the gauge itself.
const share = async ($: EngineInterface, value: Reading | null) => {
  if (value === null) return

  try {
    const home = await $.env.get('HOME')
    if (home === undefined) return
    const path = `${home}/Library/Application Support/JaugeUtilisation/reading.json`
    const previous: unknown = await $.fs
      .read(path)
      .then(text => JSON.parse(text))
      .catch(() => null)
    const at = Number((previous as Partial<Reading> | null)?.at ?? 0)
    if (value.at > at) await $.fs.write(path, JSON.stringify(value))
  } catch {
    // The menu bar app keeps its last reading.
  }
}

const save = async (
  $: EngineInterface,
  limits: readonly Limit[],
  source?: 'app',
) => {
  const previous = (await read($, reading))?.limits ?? []
  const next: Reading = {
    at: await $.clock.now(),
    limits: keepHighest(previous, limits).map(({ kind, percentUsed, resetsAt }) =>
      resetsAt === undefined
        ? { kind, percentUsed }
        : { kind, percentUsed, resetsAt },
    ),
    ...(source === undefined ? {} : { source }),
  }
  await update($, reading, () => next)
  await $.store.set(STORE, next)
  await share($, next)
}

// The desktop app's own reading of the account's limits: no model call, and
// nothing of the sign-in reaches the mod. Absent elsewhere (a terminal), where
// the readings from Claude Code's responses go on alone.
const readApp = async ($: EngineInterface) => {
  try {
    const { content, isError } = await $.mcp.call(
      'ccd_session_mgmt',
      'get_usage',
      {},
    )
    if (isError) return
    const text = content
      .map(block =>
        block.type === 'text' && typeof block.text === 'string'
          ? block.text
          : '',
      )
      .join('')
    const limits = parseAppUsage(text)
    if (limits.length > 0) await save($, limits, 'app')
  } catch {
    // Not available here.
  }
}

const adopt = async ($: EngineInterface) => {
  const shared = await stored($)
  const current = await read($, reading)

  if (shared !== null && shared.at > (current?.at ?? 0)) {
    await update($, reading, () => shared)
  }
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    await adopt($)
    const now = await $.clock.now()
    const known = find(await read($, reading), SESSION)

    if (known === undefined || isOver(known, now)) {
      const { rateLimits } = await $.session.usage()
      const own = rateLimits.find(limit => limit.kind === SESSION)
      if (own !== undefined && !isOver(own, now)) await save($, rateLimits)
    }

    await share($, await read($, reading))

    // Moves the countdown, empties the arc at the reset, and picks up what
    // another session measured.
    $.clock.every(TICK_MS, () => {
      void (async () => {
        await adopt($)
        const at = await $.clock.now()
        await update($, tick, () => at)
      })()
    })

    let isReading = false
    const poll = async () => {
      if (isReading) return
      isReading = true
      await readApp($)
      isReading = false
    }
    void poll()
    $.clock.every(APP_MS, () => void poll())

    void $.ui.close({ id: OLD_PANE }).catch(() => {})

    return next(e)
  })

  on('session.measure', async ($, e, next) => {
    if (e.rateLimits.length > 0 && e.changed.length > 0) {
      await save($, e.rateLimits)
    }

    return next(e)
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    if (e.props.hasSurvey) return next(e)

    await read($, tick)
    const last = await read($, reading)
    const open = await read($, isOpen)
    const now = await $.clock.now()
    const session = find(last, SESSION)
    const week = find(last, WEEK)
    const percent = session === undefined ? null : percentOf(session, now)
    const summary =
      session === undefined
        ? 'En attente de la première réponse'
        : resetText(session, now)
    const alt =
      percent === null
        ? 'Utilisation inconnue'
        : `${percent} % de la limite de 5 heures utilisés`

    const toggle = () => update($, isOpen, value => !value)

    const { Box, Button, Text } = $.ui.resolve(e)
    let gauge = <Text>{percent === null ? '–' : `${percent} %`}</Text>

    if (e.surface !== 'terminal') {
      const { Svg } = $.ui.resolve(e)
      gauge = <Svg source={gaugeSvg(percent)} alt={alt} width={44} height={44} />
    }

    return (
      <Box flexDirection="row" alignItems="center" gap={1}>
        {gauge}
        <Button key="toggle" plain label={summary} onPress={toggle} />
        {open && (
          <Box key="details" flexDirection="column">
            <Text>
              5 heures : {percent === null ? 'inconnu' : `${percent} %`}
            </Text>
            <Text>
              Semaine :{' '}
              {week === undefined
                ? 'inconnu'
                : `${percentOf(week, now)} % · ${resetText(week, now)}`}
            </Text>
            {last !== null && (
              <Text dimColor>Relevé il y a {duration(now - last.at)}</Text>
            )}
          </Box>
        )}
      </Box>
    )
  })
}
