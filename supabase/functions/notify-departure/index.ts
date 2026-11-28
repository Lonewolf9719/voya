// Push-only departure and delay alerts. verify_jwt is true.
// The caller must be a member of the schedule's operator. There is no SMS
// and no WhatsApp. Message text is a fixed template.
//
// Body: { bus_id, travel_date, kind: "delay" | "departed", delay_minutes? }
// delay_minutes is one of 15, 30, 60, 90.
//
// Env: FCM_SERVICE_ACCOUNT_JSON, SUPABASE_URL, SUPABASE_ANON_KEY,
// SUPABASE_SERVICE_ROLE_KEY.

import { createClient } from 'npm:@supabase/supabase-js@2'
import { departureAlertCopy, isDelayMinutes } from '../_shared/departure_alert.ts'
import { deleteStaleTokens, parseServiceAccount, sendPush } from '../_shared/fcm.ts'

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })

const DATE = /^\d{4}-\d{2}-\d{2}$/
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405)

  const authHeader = req.headers.get('Authorization') ?? ''
  if (!authHeader.toLowerCase().startsWith('bearer ')) return json({ error: 'Unauthorized' }, 401)

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? ''
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')
    ?? Deno.env.get('SUPABASE_PUBLISHABLE_KEY')
    ?? ''
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
  if (!supabaseUrl || !anonKey || !serviceKey) {
    return json({ error: 'Departure alerts are not configured' }, 503)
  }

  let body: { bus_id?: unknown; travel_date?: unknown; kind?: unknown; delay_minutes?: unknown }
  try {
    body = await req.json()
  } catch {
    return json({ error: 'Invalid JSON' }, 400)
  }

  const busId = typeof body.bus_id === 'string' ? body.bus_id.trim() : ''
  const travelDate = typeof body.travel_date === 'string' ? body.travel_date.trim() : ''
  const kind = body.kind === 'delay' || body.kind === 'departed' ? body.kind : ''
  if (!UUID.test(busId) || !DATE.test(travelDate) || !kind) {
    return json({ error: 'bus_id, travel_date, and kind are required' }, 400)
  }
  if (kind === 'delay' && !isDelayMinutes(body.delay_minutes)) {
    return json({ error: 'delay_minutes must be 15, 30, 60, or 90' }, 400)
  }
  if (kind === 'departed' && body.delay_minutes != null) {
    return json({ error: 'A departure notice does not take delay_minutes' }, 400)
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  })
  const { data: userData, error: userError } = await userClient.auth.getUser()
  if (userError || !userData.user) return json({ error: 'Unauthorized' }, 401)

  const admin = createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })

  const { data: schedule, error: scheduleError } = await admin
    .from('bus_schedules')
    .select('id, operator_id, origin, destination, departure_time')
    .eq('id', busId)
    .maybeSingle()
  if (scheduleError || !schedule) return json({ error: 'Schedule not found' }, 404)

  const { data: membership } = await admin
    .from('operator_members')
    .select('user_id')
    .eq('user_id', userData.user.id)
    .eq('operator_id', schedule.operator_id)
    .maybeSingle()
  if (!membership) return json({ error: 'Forbidden' }, 403)

  const { data: operator } = await admin
    .from('operators')
    .select('name')
    .eq('id', schedule.operator_id)
    .maybeSingle()

  let noticeId: string | null = null
  let alreadyRecorded = false
  const notice = {
    operator_id: schedule.operator_id,
    bus_id: busId,
    travel_date: travelDate,
    kind,
    delay_minutes: kind === 'delay' ? body.delay_minutes : null,
    created_by: userData.user.id,
  }
  const inserted = await admin.from('departure_notices').insert(notice).select('id').maybeSingle()
  if (inserted.error?.code === '23505') {
    alreadyRecorded = true
    const existing = await admin
      .from('departure_notices')
      .select('id')
      .eq('bus_id', busId)
      .eq('travel_date', travelDate)
      .eq('kind', 'departed')
      .order('created_at', { ascending: true })
      .limit(1)
      .maybeSingle()
    noticeId = existing.data?.id ?? null
  } else if (inserted.error || !inserted.data) {
    console.error('departure notice insert failed')
    return json({ error: 'Could not record the notice' }, 500)
  } else {
    noticeId = inserted.data.id
  }

  const { data: bookings, error: bookingsError } = await admin
    .from('bookings')
    .select('id, user_id, reference')
    .eq('bus_id', busId)
    .eq('travel_date', travelDate)
    .in('status', ['Confirmed', 'Checked-in'])
  if (bookingsError) return json({ error: 'Could not load bookings' }, 500)

  const rows = bookings ?? []
  const userIds = [...new Set(rows.map((row) => row.user_id).filter(Boolean))]
  const tokensByUser = new Map<string, string[]>()
  if (userIds.length > 0) {
    const { data: tokenRows } = await admin
      .from('device_tokens')
      .select('user_id, token')
      .in('user_id', userIds)
    for (const token of tokenRows ?? []) {
      const list = tokensByUser.get(token.user_id) ?? []
      list.push(token.token)
      tokensByUser.set(token.user_id, list)
    }
  }

  const copy = departureAlertCopy({
    operatorName: operator?.name ?? '',
    origin: schedule.origin ?? '',
    destination: schedule.destination ?? '',
    departureTime: schedule.departure_time ?? '',
    kind,
    delayMinutes: kind === 'delay' ? body.delay_minutes as number : null,
  })

  const rawAccount = Deno.env.get('FCM_SERVICE_ACCOUNT_JSON') ?? ''
  if (!rawAccount.trim()) {
    return json({
      ok: true,
      kind,
      notice_id: noticeId,
      already_recorded: alreadyRecorded,
      bookings: rows.length,
      push_configured: false,
      push_sent: 0,
      push_failed: 0,
      tokens_removed: 0,
    })
  }

  let account
  try {
    account = parseServiceAccount(rawAccount)
  } catch {
    return json({
      ok: true,
      kind,
      notice_id: noticeId,
      already_recorded: alreadyRecorded,
      bookings: rows.length,
      push_configured: false,
      push_sent: 0,
      push_failed: 0,
      tokens_removed: 0,
    })
  }

  let sent = 0
  let failed = 0
  const stale: string[] = []
  for (const booking of rows) {
    const tokens = tokensByUser.get(booking.user_id) ?? []
    if (tokens.length === 0) continue
    try {
      const result = await sendPush({
        account,
        tokens,
        title: copy.title,
        body: copy.body,
        data: {
          kind,
          bus_id: busId,
          travel_date: travelDate,
          booking_id: booking.id,
          reference: booking.reference ?? '',
        },
      })
      sent += result.sent
      failed += result.failed
      stale.push(...result.staleTokens)
    } catch {
      failed += tokens.length
    }
  }

  const uniqueStale = [...new Set(stale)]
  await deleteStaleTokens(admin, uniqueStale)

  return json({
    ok: true,
    kind,
    notice_id: noticeId,
    already_recorded: alreadyRecorded,
    bookings: rows.length,
    push_configured: true,
    push_sent: sent,
    push_failed: failed,
    tokens_removed: uniqueStale.length,
  })
})
