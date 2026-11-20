// VOYA travel assistant. verify_jwt is true. The model key stays on the server.
// Tools run with the caller's Supabase client, so RLS and RPCs apply.
// The assistant never uses the service role and never confirms a payment.
//
// Env:
//   ASSISTANT_API_KEY   required, otherwise 503
//   ASSISTANT_BASE_URL  optional, default https://api.x.ai/v1
//   ASSISTANT_MODEL     optional, default grok-4
//   SUPABASE_URL, SUPABASE_ANON_KEY (or SUPABASE_PUBLISHABLE_KEY)

import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2'

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })

const UNAVAILABLE = {
  error: "The travel assistant isn't available right now. Please try again later.",
}

const SYSTEM_PROMPT = `You are Jarvis, VOYA's travel assistant for intercity buses in Zambia.
Speak English. Help the signed-in user search routes, check seats, understand their bookings, and explain fares and cancellation.
Rules:
- Use tools for schedules, seats, bookings, and admin stats. Never invent a departure, price, or seat.
- Fare is the schedule price per seat in Zambian kwacha (ZMW). The total is that price times the number of passengers. You do not charge anyone.
- Mobile money stays "Pending Payment" until the payment provider confirms it. You must not confirm, retry, or mark a payment.
- To start a booking, call prepare_booking. That only gives the app a link to the booking screen. The user chooses seats and pays there.
- Cancellation: a passenger can cancel a Pending Payment, Confirmed, or Payment Failed booking before they travel. Checked-in, Completed, and already Cancelled bookings stay as they are. Cancelling frees the seat.
- Pay-at-station bookings are Confirmed and are paid to the operator, not in the app.
- If a tool returns an error, say so plainly. Do not guess.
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
      description: 'List the signed-in user bookings and their statuses.',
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

async function callTool(
  supabase: SupabaseClient,
  name: string,
  args: Record<string, unknown>,
  cards: Card[],
): Promise<unknown> {
  if (name === 'search_routes') {
    const { data, error } = await supabase.rpc('search_departures', {
      _origin: args.origin,
      _destination: args.destination,
      _travel_date: args.travel_date,
    })
    if (error) return { error: error.message }
    const rows = (data ?? []) as Card[]
    for (const row of rows.slice(0, 6)) {
      cards.push({ type: 'departure', ...row })
    }
    return rows
  }

  if (name === 'seat_availability') {
    const { data, error } = await supabase.rpc('booked_seats', {
      _schedule_id: args.schedule_id,
      _travel_date: args.travel_date,
    })
    if (error) return { error: error.message }
    return { taken: data ?? [] }
  }

  if (name === 'my_bookings') {
    const { data: userData } = await supabase.auth.getUser()
    const uid = userData.user?.id
    if (!uid) return { error: 'Not signed in' }
    const { data, error } = await supabase
      .from('bookings')
      .select('id, reference, status, bus_origin, bus_destination, bus_departure_time, bus_price, travel_date, payment_provider, passengers')
      .eq('user_id', uid)
      .order('booked_at', { ascending: false })
      .limit(8)
    if (error) return { error: error.message }
    const rows = (data ?? []) as Card[]
    for (const row of rows) cards.push({ type: 'booking', ...row })
    return rows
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
    const { data, error } = await supabase.rpc('get_admin_stats')
    if (error) return { error: error.message }
    return data
  }

  return { error: 'Unknown tool' }
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'Method not allowed' }, 405)

  const apiKey = Deno.env.get('ASSISTANT_API_KEY') ?? ''
  if (!apiKey) return json(UNAVAILABLE, 503)

  const authHeader = req.headers.get('Authorization') ?? ''
  if (!authHeader.toLowerCase().startsWith('bearer ')) {
    return json({ error: 'Unauthorized' }, 401)
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? ''
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')
    ?? Deno.env.get('SUPABASE_PUBLISHABLE_KEY')
    ?? ''
  if (!supabaseUrl || !anonKey) return json(UNAVAILABLE, 503)

  const supabase = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  })
  const { data: userData, error: userError } = await supabase.auth.getUser()
  if (userError || !userData.user) return json({ error: 'Unauthorized' }, 401)

  const { data: quota, error: quotaError } = await supabase.rpc('consume_assistant_quota')
  if (quotaError) {
    return json({ error: "The travel assistant isn't ready yet. Please try again later." }, 503)
  }
  if (quota && quota.allowed === false) {
    return json({ error: 'You have reached the assistant limit for this hour. Please try again later.' }, 429)
  }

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
    return json({ error: 'Send a message to the assistant.' }, 400)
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
    const response = await fetch(`${base}/chat/completions`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${apiKey}`,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ model, messages, tools, tool_choice: 'auto' }),
    })
    if (!response.ok) {
      console.error(`assistant upstream ${response.status}`)
      return json(UNAVAILABLE, 502)
    }
    const completion = await response.json()
    const choice = completion.choices?.[0]?.message
    if (!choice) return json(UNAVAILABLE, 502)

    const calls = choice.tool_calls ?? []
    if (calls.length === 0) {
      return json({ message: String(choice.content ?? '').trim(), cards })
    }

    messages.push(choice)
    for (const call of calls) {
      let args: Record<string, unknown> = {}
      try {
        args = JSON.parse(call.function?.arguments ?? '{}')
      } catch {
        args = {}
      }
      const result = await callTool(supabase, call.function?.name ?? '', args, cards)
      messages.push({
        role: 'tool',
        tool_call_id: call.id,
        content: JSON.stringify(result).slice(0, 8000),
      })
    }
  }

  return json({
    message: 'I found some results, but the conversation got too long. Please ask a shorter question.',
    cards,
  })
})
