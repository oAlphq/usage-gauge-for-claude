export type Limit = { kind: string; percentUsed: number; resetsAt?: string }
export type Reading = { at: number; limits: Limit[] }

declare module 'claude-code' {
  interface PluginState {
    'jauge-utilisation': {
      reading: Shaped<Reading | null>
      tick: number
      isOpen: boolean
    }
  }
}
