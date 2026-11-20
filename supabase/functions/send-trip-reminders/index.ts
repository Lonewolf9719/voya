// Daily trip reminders. verify_jwt is false because pg_cron has no user JWT.
// Require header x-cron-secret (any capitalisation) to match CRON_SECRET.
// 503 if CRON_SECRET is unset. 401 if the header is missing or wrong.
// Bookings have no foreign key to bus_schedules; route text is the bus_* columns.
//
// The live cron job posts only Content-Type. After this function is deployed,
// update that job or reminders return 401. Do not put CRON_SECRET in the app.
// The exact SQL is in supabase/cron_send_trip_reminders.sql.
//
// Env: CRON_SECRET, SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, FCM_SERVER_KEY (optional).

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

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405)

  const secret = Deno.env.get('CRON_SECRET') ?? ''
  if (!secret) return json({ error: 'Trip reminders are not configured.' }, 503)

  const provided = req.headers.get('x-cron-secret') ?? ''
  if (!provided || !timingSafeEqual(provided, secret)) {
    return json({ error: 'Unauthorized' }, 401)
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? ''
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
  if (!supabaseUrl || !serviceKey) {
    return json({ error: 'Trip reminders are not configured.' }, 503)
  }

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })

  const tomorrow = new Date()
  tomorrow.setUTCDate(tomorrow.getUTCDate() + 1)
  const travelDate = tomorrow.toISOString().slice(0, 10)

  const { data: bookings, error } = await admin
    .from('bookings')
    .select('id, user_id, reference, bus_origin, bus_destination, bus_departure_time, travel_date, status')
    .eq('travel_date', travelDate)
    .eq('status', 'Confirmed')

  if (error) return json({ error: 'Could not load bookings' }, 500)

  const rows = bookings ?? []
  const userIds = [...new Set(rows.map((row) => row.user_id))]
  const tokensByUser = new Map<string, string[]>()
  if (userIds.length > 0) {
    const { data: tokens } = await admin
      .from('device_tokens')
      .select('user_id, token')
      .in('user_id', userIds)
    for (const token of tokens ?? []) {
      const list = tokensByUser.get(token.user_id) ?? []
      list.push(token.token)
      tokensByUser.set(token.user_id, list)
    }
  }

  const fcmKey = Deno.env.get('FCM_SERVER_KEY') ?? ''
  let sent = 0
  for (const booking of rows) {
    const title = 'Trip tomorrow'
    const body = `${booking.bus_origin} → ${booking.bus_destination} at ${booking.bus_departure_time}. Ref ${booking.reference}.`
    for (const token of tokensByUser.get(booking.user_id) ?? []) {
      if (!fcmKey) continue
      const response = await fetch('https://fcm.googleapis.com/fcm/send', {
        method: 'POST',
        headers: {
          Authorization: `key=${fcmKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({ to: token, notification: { title, body } }),
      })
      if (response.ok) sent += 1
    }
  }

  return json({ ok: true, bookings: rows.length, sent })
})
