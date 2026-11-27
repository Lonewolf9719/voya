// Amount ElicatePay should charge, in ZMW.
// A booking created after the fee migration stores total_amount
// (fare + booking fee). Older rows leave it null and charge bus_price
// times the passenger count, with an empty passenger list counting as 1.

export function passengerCount(passengers: unknown): number {
  return Array.isArray(passengers) && passengers.length > 0 ? passengers.length : 1
}

function hasSnapshot(value: unknown): boolean {
  if (value === null || value === undefined) return false
  if (typeof value === 'string' && value.trim() === '') return false
  return true
}

export function chargeAmount(booking: {
  bus_price: number | string | null
  passengers: unknown
  total_amount?: number | string | null
}): number {
  if (hasSnapshot(booking.total_amount)) {
    return typeof booking.total_amount === 'number'
      ? booking.total_amount
      : Number(booking.total_amount)
  }
  return Number(booking.bus_price) * passengerCount(booking.passengers)
}
