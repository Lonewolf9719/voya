// ElicatePay webhook. verify_jwt is false; the HMAC is the auth.
// Live body: { event: payment.success | payment.failed | payment.test,
//              data: { transaction_id, reference } }
// reference is the booking id. payment.test is acknowledged and ignored.
// 503 when no webhook secret is set. 401 when X-ElicatePay-Signature is
// missing or wrong. The expected signature is never logged.
//
// Secret names, first non-empty value wins:
//   ELICATE_WEBHOOK_SECRET       — name the deployed live function reads
//   ELICATE_PAY_WEBHOOK_SECRET   — name introduced earlier in this repo
// Also: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY.
// State changes go through apply_payment_webhook (service role only).

import { createClient } from 'npm:@supabase/supabase-js@2'
import { amountMatches, parseWebhook } from './parse.ts'

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })

function firstSecret(names: string[]): string {
  for (const name of names) {
    const value = (Deno.env.get(name) ?? '').trim()
    if (value) return value
  }
  return ''
}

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

function chargeAmount(booking: { bus_price: number; passengers: unknown }): number {
  const count = Array.isArray(booking.passengers) && booking.passengers.length > 0
    ? booking.passengers.length
    : 1
  return Number(booking.bus_price) * count
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405)

  const secret = firstSecret(['ELICATE_WEBHOOK_SECRET', 'ELICATE_PAY_WEBHOOK_SECRET'])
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

  let payload: unknown
  try {
    payload = JSON.parse(raw)
  } catch {
    return json({ error: 'Invalid JSON' }, 400)
  }

  const parsed = parseWebhook(payload)
  if (parsed.kind === 'test') return json({ ok: true, ignored: true, event: 'payment.test' })
  if (parsed.kind === 'ignore') return json({ ok: true, ignored: true, event: parsed.event })
  if (parsed.kind === 'invalid') return json({ error: parsed.error }, parsed.status)

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? ''
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
  if (!supabaseUrl || !serviceKey) {
    return json({ error: 'Payment webhook is not configured.' }, 503)
  }

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })

  if (parsed.amount !== null || parsed.currency !== null) {
    const { data: booking, error } = await admin
      .from('bookings')
      .select('id, bus_price, passengers')
      .eq('id', parsed.bookingId)
      .maybeSingle()
    if (error || !booking) return json({ error: 'Booking not found' }, 404)
    if (parsed.currency !== null && parsed.currency !== 'ZMW') {
      return json({ error: 'Currency does not match this booking' }, 422)
    }
    if (parsed.amount !== null && !amountMatches(parsed.amount, chargeAmount(booking))) {
      return json({ error: 'Amount does not match the booking fare' }, 422)
    }
  }

  const { data, error } = await admin.rpc('apply_payment_webhook', {
    _booking_id: parsed.bookingId,
    _transaction_id: parsed.transactionId,
    _event: parsed.event,
  })
  if (error) {
    console.error('payment-webhook apply failed')
    return json({ error: 'Could not record payment' }, 500)
  }

  const result = data && typeof data === 'object' ? data as { error?: string; ok?: boolean } : {}
  if (result.error === 'not_found') return json({ error: 'Booking not found' }, 404)
  return json(result ?? { ok: true })
})
