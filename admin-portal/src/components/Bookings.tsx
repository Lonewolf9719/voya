import { useEffect, useState, useCallback } from 'react'
import { supabase } from '../lib/supabase'
import { bookingAmounts, formatZmw } from '../lib/money'

interface Booking {
  id: string
  reference: string
  user_id: string
  status: string
  bus_price: number
  fare_subtotal: number | string | null
  booking_fee: number | string | null
  total_amount: number | string | null
  operator_payout: number | string | null
  platform_fee: number | string | null
  passengers: unknown[] | null
  booked_at: string
  bus_origin: string | null
  bus_destination: string | null
  bus_departure_time: string | null
}

const STATUS_FILTERS = [
  { value: null, label: 'All' },
  { value: 'Pending Payment', label: 'Pending' },
  { value: 'Confirmed', label: 'Confirmed' },
  { value: 'Completed', label: 'Completed' },
  { value: 'Cancelled', label: 'Cancelled' },
  { value: 'Payment Failed', label: 'Failed' },
]

const STATUS_COLORS: Record<string, string> = {
  'Pending Payment': '#EAB308',
  Confirmed: '#10B981',
  'Checked-in': '#60A5FA',
  Completed: '#60A5FA',
  Cancelled: '#EF4444',
  'Payment Failed': '#EF4444',
}

function StatusBadge({ status }: { status: string }) {
  const color = STATUS_COLORS[status] ?? '#5A6070'
  return (
    <span
      className="text-[10px] font-bold uppercase tracking-wider px-2 py-1 rounded-md"
      style={{ color, backgroundColor: `${color}18`, border: `1px solid ${color}30` }}
    >
      {status}
    </span>
  )
}

export default function Bookings() {
  const [bookings, setBookings] = useState<Booking[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [search, setSearch] = useState('')
  const [statusFilter, setStatusFilter] = useState<string | null>(null)

  const load = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      let query = supabase
        .from('bookings')
        .select('id, reference, user_id, status, bus_price, fare_subtotal, booking_fee, total_amount, operator_payout, platform_fee, passengers, booked_at, bus_origin, bus_destination, bus_departure_time')
        .order('booked_at', { ascending: false })
        .limit(150)

      if (statusFilter) query = query.eq('status', statusFilter)

      const { data, error: err } = await query
      if (err) throw err
      setBookings((data ?? []) as unknown as Booking[])
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : 'Failed to load bookings')
    } finally {
      setLoading(false)
    }
  }, [statusFilter])

  useEffect(() => { load() }, [load])

  async function cancelBooking(id: string) {
    const { error: err } = await supabase.rpc('admin_cancel_booking', { _booking_id: id })
    if (err) {
      setError(err.message)
      return
    }
    setBookings(prev => prev.map(b => b.id === id ? { ...b, status: 'Cancelled' } : b))
  }

  const filtered = bookings.filter(b => {
    if (!search) return true
    const q = search.toLowerCase()
    return (
      b.reference?.toLowerCase().includes(q) ||
      b.bus_origin?.toLowerCase().includes(q) ||
      b.bus_destination?.toLowerCase().includes(q)
    )
  })

  return (
    <div>
      <div className="mb-8">
        <h2 className="text-white text-2xl font-black tracking-tight">Bookings</h2>
        <p className="text-[#5A6070] text-sm mt-1">All platform bookings</p>
      </div>

      {/* Filters */}
      <div className="flex flex-wrap items-center gap-3 mb-6">
        <input
          type="text"
          value={search}
          onChange={e => setSearch(e.target.value)}
          placeholder="Search reference, route…"
          className="bg-[#0F0F1C] border border-[#1C1C30] rounded-lg px-4 py-2 text-white text-sm placeholder-[#2A2A40] focus:outline-none focus:border-[#EAB308] w-64 transition-colors"
        />
        <div className="flex gap-2">
          {STATUS_FILTERS.map(f => (
            <button
              key={String(f.value)}
              onClick={() => setStatusFilter(f.value)}
              className={`text-xs font-semibold px-3 py-1.5 rounded-lg border transition-all ${
                statusFilter === f.value
                  ? 'bg-[#EAB308]/15 text-[#EAB308] border-[#EAB308]/30'
                  : 'text-[#5A6070] border-[#1C1C30] hover:text-white hover:border-[#2A2A40]'
              }`}
            >
              {f.label}
            </button>
          ))}
        </div>
        <button onClick={load} className="ml-auto text-[#5A6070] hover:text-[#EAB308] text-xs font-semibold transition-colors">
          ↻ Refresh
        </button>
      </div>

      {loading && (
        <div className="flex items-center gap-3 text-[#5A6070] text-sm">
          <div className="w-4 h-4 rounded-full border-2 border-[#EAB308] border-t-transparent animate-spin" />
          Loading…
        </div>
      )}

      {error && (
        <div className="bg-[#EF4444]/10 border border-[#EF4444]/30 rounded-xl p-5">
          <p className="text-[#EF4444] text-sm">{error}</p>
        </div>
      )}

      {!loading && !error && (
        <>
          <div className="text-[#5A6070] text-xs mb-3">{filtered.length} booking{filtered.length !== 1 ? 's' : ''}</div>
          <div className="space-y-2">
            {filtered.length === 0 && (
              <div className="bg-[#0F0F1C] border border-[#1C1C30] rounded-xl p-10 text-center">
                <p className="text-[#5A6070] text-sm">No bookings found</p>
              </div>
            )}
            {filtered.map(b => {
              const amounts = bookingAmounts(b)
              return (
              <div key={b.id} className="bg-[#0F0F1C] border border-[#1C1C30] hover:border-[#2A2A40] rounded-xl px-5 py-4 flex items-center gap-4 transition-colors">
                <div className="flex-1 min-w-0">
                  <div className="flex items-center gap-2 mb-1">
                    <span className="text-[#EAB308] text-xs font-bold font-mono">{b.reference ?? b.id.slice(0, 8)}</span>
                    <StatusBadge status={b.status} />
                  </div>
                  <p className="text-white text-sm font-semibold truncate">
                    {b.bus_origin ?? '—'} → {b.bus_destination ?? '—'}
                  </p>
                  <p className="text-[#5A6070] text-xs mt-0.5">
                    {b.booked_at ? new Date(b.booked_at).toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' }) : '—'}
                    {b.bus_departure_time ? <> · Departs {b.bus_departure_time}</> : null}
                  </p>
                </div>
                <div className="text-right flex-shrink-0">
                  <p className="text-white text-sm font-bold">{formatZmw(amounts.total)}</p>
                  <p className="text-[#5A6070] text-[10px] mt-0.5">
                    Fare {formatZmw(amounts.fare)} · Fee {formatZmw(amounts.fee)} · Payout {formatZmw(amounts.payout)}
                  </p>
                  {b.status !== 'Cancelled' && b.status !== 'Completed' && (
                    <button
                      onClick={() => cancelBooking(b.id)}
                      className="text-[#EF4444]/60 hover:text-[#EF4444] text-[10px] font-semibold mt-1 transition-colors"
                    >
                      Cancel
                    </button>
                  )}
                </div>
              </div>
              )
            })}
          </div>
        </>
      )}
    </div>
  )
}
