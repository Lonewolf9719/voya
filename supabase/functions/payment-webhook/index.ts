// ElicatePay confirmation webhook. verify_jwt is false; the HMAC is the auth.
// 503 when ELICATE_PAY_WEBHOOK_SECRET is unset.
// 401 when X-ElicatePay-Signature is missing or does not match.
// The expected signature is never logged.
// Amount must equal bookings.bus_price * passenger count and currency must be ZMW.
// Confirmed / Payment Failed is written only after that check.
//
// Env: ELICATE_PAY_WEBHOOK_SECRET, SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY.

import { createClient } from 'npm:@supabase/supabase-js@2'

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })

function timingSafeEqual(a: string, b: string): boolean {
  const left = new TextEncoder().encode(a)
  const right = new TextEncoder().encode(b)
  const length = Math.max(left.length, right.length)
  let mismatch = left.length === right.length ? 0 : 1
  for (let i = 0; i < length; i++) {
    mismatch |= (left[i] ?? 0) ^ (right[i] ?? 0)
  }
  return mismatch === 0
}

async function hmacHex(secret: string, body: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    'raw',
    new TextEncoder().encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  )
  const signature = await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(body))
  return [...new Uint8Array(signature)].map((byte) => byte.toString(16).padStart(2, '0')).join('')
}

function asRecord(value: unknown): Record<string, unknown> {
  return value && typeof value === 'object' ? value as Record<string, unknown> : {}
}

function chargeAmount(booking: { bus_price: number; passengers: unknown }): number {
  const count = Array.isArray(booking.passengers) && booking.passengers.length > 0
    ? booking.passengers.length
    : 1
  return Number(booking.bus_price) * count
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405)

  const secret = Deno.env.get('ELICATE_PAY_WEBHOOK_SECRET') ?? ''
  if (!secret) {
    return json({ error: 'Payment webhook is not configured.' }, 503)
  }

  const provided = req.headers.get('X-ElicatePay-Signature') ?? ''
  if (!provided.trim()) {
    return json({ error: 'Missing signature' }, 401)
  }

  const raw = await req.text()
  const expected = await hmacHex(secret, raw)
  const presented = provided.trim().replace(/^sha256=/i, '').toLowerCase()
  if (!timingSafeEqual(presented, expected)) {
    console.error('payment-webhook signature rejected')
    return json({ error: 'Invalid signature' }, 401)
  }

  let payload: Record<string, unknown>
  try {
    payload = asRecord(JSON.parse(raw))
  } catch {
    return json({ error: 'Invalid JSON' }, 400)
  }
  const nested = asRecord(payload.data)
  const bookingId = String(payload.booking_id ?? nested.booking_id ?? '')
  const amountRaw = payload.amount ?? nested.amount
  const currency = String(payload.currency ?? nested.currency ?? '').toUpperCase()
  const status = String(payload.status ?? nested.status ?? '').toLowerCase()
  const transactionId = String(
    payload.transaction_id ?? nested.transaction_id ?? payload.reference ?? '',
  )

  if (!bookingId || amountRaw === undefined || amountRaw === null) {
    return json({ error: 'booking_id and amount are required' }, 400)
  }
  if (currency !== 'ZMW') {
    return json({ error: 'Currency does not match this booking' }, 422)
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? ''
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
  if (!supabaseUrl || !serviceKey) {
    return json({ error: 'Payment webhook is not configured.' }, 503)
  }

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })

  const { data: booking, error } = await admin
    .from('bookings')
    .select('id, bus_price, passengers, status, payment_transaction_id')
    .eq('id', bookingId)
    .maybeSingle()

  if (error || !booking) return json({ error: 'Booking not found' }, 404)

  const expectedAmount = chargeAmount(booking)
  const amount = Number(amountRaw)
  if (!Number.isFinite(amount) || amount !== expectedAmount) {
    return json({ error: 'Amount does not match the booking fare' }, 422)
  }

  const success = ['success', 'successful', 'paid', 'confirmed', 'completed'].includes(status)
  const failed = ['failed', 'failure', 'cancelled', 'canceled'].includes(status)
  if (!success && !failed) return json({ error: 'Unrecognised payment status' }, 400)

  if (success && booking.status === 'Confirmed') {
    return json({ ok: true, status: 'Confirmed' })
  }

  const nextStatus = success ? 'Confirmed' : 'Payment Failed'
  const { error: updateError } = await admin
    .from('bookings')
    .update({
      status: nextStatus,
      payment_transaction_id: transactionId || booking.payment_transaction_id,
    })
    .eq('id', bookingId)

  if (updateError) return json({ error: 'Could not record payment' }, 500)

  if (!success) {
    await admin.from('booking_seats').delete().eq('booking_id', bookingId)
  }

  return json({ ok: true, status: nextStatus })
})
