// Starts a mobile-money charge for a booking the caller owns.
// The client may send only { booking_id }. Amount, phone, and network are read
// from the booking. bus_price is the per-seat fare; the charge is
// bus_price * passenger count. This function never sets status to Confirmed.
//
// Env: SUPABASE_URL, SUPABASE_ANON_KEY (or SUPABASE_PUBLISHABLE_KEY),
// ELICATE_API_URL, ELICATE_API_KEY. Service role is not required.

import { createClient } from 'npm:@supabase/supabase-js@2'

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })

function networkFor(provider: string): string {
  switch (provider) {
    case 'airtel_money':
      return 'AIRTEL'
    case 'zamtel_kwacha':
      return 'ZAMTEL'
    default:
      return 'MTN'
  }
}

function chargeAmount(booking: { bus_price: number; passengers: unknown }): number {
  const count = Array.isArray(booking.passengers) && booking.passengers.length > 0
    ? booking.passengers.length
    : 1
  return Number(booking.bus_price) * count
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405)

  const authHeader = req.headers.get('Authorization') ?? ''
  if (!authHeader.toLowerCase().startsWith('bearer ')) {
    return json({ error: 'Unauthorized' }, 401)
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? ''
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')
    ?? Deno.env.get('SUPABASE_PUBLISHABLE_KEY')
    ?? ''
  if (!supabaseUrl || !anonKey) {
    return json({ error: 'Payment is not configured.' }, 503)
  }

  let bookingId = ''
  try {
    const body = await req.json()
    bookingId = typeof body?.booking_id === 'string' ? body.booking_id : ''
  } catch {
    return json({ error: 'booking_id is required' }, 400)
  }
  if (!bookingId) return json({ error: 'booking_id is required' }, 400)

  const supabase = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  })

  const { data: userData, error: userError } = await supabase.auth.getUser()
  if (userError || !userData.user) return json({ error: 'Unauthorized' }, 401)

  const { data: booking, error: bookingError } = await supabase
    .from('bookings')
    .select('id, user_id, bus_price, passengers, payment_phone, payment_provider, status, reference')
    .eq('id', bookingId)
    .maybeSingle()

  if (bookingError || !booking || booking.user_id !== userData.user.id) {
    return json({ error: 'Booking not found' }, 404)
  }
  if (booking.status !== 'Pending Payment' && booking.status !== 'Payment Failed') {
    return json({ error: 'This booking is not awaiting payment' }, 409)
  }
  const phone = (booking.payment_phone ?? '').trim()
  if (phone.length < 9) {
    return json({ error: 'This booking has no mobile money number' }, 400)
  }

  const amount = chargeAmount(booking)
  const currency = 'ZMW'
  const providerUrl = Deno.env.get('ELICATE_API_URL') ?? ''
  const providerKey = Deno.env.get('ELICATE_API_KEY') ?? ''
  if (!providerUrl || !providerKey) {
    return json({
      error: 'Mobile money is not configured yet. Your booking is saved — try again once payments are enabled.',
    }, 503)
  }

  const providerResponse = await fetch(providerUrl, {
    method: 'POST',
    headers: {
      Authorization: `Bearer ${providerKey}`,
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      phone,
      amount,
      currency,
      reference: booking.reference,
      booking_id: booking.id,
      network: networkFor(booking.payment_provider),
    }),
  })

  const providerBody = await providerResponse.json().catch(() => ({}))
  if (!providerResponse.ok) {
    return json({ error: 'The payment provider rejected the request. You can retry.' }, 502)
  }

  const transactionId = String(
    providerBody.transaction_id ?? providerBody.id ?? providerBody.reference ?? '',
  )

  const { error: touchError } = await supabase.rpc('touch_payment_attempt', {
    _booking_id: booking.id,
    _transaction_id: transactionId,
  })
  if (touchError) {
    return json({ error: 'Payment started but could not be recorded. Contact support with your reference.' }, 500)
  }

  return json({
    status: 'initiated',
    booking_id: booking.id,
    reference: booking.reference,
    amount,
    currency,
  })
})
