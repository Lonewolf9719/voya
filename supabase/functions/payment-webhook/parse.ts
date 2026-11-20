// Live ElicatePay webhook body:
//   { event: "payment.success" | "payment.failed" | "payment.test",
//     data: { transaction_id, reference } }
// reference is the VOYA booking id. Amount and currency are optional extras
// from the longer documented payload and are checked only when present.

export type ParsedWebhook =
  | { kind: 'test' }
  | { kind: 'ignore'; event: string }
  | {
      kind: 'payment'
      event: 'payment.success' | 'payment.failed'
      bookingId: string
      transactionId: string
      amount: number | null
      currency: string | null
    }
  | { kind: 'invalid'; error: string; status: number }

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

function asRecord(value: unknown): Record<string, unknown> | null {
  if (!value || typeof value !== 'object' || Array.isArray(value)) return null
  return value as Record<string, unknown>
}

function optionalAmount(value: unknown): number | null {
  if (value === undefined || value === null || value === '') return null
  const amount = typeof value === 'number' ? value : Number(value)
  return Number.isFinite(amount) ? amount : Number.NaN
}

export function parseWebhook(payload: unknown): ParsedWebhook {
  const root = asRecord(payload)
  if (!root) return { kind: 'invalid', error: 'Invalid JSON', status: 400 }

  const event = String(root.event ?? '').trim().toLowerCase()
  if (event === 'payment.test') return { kind: 'test' }
  if (event !== 'payment.success' && event !== 'payment.failed') {
    return { kind: 'ignore', event: event || 'unknown' }
  }

  const data = asRecord(root.data)
  if (!data) return { kind: 'invalid', error: 'data is required', status: 400 }

  const bookingId = String(data.reference ?? '').trim()
  const transactionId = String(data.transaction_id ?? '').trim()
  if (!bookingId || !transactionId) {
    return { kind: 'invalid', error: 'reference and transaction_id are required', status: 400 }
  }
  if (!UUID_RE.test(bookingId)) {
    return { kind: 'invalid', error: 'reference must be the booking id', status: 400 }
  }

  const amount = optionalAmount(data.amount)
  if (Number.isNaN(amount)) {
    return { kind: 'invalid', error: 'amount is not a number', status: 400 }
  }
  const currencyRaw = data.currency
  const currency = currencyRaw === undefined || currencyRaw === null || currencyRaw === ''
    ? null
    : String(currencyRaw).trim().toUpperCase()

  return {
    kind: 'payment',
    event,
    bookingId,
    transactionId,
    amount,
    currency,
  }
}

export function amountMatches(actual: number, expected: number): boolean {
  return Math.abs(actual - expected) < 0.001
}
