import { useState } from 'react'
import { supabase } from '../lib/supabase'

interface AssistantCard {
  type?: string
  [key: string]: unknown
}

interface RateLimit {
  limit?: number
  remaining?: number
}

interface Turn {
  role: 'user' | 'assistant'
  text: string
  cards?: AssistantCard[]
  local?: boolean
}

const PROMPTS = [
  'How many bookings are confirmed?',
  'Summarize platform stats',
  'What should I know about pending payments?',
]

const DROPPED_KEYS = new Set([
  'name',
  'nrc',
  'idNumber',
  'id_number',
  'nrcNumber',
  'passport',
  'phone',
  'passenger_name',
  'passenger_phone',
  'passenger_id',
  'payment_phone',
  'passengers',
])

const STAT_LABELS: { key: string; label: string }[] = [
  { key: 'totalUsers', label: 'Users' },
  { key: 'totalBookings', label: 'Bookings' },
  { key: 'confirmedBookings', label: 'Confirmed' },
  { key: 'pendingBookings', label: 'Pending payment' },
  { key: 'paymentFailedBookings', label: 'Payment failed' },
  { key: 'cancelledBookings', label: 'Cancelled' },
  { key: 'completedBookings', label: 'Completed' },
  { key: 'activeOperators', label: 'Active operators' },
  { key: 'totalOperators', label: 'Operators' },
  { key: 'activeRoutes', label: 'Active routes' },
  { key: 'totalRevenue', label: 'Revenue (ZMW)' },
]

function messageForCode(code: string): string {
  switch (code) {
    case 'not_configured':
      return "Jarvis isn't set up yet. An administrator needs to add the assistant API key, then try again."
    case 'not_ready':
      return "Jarvis isn't ready yet. Please try again later."
    case 'rate_limited':
      return 'You have reached the Jarvis limit for this hour. Please try again later.'
    case 'unauthorized':
      return 'Sign in to use Jarvis.'
    case 'not_deployed':
      return "Jarvis isn't available yet. The assistant service has not been deployed."
    case 'bad_request':
      return 'Send a message to Jarvis.'
    default:
      return 'Jarvis is unavailable right now. Please try again later.'
  }
}

function codeForStatus(status?: number): string {
  if (status === 400 || status === 405) return 'bad_request'
  if (status === 401) return 'unauthorized'
  if (status === 404) return 'not_deployed'
  if (status === 429) return 'rate_limited'
  return 'unavailable'
}

function asRecord(value: unknown): Record<string, unknown> | null {
  if (!value || typeof value !== 'object' || Array.isArray(value)) return null
  return value as Record<string, unknown>
}

function looksTechnical(value: string): boolean {
  const lower = value.toLowerCase()
  return lower.includes('functionsexception') ||
    lower.includes('edge function returned') ||
    lower.includes('non-2xx') ||
    lower.includes('jwt') ||
    lower.includes('<html')
}

function readRate(value: unknown): RateLimit | undefined {
  const row = asRecord(value)
  if (!row) return undefined
  const limit = typeof row.limit === 'number' ? row.limit : undefined
  const remaining = typeof row.remaining === 'number' ? row.remaining : undefined
  if (limit == null && remaining == null) return undefined
  return { limit, remaining }
}

function publicCard(raw: Record<string, unknown>): AssistantCard {
  const card: AssistantCard = { ...raw }
  const passengers = card.passengers
  if (card.seats == null && Array.isArray(passengers)) {
    const seats = passengers.flatMap(passenger => {
      const row = asRecord(passenger)
      if (!row) return []
      const seat = row.seatNumber ?? row.seat_number
      if (seat == null) return []
      const label = String(seat).trim()
      return label ? [label] : []
    })
    card.seats = seats
    if (card.passenger_count == null) card.passenger_count = passengers.length
  }
  for (const key of DROPPED_KEYS) delete card[key]
  return card
}

async function readInvokeFailure(err: unknown): Promise<{ message: string; code: string; rate?: RateLimit }> {
  let status: number | undefined
  let body: Record<string, unknown> | null = null
  const context = err && typeof err === 'object' && 'context' in err
    ? (err as { context?: unknown }).context
    : undefined
  if (context instanceof Response) {
    status = context.status
    try {
      const parsed = asRecord(await context.clone().json())
      body = parsed
    } catch {
      body = null
    }
  } else {
    body = asRecord(context)
    if (typeof body?.status === 'number') status = body.status
  }
  const serverCode = typeof body?.code === 'string' ? body.code.trim() : ''
  const code = serverCode || codeForStatus(status)
  if (code === 'unauthorized') {
    return { message: messageForCode(code), code, rate: readRate(body?.rate_limit) }
  }
  const serverError = ['error', 'message', 'msg']
    .map(key => body?.[key])
    .find(value => typeof value === 'string' && value.trim()) as string | undefined
  const message = serverError && !looksTechnical(serverError)
    ? serverError.trim()
    : messageForCode(code)
  return { message, code, rate: readRate(body?.rate_limit) }
}

function seatLabel(card: AssistantCard): string {
  if (Array.isArray(card.seats)) {
    const seats = card.seats.map(seat => String(seat).trim()).filter(Boolean)
    if (seats.length > 0) return `Seats ${seats.join(', ')}`
  }
  if (typeof card.passenger_count === 'number' && card.passenger_count > 0) {
    return card.passenger_count === 1 ? '1 passenger' : `${card.passenger_count} passengers`
  }
  return ''
}

function CardView({ card }: { card: AssistantCard }) {
  if (card.type === 'stats') {
    const lines = STAT_LABELS.filter(item => card[item.key] != null)
    if (lines.length === 0) return null
    return (
      <div className="mt-2 grid grid-cols-2 gap-1 text-[11px] text-[#C8CDD8]">
        {lines.map(item => (
          <span key={item.key}>{item.label}: {String(card[item.key])}</span>
        ))}
      </div>
    )
  }
  const booking = card.type === 'booking'
  const title = booking
    ? `${card.bus_origin ?? '—'} → ${card.bus_destination ?? '—'}`
    : `${card.origin ?? '—'} → ${card.destination ?? '—'}`
  const seats = seatLabel(card)
  const detail = booking
    ? `${card.reference ?? ''} · ${card.status ?? ''}${seats ? ` · ${seats}` : ''}`
    : `${card.departure_time ?? ''} · K${card.price ?? 0} · ${card.available_seats ?? 0} seats left`
  return (
    <div className="mt-2 rounded-lg border border-[#1C1C30] bg-[#08080F] px-3 py-2 text-left">
      <p className="text-xs font-semibold text-white">{title}</p>
      <p className="text-[11px] text-[#8B93A7]">{detail}</p>
    </div>
  )
}

export default function Assistant() {
  const [turns, setTurns] = useState<Turn[]>([
    {
      role: 'assistant',
      local: true,
      text: "I'm Jarvis. Ask about platform stats, bookings, or routes. Stats use your admin session. I cannot confirm a payment.",
    },
  ])
  const [draft, setDraft] = useState('')
  const [busy, setBusy] = useState(false)
  const [notice, setNotice] = useState<string | null>(null)
  const [noticeCode, setNoticeCode] = useState<string | null>(null)
  const [rate, setRate] = useState<RateLimit | null>(null)

  const started = turns.some(turn => turn.role === 'user')

  async function send(preset?: string) {
    const text = (preset ?? draft).trim()
    if (!text || busy) return
    const history = [...turns, { role: 'user' as const, text }]
    setTurns(history)
    if (!preset) setDraft('')
    setBusy(true)
    setNotice(null)
    setNoticeCode(null)
    const { data, error: err } = await supabase.functions.invoke('assistant', {
      body: {
        messages: history
          .filter(turn => !turn.local && turn.text.trim())
          .map(turn => ({ role: turn.role, content: turn.text })),
      },
    })
    setBusy(false)
    if (err) {
      const failure = await readInvokeFailure(err)
      if (failure.rate) setRate(failure.rate)
      setNotice(failure.message)
      setNoticeCode(failure.code)
      setTurns(prev => [...prev, { role: 'assistant', text: failure.message, local: true }])
      return
    }
    const payload = asRecord(data) ?? {}
    if (typeof payload.error === 'string' && !String(payload.message ?? '').trim()) {
      const failure = await readInvokeFailure({ context: payload })
      if (failure.rate) setRate(failure.rate)
      setNotice(failure.message)
      setNoticeCode(failure.code)
      setTurns(prev => [...prev, { role: 'assistant', text: failure.message, local: true }])
      return
    }
    const cards = Array.isArray(payload.cards)
      ? payload.cards.flatMap(card => {
          const row = asRecord(card)
          return row ? [publicCard(row)] : []
        })
      : []
    const nextRate = readRate(payload.rate_limit)
    if (nextRate) setRate(nextRate)
    const message = typeof payload.message === 'string' ? payload.message.trim() : ''
    setTurns(prev => [...prev, {
      role: 'assistant',
      text: message || (cards.length > 0
        ? 'Here is what Jarvis found.'
        : 'Jarvis does not have a reply for that. Ask about a route, a seat, or a booking.'),
      cards,
    }])
  }

  const warn = noticeCode === 'not_configured' ||
    noticeCode === 'not_ready' ||
    noticeCode === 'not_deployed' ||
    noticeCode === 'rate_limited'

  return (
    <div>
      <div className="mb-8">
        <h2 className="text-white text-2xl font-black tracking-tight">Jarvis</h2>
        <p className="text-[#5A6070] text-sm mt-1">English only. Jarvis uses your admin login. It cannot confirm a payment.</p>
      </div>
      <div className="bg-[#0F0F1C] border border-[#1C1C30] rounded-xl p-5 min-h-[420px] flex flex-col">
        <div className="flex-1 space-y-3">
          {turns.map((turn, index) => (
            <div key={index} className={turn.role === 'user' ? 'text-right' : 'text-left'}>
              <div className={`inline-block max-w-[80%] rounded-xl px-4 py-2 text-sm ${
                turn.role === 'user' ? 'bg-[#EAB308] text-black' : 'bg-[#15152A] text-white'
              }`}>
                {turn.text}
                {turn.cards?.map((card, cardIndex) => (
                  <CardView key={cardIndex} card={card} />
                ))}
              </div>
            </div>
          ))}
          {busy && <p className="text-[#5A6070] text-sm">Jarvis is thinking…</p>}
          {!started && !busy && (
            <div className="flex flex-wrap gap-2 pt-2">
              {PROMPTS.map(prompt => (
                <button
                  key={prompt}
                  type="button"
                  onClick={() => void send(prompt)}
                  className="text-xs text-[#EAB308] border border-[#EAB308]/30 rounded-full px-3 py-1 hover:bg-[#EAB308]/10"
                >
                  {prompt}
                </button>
              ))}
            </div>
          )}
        </div>
        {notice && (
          <p className={`text-xs mt-3 ${warn ? 'text-[#EAB308]' : 'text-[#EF4444]'}`}>{notice}</p>
        )}
        {typeof rate?.remaining === 'number' && (
          <p className="text-[#5A6070] text-[11px] mt-2">
            {rate?.remaining} Jarvis messages left this hour
          </p>
        )}
        <div className="flex gap-2 mt-3">
          <input
            value={draft}
            onChange={e => setDraft(e.target.value)}
            onKeyDown={e => { if (e.key === 'Enter') void send() }}
            disabled={busy}
            placeholder="Ask Jarvis about bookings, routes, or stats"
            className="flex-1 bg-[#08080F] border border-[#1C1C30] rounded-lg px-4 py-2 text-white text-sm disabled:opacity-50"
          />
          <button
            type="button"
            onClick={() => void send()}
            disabled={busy}
            className="bg-[#EAB308] text-black text-sm font-semibold rounded-lg px-4 disabled:opacity-50"
          >
            {busy ? '…' : 'Send'}
          </button>
        </div>
      </div>
    </div>
  )
}
