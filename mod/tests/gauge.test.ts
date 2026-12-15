import { expect, mock, test } from 'claude-code/testing'

import { keepHighest } from '../hooks/gauge'

const BAND = {
  plugin: 'jauge-utilisation',
  component: 'AbovePrompt',
  requestId: 'band',
  props: {
    hasSurvey: false,
    isCollapsed: false,
    isWorking: false,
    maxRows: 10,
    bodyColumns: 80,
    scroll: { offset: 0, bodyRows: 10 },
    view: {},
  },
} as const

const NOW = Date.parse('2026-11-30T08:00:00Z')
const seed = {
  'reading-1': {
    at: NOW - 60_000,
    limits: [
      { kind: 'five_hour', percentUsed: 42, resetsAt: '2026-11-30T09:00:00Z' },
      { kind: 'seven_day', percentUsed: 24, resetsAt: '2026-12-02T20:00:00Z' },
    ],
  },
}

test('closes the old widget, opens on press, empties at the reset', async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.store(on, seed)
  const closed: string[] = []
  on('ui.close', (_, e) => {
    closed.push(e.id)
    return { value: undefined }
  })
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  await clock.advance(0)
  expect(closed).toEqual(['jauge-utilisation'])

  const ui = await $.ui.mount({ ...BAND, surface: 'desktop' })
  expect((await ui.find({ type: 'Svg' }))?.props.alt).toBe(
    '42 % de la limite de 5 heures utilisés',
  )
  expect(await ui.find({ type: 'Text', text: /Semaine/ })).toBeUndefined()

  await ui.press({ key: 'toggle' })
  expect((await ui.find({ type: 'Text', text: /Semaine/ }))?.text).toBe(
    'Semaine : 24 % · Réinit. dans 2 j 12 h',
  )
  await ui.press({ key: 'toggle' })
  expect(await ui.find({ type: 'Text', text: /Semaine/ })).toBeUndefined()

  // No new reading arrives: the passing of time alone resets the gauge.
  await clock.advance(60 * 60_000 + 15_000)
  expect((await ui.find({ type: 'Svg' }))?.props.alt).toBe(
    '0 % de la limite de 5 heures utilisés',
  )
  await ui.unmount()
})

test('draws on every surface before any reading', async ($, on) => {
  mock.clock(on, { now: NOW })
  mock.store(on)

  for (const surface of ['terminal', 'desktop', 'vscode', 'mobile'] as const) {
    const ui = await $.ui.mount({ ...BAND, surface })
    expect(await ui.find({ key: 'toggle' })).toBeDefined()
    await ui.unmount()
  }
})

test('shares the reading with the menu bar app, never an older one', async ($, on) => {
  mock.clock(on, { now: NOW })
  mock.store(on, seed)
  mock.env(on, { HOME: '/home' })
  let file = ''
  const paths: string[] = []
  on('ui.close', () => ({ value: undefined }))
  on('fs.read', () => ({ value: file }))
  on('fs.write', (_, e) => {
    paths.push(e.path)
    file = e.text
    return { value: undefined }
  })
  on('session.start', (_, e) => ({ cwd: e.cwd }))

  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  expect(paths).toEqual([
    '/home/Library/Application Support/JaugeUtilisation/reading.json',
  ])
  expect(JSON.parse(file)).toEqual(seed['reading-1'])

  file = JSON.stringify({ at: NOW + 1, limits: [] })
  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  expect(paths.length).toBe(1)
})

const usage = (percentUsed: number, status = 'ok') =>
  JSON.stringify({
    plan: {
      status,
      windows: [
        { label: '5-hour limit', percentUsed, resetsAt: '2026-11-30T09:00:00Z' },
        { label: 'Weekly · all models', percentUsed: 27 },
      ],
    },
  })

test("follows the app's reading, and keeps the last one when it fails", async ($, on) => {
  const clock = mock.clock(on, { now: NOW })
  mock.store(on, seed)
  let answer = usage(50)
  let isError = false
  const calls: string[] = []
  on('ui.close', () => ({ value: undefined }))
  on('mcp.call', (_, e) => {
    calls.push(`${e.server}/${e.tool}`)
    return { value: { content: [{ type: 'text', text: answer }], isError } }
  })
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  await clock.advance(1)

  const ui = await $.ui.mount({ ...BAND, surface: 'desktop' })
  const alt = async () => (await ui.find({ type: 'Svg' }))?.props.alt
  const shows = (n: number) => `${n} % de la limite de 5 heures utilisés`
  expect(calls[0]).toBe('ccd_session_mgmt/get_usage')
  expect(await alt()).toBe(shows(50))

  answer = usage(55)
  await clock.advance(60_000)
  expect(await alt()).toBe(shows(55))

  for (const bad of ['not json', '{}', usage(90, 'unavailable')]) {
    answer = bad
    await clock.advance(60_000)
    expect(await alt()).toBe(shows(55))
  }

  answer = usage(90)
  isError = true
  await clock.advance(60_000)
  expect(await alt()).toBe(shows(55))
  await ui.unmount()
})

test('never goes back within a window, starts over at a new one', async () => {
  const old = [{ kind: 'five_hour', percentUsed: 28, resetsAt: '2026-12-16T00:20:00.000Z' }]
  const lagging = [{ kind: 'five_hour', percentUsed: 27, resetsAt: '2026-12-16T00:20:00.148Z' }]
  const next = [{ kind: 'five_hour', percentUsed: 3, resetsAt: '2026-12-16T05:20:00Z' }]
  expect(keepHighest(old, lagging)[0]?.percentUsed).toBe(28)
  expect(keepHighest(lagging, old)[0]?.percentUsed).toBe(28)
  expect(keepHighest(old, next)[0]?.percentUsed).toBe(3)
})
