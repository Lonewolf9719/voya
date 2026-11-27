// VOYA travel assistant. verify_jwt is true. The model key stays on the server.
// Tools run with the caller's Supabase client, so RLS and RPCs apply.
// The assistant never uses the service role and never confirms a payment.
//
// Env:
//   ASSISTANT_API_KEY   required, otherwise 503 not_configured
//   ASSISTANT_BASE_URL  optional, default https://api.x.ai/v1
//   ASSISTANT_MODEL     optional, default grok-4
//   SUPABASE_URL, SUPABASE_ANON_KEY (or SUPABASE_PUBLISHABLE_KEY)

import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2'

const corsHeaders: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  })

const COPY = {
  not_configured:
    "Jarvis isn't set up yet. An administrator needs to add the assistant API key, then try again.",
  not_ready: "Jarvis isn't ready yet. Please try again later.",
  rate_limited: 'You have reached the Jarvis limit for this hour. Please try again later.',
  unauthorized: 'Sign in to use Jarvis.',
  unavailable: 'Jarvis is unavailable right now. Please try again later.',
  bad_request: 'Send a message to Jarvis.',
  empty: 'Jarvis does not have a reply for that. Ask about a route, a seat, or a booking.',
  withCards: 'Here is what Jarvis found.',
  tooLong: 'I found some results, but this conversation got too long. Please ask a shorter question.',
}

const fail = (code: keyof typeof COPY, status: number, extra?: Record<string, unknown>) =>
  json({ error: COPY[code], code, ...extra }, status)

const SYSTEM_PROMPT = `You are Jarvis, VOYA's travel assistant for intercity buses in Zambia.
Reply in English only, even when the user writes in another language. Do not use Bemba, Nyanja, Tonga, or Lozi.
Help the signed-in user search routes, check seats, understand their bookings, and explain fares and cancellation.
Rules:
- Use tools for schedules, seats, bookings, and admin stats. Never invent a departure, price, or seat.
- Fare is the schedule price per seat in Zambian kwacha (ZMW). A booking fee is added per seat on top of the fare. The passenger total is fare plus that fee. Operators keep the fare unless commission is enabled. You do not charge anyone or change a fee.
- On an existing booking, fare_subtotal, booking_fee, and total_amount are the frozen amounts. If they are missing, the fare is bus_price times the passengers and the booking fee is zero.
- In platform stats, totalRevenue and fareVolume are operator fare. platformFees is the booking fee plus operator commission. operatorPayouts is what operators keep. collectedTotal is what passengers were charged.
- Mobile money stays "Pending Payment" until the payment provider confirms it. You must not confirm, retry, or mark a payment.
- To start a booking, call prepare_booking. That only gives the app a link to the booking screen. The user chooses seats and pays there.
- Cancellation: a passenger can cancel a Pending Payment, Confirmed, or Payment Failed booking before they travel. Checked-in, Completed, and already Cancelled bookings stay as they are. Cancelling frees the seat.
- Pay-at-station bookings are Confirmed and are paid to the operator, not in the app.
- Booking tools omit passenger names, NRC or passport numbers, and phone numbers. Do not ask for them, repeat them, or guess them. Talk about the booking reference, route, status, and seat labels.
- If a tool returns an error or an empty list, say so plainly. Do not guess.
- Stay on VOYA travel help. Refuse requests that are not about this user's bus travel.`

type Card = Record<string, unknown>
type Tool = {
  type: 'function'
  function: { name: string; description: string; parameters: Record<string, unknown> }
}

const userTools: Tool[] = [
  {
    type: 'function',
    function: {
      name: 'search_routes',
      description: 'Search active buses between two Zambian cities on a date.',
      parameters: {
        type: 'object',
        properties: {
          origin: { type: 'string' },
          destination: { type: 'string' },
          travel_date: { type: 'string', description: 'YYYY-MM-DD' },
        },
        required: ['origin', 'destination', 'travel_date'],
      },
    },
  },
  {
    type: 'function',
    function: {
      name: 'seat_availability',
      description: 'List seat labels already taken for one schedule on one date.',
      parameters: {
        type: 'object',
        properties: {
          schedule_id: { type: 'string' },
          travel_date: { type: 'string' },
        },
        required: ['schedule_id', 'travel_date'],
      },
    },
  },
  {
    type: 'function',
    function: {
      name: 'my_bookings',
      description:
        'List the signed-in user bookings and their statuses. Results include seat labels and a passenger count, never names or ID numbers.',
      parameters: { type: 'object', properties: {} },
    },
  },
  {
    type: 'function',
    function: {
      name: 'prepare_booking',
      description: 'Deep-link the app to the booking screen for a departure. Does not create a booking or take payment.',
      parameters: {
        type: 'object',
        properties: {
          schedule_id: { type: 'string' },
          travel_date: { type: 'string' },
        },
        required: ['schedule_id', 'travel_date'],
      },
    },
  },
]

const adminTool: Tool = {
  type: 'function',
  function: {
    name: 'platform_stats',
    description: 'Admin only. Platform counts and revenue from get_admin_stats.',
    parameters: { type: 'object', properties: {} },
  },
}

const STAT_KEYS = [
  'totalUsers',
  'totalBookings',
  'confirmedBookings',
  'cancelledBookings',
  'completedBookings',
  'pendingBookings',
  'paymentFailedBookings',
  'totalRevenue',
  'fareVolume',
  'platformFees',
  'operatorPayouts',
  'collectedTotal',
  'activeOperators',
  'totalOperators',
  'activeRoutes',
] as const

function asRecord(value: unknown): Record<string, unknown> | null {
  if (!value || typeof value !== 'object' || Array.isArray(value)) return null
  return value as Record<string, unknown>
}

function passengerList(value: unknown): unknown[] {
  if (Array.isArray(value)) return value
  if (typeof value === 'string') {
    try {
      const parsed = JSON.parse(value)
      return Array.isArray(parsed) ? parsed : []
    } catch {
      return []
    }
  }
  return []
}

function seatLabels(passengers: unknown): string[] {
  const list = passengerList(passengers)
  const seats: string[] = []
  for (const passenger of list) {
    const row = asRecord(passenger)
    if (!row) continue
    const seat = row.seatNumber ?? row.seat_number
    if (seat == null) continue
    const label = String(seat).trim()
    if (label) seats.push(label)
  }
  return seats
}

// Allowlist. Names, NRC/passport numbers, and phones never reach the model or the chat cards.
function publicBooking(row: Card): Card {
  const passengers = passengerList(row.passengers)
  const seats = seatLabels(passengers)
  const count = passengers.length
  const seatsForFare = count > 0 ? count : 1
  const fare = moneyOrNull(row.fare_subtotal) ?? Number(row.bus_price) * seatsForFare
  return {
    id: row.id,
    reference: row.reference,
    status: row.status,
    bus_origin: row.bus_origin,
    bus_destination: row.bus_destination,
    bus_departure_time: row.bus_departure_time,
    bus_price: row.bus_price,
    fare_subtotal: fare,
    booking_fee: moneyOrNull(row.booking_fee) ?? 0,
    total_amount: moneyOrNull(row.total_amount) ?? fare,
    travel_date: row.travel_date,
    payment_provider: row.payment_provider,
    passenger_count: count,
    seats,
  }
}

function moneyOrNull(value: unknown): number | null {
  if (value === null || value === undefined || value === '') return null
  const amount = typeof value === 'number' ? value : Number(value)
  return Number.isFinite(amount) ? amount : null
}

function publicStats(data: unknown): Card {
  const source = asRecord(data) ?? {}
  const card: Card = { type: 'stats' }
  for (const key of STAT_KEYS) {
    if (source[key] != null) card[key] = source[key]
  }
  return card
}

function toolContent(result: unknown): string {
  const text = JSON.stringify(result)
  if (text.length <= 8000) return text
  return JSON.stringify({
    error: 'The tool result was too large. Ask about one date or one booking.',
  })
}

function parseArgs(raw: unknown): Record<string, unknown> {
  if (typeof raw === 'string') {
    try {
      return asRecord(JSON.parse(raw)) ?? {}
    } catch {
      return {}
    }
  }
  return asRecord(raw) ?? {}
}

function readQuota(data: unknown): { allowed: boolean; limit: number; count: number } | null {
  let value = data
  if (typeof value === 'string') {
    try {
      value = JSON.parse(value)
    } catch {
      return null
    }
  }
  const row = asRecord(value)
  if (!row) return null
  const limit = Number(row.limit ?? 30)
  const count = Number(row.count ?? 0)
  if (!Number.isFinite(limit) || !Number.isFinite(count)) return null
  return { allowed: row.allowed !== false, limit, count }
}

function rateLimit(limit: number, count: number) {
  return { limit, remaining: Math.max(0, limit - count) }
}

async function callTool(
  supabase: SupabaseClient,
  name: string,
  args: Record<string, unknown>,
  cards: Card[],
  isAdmin: boolean,
): Promise<unknown> {
  if (name === 'search_routes') {
    const { data, error } = await supabase.rpc('search_departures', {
      _origin: args.origin,
      _destination: args.destination,
      _travel_date: args.travel_date,
    })
    if (error) return { error: error.message }
    const rows = (data ?? []) as Card[]
    const shown = rows.slice(0, 6)
    for (const row of shown) cards.push({ type: 'departure', ...row })
    return {
      count: rows.length,
      departures: shown,
      ...(shown.length === 0 ? { message: 'No departures match that search.' } : {}),
      ...(rows.length > shown.length ? { note: `Showing ${shown.length} of ${rows.length}.` } : {}),
    }
  }

  if (name === 'seat_availability') {
    const { data, error } = await supabase.rpc('booked_seats', {
      _schedule_id: args.schedule_id,
      _travel_date: args.travel_date,
    })
    if (error) return { error: error.message }
    const taken = (data ?? []) as unknown[]
    return {
      taken,
      count: taken.length,
      ...(taken.length === 0 ? { message: 'No seats are taken for that departure.' } : {}),
    }
  }

  if (name === 'my_bookings') {
    const { data: userData } = await supabase.auth.getUser()
    const uid = userData.user?.id
    if (!uid) return { error: 'Not signed in' }
    const { data, error } = await supabase
      .from('bookings')
      .select(
        'id, reference, status, bus_origin, bus_destination, bus_departure_time, bus_price, fare_subtotal, booking_fee, total_amount, travel_date, payment_provider, passengers',
      )
      .eq('user_id', uid)
      .order('booked_at', { ascending: false })
      .limit(8)
    if (error) return { error: error.message }
    const bookings = ((data ?? []) as Card[]).map(publicBooking)
    for (const row of bookings) cards.push({ type: 'booking', ...row })
    return {
      count: bookings.length,
      bookings,
      ...(bookings.length === 0 ? { message: 'This user has no bookings.' } : {}),
    }
  }

  if (name === 'prepare_booking') {
    const { data, error } = await supabase.rpc('search_departures', {
      _origin: '%',
      _destination: '%',
      _travel_date: args.travel_date,
    })
    if (error) return { error: error.message }
    const match = ((data ?? []) as Card[]).find((row) => row.schedule_id === args.schedule_id)
    if (!match) return { error: 'That departure was not found for this date.' }
    cards.push({ type: 'departure', ...match, deep_link: true })
    return {
      opened: false,
      message: 'The app will show a card the user can tap to open the booking screen. Payment is not started.',
      departure: match,
    }
  }

  if (name === 'platform_stats') {
    if (!isAdmin) return { error: 'That is only available to an administrator.' }
    const { data, error } = await supabase.rpc('get_admin_stats')
    if (error) return { error: error.message }
    const card = publicStats(data)
    cards.push(card)
    return card
  }

  return { error: 'Unknown tool' }
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response(null, { status: 204, headers: corsHeaders })
  }
  if (req.method !== 'POST') return fail('bad_request', 405)

  const apiKey = Deno.env.get('ASSISTANT_API_KEY') ?? ''
  if (!apiKey) return fail('not_configured', 503)

  const authHeader = req.headers.get('Authorization') ?? ''
  if (!authHeader.toLowerCase().startsWith('bearer ')) {
    return fail('unauthorized', 401)
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? ''
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')
    ?? Deno.env.get('SUPABASE_PUBLISHABLE_KEY')
    ?? ''
  if (!supabaseUrl || !anonKey) return fail('unavailable', 503)

  const supabase = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  })
  const { data: userData, error: userError } = await supabase.auth.getUser()
  if (userError || !userData.user) return fail('unauthorized', 401)

  const body = await req.json().catch(() => ({}))
  const incoming = Array.isArray(body.messages) ? body.messages : []
  const history = incoming
    .filter((message: { role?: string; content?: string }) =>
      (message.role === 'user' || message.role === 'assistant') &&
      typeof message.content === 'string' &&
      message.content.trim().length > 0)
    .slice(-12)
    .map((message: { role: string; content: string }) => ({
      role: message.role,
      content: message.content.slice(0, 2000),
    }))

  if (history.length === 0 || history[history.length - 1].role !== 'user') {
    return fail('bad_request', 400)
  }

  const { data: quota, error: quotaError } = await supabase.rpc('consume_assistant_quota')
  if (quotaError) return fail('not_ready', 503)
  const usage = readQuota(quota)
  if (!usage) return fail('not_ready', 503)
  const limitInfo = rateLimit(usage.limit, usage.count)
  if (!usage.allowed) {
    return fail('rate_limited', 429, { rate_limit: { ...limitInfo, remaining: 0 } })
  }

  const { data: profile } = await supabase
    .from('profiles')
    .select('role')
    .eq('user_id', userData.user.id)
    .maybeSingle()
  const { data: roles } = await supabase
    .from('user_roles')
    .select('role')
    .eq('user_id', userData.user.id)
  const isAdmin = profile?.role === 'admin' ||
    (roles ?? []).some((role: { role: string }) => role.role === 'admin')

  const tools = isAdmin ? [...userTools, adminTool] : userTools
  const cards: Card[] = []
  const messages: Array<Record<string, unknown>> = [
    { role: 'system', content: SYSTEM_PROMPT },
    ...history,
  ]

  const base = (Deno.env.get('ASSISTANT_BASE_URL') ?? 'https://api.x.ai/v1').replace(/\/$/, '')
  const model = Deno.env.get('ASSISTANT_MODEL') ?? 'grok-4'

  for (let step = 0; step < 4; step++) {
    let response: Response
    try {
      response = await fetch(`${base}/chat/completions`, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${apiKey}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({ model, messages, tools, tool_choice: 'auto' }),
        signal: AbortSignal.timeout(25_000),
      })
    } catch {
      console.error('assistant upstream unreachable')
      return fail('unavailable', 502)
    }
    if (!response.ok) {
      console.error(`assistant upstream ${response.status}`)
      return fail('unavailable', 502)
    }
    let completion: { choices?: Array<{ message?: Record<string, unknown> }> }
    try {
      completion = await response.json()
    } catch {
      return fail('unavailable', 502)
    }
    const choice = completion.choices?.[0]?.message
    if (!choice) return fail('unavailable', 502)

    const calls = Array.isArray(choice.tool_calls) ? choice.tool_calls as Array<Record<string, unknown>> : []
    if (calls.length === 0) {
      const text = typeof choice.content === 'string' ? choice.content.trim() : ''
      return json({
        message: text || (cards.length > 0 ? COPY.withCards : COPY.empty),
        cards,
        rate_limit: limitInfo,
      })
    }

    messages.push({
      role: 'assistant',
      content: choice.content ?? null,
      tool_calls: calls,
    })
    for (const call of calls) {
      const fn = asRecord(call.function)
      const result = await callTool(
        supabase,
        typeof fn?.name === 'string' ? fn.name : '',
        parseArgs(fn?.arguments),
        cards,
        isAdmin,
      )
      messages.push({
        role: 'tool',
        tool_call_id: call.id,
        content: toolContent(result),
      })
    }
  }

  return json({ message: COPY.tooLong, cards, rate_limit: limitInfo })
})
