// Fixed templates. The client sends kind and a minute value, never message text.

export const DELAY_MINUTES = [15, 30, 60, 90] as const

export type DelayMinutes = (typeof DELAY_MINUTES)[number]

export function isDelayMinutes(value: unknown): value is DelayMinutes {
  return typeof value === 'number' && DELAY_MINUTES.includes(value as DelayMinutes)
}

export function departureAlertCopy(input: {
  operatorName: string
  origin: string
  destination: string
  departureTime: string
  kind: 'delay' | 'departed'
  delayMinutes: number | null
}): { title: string; body: string } {
  const who = input.operatorName.trim() || 'Your operator'
  const route = `${who}: ${input.origin} → ${input.destination} at ${input.departureTime}`
  if (input.kind === 'departed') {
    return { title: 'Bus departed', body: `${route} has departed.` }
  }
  return {
    title: 'Bus delayed',
    body: `${route} is delayed by ${input.delayMinutes} minutes.`,
  }
}
