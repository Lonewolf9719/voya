import { useEffect, useState, useCallback } from 'react'
import { supabase } from '../lib/supabase'
import { formatZmw } from '../lib/money'

interface Stats {
  totalBookings: number
  totalRevenue: number
  fareVolume: number
  platformFees: number
  operatorPayouts: number
  totalUsers: number
  totalOperators: number
  pendingBookings: number
  confirmedBookings: number
  cancelledBookings: number
  completedBookings: number
}

interface KpiCardProps {
  label: string
  value: string | number
  sub?: string
  accent: string
  icon: string
}

function KpiCard({ label, value, sub, accent, icon }: KpiCardProps) {
  return (
    <div className="bg-[#0F0F1C] border border-[#1C1C30] rounded-xl overflow-hidden">
      <div className="flex">
        {/* Left accent bar */}
        <div className="w-1 flex-shrink-0" style={{ backgroundColor: accent }} />
        <div className="flex-1 p-5">
          <div className="flex items-start justify-between mb-3">
            <p className="text-[#5A6070] text-xs font-semibold uppercase tracking-wider">{label}</p>
            <span
              className="w-8 h-8 rounded-lg flex items-center justify-center text-base flex-shrink-0"
              style={{ backgroundColor: `${accent}18` }}
            >
              {icon}
            </span>
          </div>
          <p className="text-white text-2xl font-black tracking-tight">{value}</p>
          {sub && <p className="text-[#5A6070] text-xs mt-1">{sub}</p>}
        </div>
      </div>
    </div>
  )
}

function BarRow({ label, value, max, color }: { label: string; value: number; max: number; color: string }) {
  const pct = max > 0 ? Math.round((value / max) * 100) : 0
  return (
    <div className="flex items-center gap-3">
      <span className="text-[#5A6070] text-xs w-24 flex-shrink-0">{label}</span>
      <div className="flex-1 h-1.5 bg-[#1C1C30] rounded-full overflow-hidden">
        <div className="h-full rounded-full transition-all" style={{ width: `${pct}%`, backgroundColor: color }} />
      </div>
      <span className="text-white text-xs font-semibold w-6 text-right">{value}</span>
    </div>
  )
}

export default function Overview() {
  const [stats, setStats] = useState<Stats | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  const load = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const { data, error: err } = await supabase.rpc('get_admin_stats')
      if (err) throw err
      const statsRow = (data ?? {}) as Record<string, number>
      setStats({
        totalBookings: statsRow.totalBookings ?? 0,
        totalRevenue: statsRow.totalRevenue ?? 0,
        fareVolume: statsRow.fareVolume ?? statsRow.totalRevenue ?? 0,
        platformFees: statsRow.platformFees ?? 0,
        operatorPayouts: statsRow.operatorPayouts ?? 0,
        totalUsers: statsRow.totalUsers ?? 0,
        totalOperators: statsRow.totalOperators ?? 0,
        pendingBookings: statsRow.pendingBookings ?? 0,
        confirmedBookings: statsRow.confirmedBookings ?? 0,
        cancelledBookings: statsRow.cancelledBookings ?? 0,
        completedBookings: statsRow.completedBookings ?? 0,
      })
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : 'Failed to load stats')
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { load() }, [load])

  return (
    <div>
      <div className="mb-8">
        <h2 className="text-white text-2xl font-black tracking-tight">Overview</h2>
        <p className="text-[#5A6070] text-sm mt-1">Platform at a glance</p>
      </div>

      {loading && (
        <div className="flex items-center gap-3 text-[#5A6070] text-sm">
          <div className="w-4 h-4 rounded-full border-2 border-[#EAB308] border-t-transparent animate-spin" />
          Loading…
        </div>
      )}

      {error && (
        <div className="bg-[#EF4444]/10 border border-[#EF4444]/30 rounded-xl p-5">
          <p className="text-[#EF4444] text-sm font-semibold mb-1">Error</p>
          <p className="text-[#EF4444]/70 text-sm">{error}</p>
          <button onClick={load} className="mt-3 text-[#EF4444] text-xs font-semibold hover:text-white transition-colors">
            Retry →
          </button>
        </div>
      )}

      {stats && !loading && (
        <>
          {/* KPI Grid */}
          <div className="grid grid-cols-2 lg:grid-cols-3 gap-4 mb-8">
            <KpiCard label="Total Bookings"   value={stats.totalBookings}   icon="⊟" accent="#EAB308" />
            <KpiCard label="Fare volume"      value={formatZmw(stats.fareVolume)} icon="◈" accent="#8B5CF6" sub="Confirmed, checked-in, completed" />
            <KpiCard label="Platform fees"    value={formatZmw(stats.platformFees)} icon="◌" accent="#EAB308" sub="Booking fee + commission" />
            <KpiCard label="Operator payouts" value={formatZmw(stats.operatorPayouts)} icon="⊕" accent="#10B981" sub="Fare minus commission" />
            <KpiCard label="Total Users"      value={stats.totalUsers}      icon="◎" accent="#60A5FA" />
            <KpiCard label="Operators"        value={stats.totalOperators}  icon="⊕" accent="#10B981" />
            <KpiCard label="Pending"          value={stats.pendingBookings}  icon="◌" accent="#EAB308" />
            <KpiCard label="Cancelled"        value={stats.cancelledBookings} icon="✕" accent="#EF4444" />
          </div>

          {/* Status Breakdown */}
          <div className="bg-[#0F0F1C] border border-[#1C1C30] rounded-xl p-6">
            <p className="text-[#5A6070] text-xs font-semibold uppercase tracking-wider mb-5">Booking Status Breakdown</p>
            <div className="space-y-4">
              <BarRow label="Confirmed"  value={stats.confirmedBookings}  max={stats.totalBookings} color="#10B981" />
              <BarRow label="Completed"  value={stats.completedBookings}  max={stats.totalBookings} color="#60A5FA" />
              <BarRow label="Pending"    value={stats.pendingBookings}    max={stats.totalBookings} color="#EAB308" />
              <BarRow label="Cancelled"  value={stats.cancelledBookings}  max={stats.totalBookings} color="#EF4444" />
            </div>
          </div>

          <div className="mt-4 flex justify-end">
            <button onClick={load} className="text-[#5A6070] hover:text-[#EAB308] text-xs font-semibold transition-colors">
              ↻ Refresh
            </button>
          </div>
        </>
      )}
    </div>
  )
}
