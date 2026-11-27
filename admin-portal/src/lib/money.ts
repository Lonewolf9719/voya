export function formatZmw(value: number): string {
  if (!Number.isFinite(value)) return 'K0'
  const cents = Math.round(value * 100 + (value >= 0 ? 1e-8 : -1e-8))
  const negative = cents < 0
  const abs = Math.abs(cents)
  const whole = Math.floor(abs / 100).toLocaleString()
  const frac = abs % 100
  const body = frac === 0 ? whole : `${whole}.${String(frac).padStart(2, '0')}`
  return negative ? `-K${body}` : `K${body}`
}

function asNumber(value: unknown): number | null {
  if (value === null || value === undefined || value === '') return null
  const amount = typeof value === 'number' ? value : Number(value)
  return Number.isFinite(amount) ? amount : null
}

export function bookingAmounts(row: {
  bus_price: number | string | null
  passengers: unknown[] | null
  fare_subtotal?: number | string | null
  booking_fee?: number | string | null
  total_amount?: number | string | null
  operator_payout?: number | string | null
  platform_fee?: number | string | null
}) {
  const count = row.passengers && row.passengers.length > 0 ? row.passengers.length : 1
  const fare = asNumber(row.fare_subtotal) ?? (asNumber(row.bus_price) ?? 0) * count
  return {
    fare,
    fee: asNumber(row.booking_fee) ?? 0,
    total: asNumber(row.total_amount) ?? fare,
    payout: asNumber(row.operator_payout) ?? fare,
    platform: asNumber(row.platform_fee) ?? 0,
  }
}
