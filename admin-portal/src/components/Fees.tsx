import { useCallback, useEffect, useState } from 'react'
import { supabase } from '../lib/supabase'

export default function Fees() {
  const [fee, setFee] = useState('')
  const [enabled, setEnabled] = useState(false)
  const [percent, setPercent] = useState('')
  const [loading, setLoading] = useState(true)
  const [saving, setSaving] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [saved, setSaved] = useState(false)

  const load = useCallback(async () => {
    setLoading(true)
    setError(null)
    const { data, error: err } = await supabase
      .from('fee_settings')
      .select('booking_fee_per_seat_zmw, operator_commission_enabled, operator_commission_rate')
      .limit(1)
      .maybeSingle()
    if (err) {
      setError(err.message)
      setLoading(false)
      return
    }
    if (!data) {
      setError('Fee settings are not configured.')
      setLoading(false)
      return
    }
    const row = data as {
      booking_fee_per_seat_zmw: number | string
      operator_commission_enabled: boolean
      operator_commission_rate: number | string
    }
    setFee(String(Number(row.booking_fee_per_seat_zmw)))
    setEnabled(Boolean(row.operator_commission_enabled))
    setPercent(String(Math.round(Number(row.operator_commission_rate) * 10000) / 100))
    setLoading(false)
  }, [])

  useEffect(() => { load() }, [load])

  async function save() {
    const feeValue = Number(fee)
    const percentValue = Number(percent)
    if (!Number.isFinite(feeValue) || feeValue < 0) {
      setError('Booking fee must be zero or more ZMW.')
      return
    }
    if (!Number.isFinite(percentValue) || percentValue < 0 || percentValue > 100) {
      setError('Commission must be a percent from 0 to 100.')
      return
    }
    setSaving(true)
    setError(null)
    setSaved(false)
    const { error: err } = await supabase.rpc('set_fee_settings', {
      _booking_fee_per_seat_zmw: feeValue,
      _operator_commission_enabled: enabled,
      _operator_commission_rate: Math.round(percentValue * 100) / 10000,
    })
    setSaving(false)
    if (err) {
      setError(err.message)
      return
    }
    setSaved(true)
    await load()
  }

  return (
    <div>
      <div className="mb-8">
        <h2 className="text-white text-2xl font-black tracking-tight">Fees</h2>
        <p className="text-[#5A6070] text-sm mt-1">
          Passengers pay the fare plus a per-seat booking fee. Operators keep the fare until commission is turned on.
        </p>
      </div>

      {loading && (
        <div className="flex items-center gap-3 text-[#5A6070] text-sm">
          <div className="w-4 h-4 rounded-full border-2 border-[#EAB308] border-t-transparent animate-spin" />
          Loading…
        </div>
      )}

      {!loading && (
        <div className="bg-[#0F0F1C] border border-[#1C1C30] rounded-xl p-6 max-w-lg space-y-5">
          <label className="block">
            <span className="text-[#5A6070] text-xs font-semibold uppercase tracking-wider">Booking fee per seat (ZMW)</span>
            <input
              type="number"
              min="0"
              step="0.01"
              value={fee}
              onChange={e => setFee(e.target.value)}
              className="mt-2 w-full bg-[#08080F] border border-[#1C1C30] rounded-lg px-4 py-2 text-white text-sm focus:outline-none focus:border-[#EAB308]"
            />
          </label>

          <label className="flex items-center gap-3 text-sm text-white">
            <input
              type="checkbox"
              checked={enabled}
              onChange={e => setEnabled(e.target.checked)}
              className="accent-[#EAB308]"
            />
            Charge operators a commission
          </label>

          <label className="block">
            <span className="text-[#5A6070] text-xs font-semibold uppercase tracking-wider">Commission (percent of fare)</span>
            <input
              type="number"
              min="0"
              max="100"
              step="0.01"
              value={percent}
              onChange={e => setPercent(e.target.value)}
              disabled={!enabled}
              className="mt-2 w-full bg-[#08080F] border border-[#1C1C30] rounded-lg px-4 py-2 text-white text-sm focus:outline-none focus:border-[#EAB308] disabled:opacity-40"
            />
            <p className="text-[#5A6070] text-xs mt-2">
              Saved as a fraction of the fare. 10 means 10%. Ignored while commission is off.
            </p>
          </label>

          {error && <p className="text-[#EF4444] text-sm">{error}</p>}
          {saved && <p className="text-[#10B981] text-sm">Saved. New bookings use these rates. Existing bookings stay as they were.</p>}

          <button
            onClick={save}
            disabled={saving}
            className="bg-[#EAB308] text-black text-sm font-bold px-4 py-2 rounded-lg disabled:opacity-50"
          >
            {saving ? 'Saving…' : 'Save fees'}
          </button>
        </div>
      )}
    </div>
  )
}
