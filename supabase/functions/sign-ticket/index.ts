// Signs a confirmed ticket. verify_jwt is true.
// The caller must already be allowed to read the booking (passenger, operator
// member, or admin). Payment success calls issueTicket in-process instead.
// POST { "booking_id": "<uuid>" } or { "action": "publish_key" }.
//
// Env: TICKET_SIGNING_PRIVATE_KEY, optional TICKET_SIGNING_KEY_ID,
// SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY.

import { createClient } from 'npm:@supabase/supabase-js@2'
import { issueTicket, publishSigningKey } from '../_shared/ticket.ts'

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })

function adminClient() {
  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? ''
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
  if (!supabaseUrl || !serviceKey) return null
  return createClient(supabaseUrl, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  })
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
  if (!supabaseUrl || !anonKey) return json({ error: 'Ticket signing is not configured' }, 503)

  let body: { booking_id?: unknown; action?: unknown }
  try {
    body = await req.json()
  } catch {
    return json({ error: 'Invalid JSON' }, 400)
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  })
  const { data: userData, error: userError } = await userClient.auth.getUser()
  if (userError || !userData.user) return json({ error: 'Unauthorized' }, 401)

  const admin = adminClient()
  if (!admin) return json({ error: 'Ticket signing is not configured' }, 503)

  try {
    if (body.action === 'publish_key') {
      return json(await publishSigningKey(admin))
    }

    const bookingId = typeof body.booking_id === 'string' ? body.booking_id : ''
    if (!bookingId) return json({ error: 'booking_id is required' }, 400)

    const { data: visible, error: visibleError } = await userClient
      .from('bookings')
      .select('id')
      .eq('id', bookingId)
      .maybeSingle()
    if (visibleError || !visible) return json({ error: 'Booking not found' }, 404)

    const issued = await issueTicket(admin, bookingId)
    if (!issued.signed && issued.reason === 'not_found') return json({ error: 'Booking not found' }, 404)
    if (!issued.signed && issued.reason === 'not_confirmed') {
      return json({ error: 'Ticket is not confirmed yet' }, 409)
    }
    if (!issued.signed) return json({ error: 'Could not sign this ticket' }, 500)
    return json(issued)
  } catch (error) {
    const message = error instanceof Error ? error.message : ''
    if (message === 'Ticket signing is not configured') {
      return json({ error: 'Ticket signing is not configured' }, 503)
    }
    console.error('sign-ticket failed')
    return json({ error: 'Could not sign this ticket' }, 500)
  }
})
