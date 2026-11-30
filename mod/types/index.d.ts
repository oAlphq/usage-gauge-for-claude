export type Limit = { kind: string; percentUsed: number; resetsAt?: string }
/** `app`: read from the desktop app; absent, from a Claude Code response. */
export type Reading = { at: number; limits: Limit[]; source?: 'app' }

declare module 'claude-code' {
  interface PluginState {
    'jauge-utilisation': {
      reading: Shaped<Reading | null>
      tick: number
      isOpen: boolean
    }
  }
}
