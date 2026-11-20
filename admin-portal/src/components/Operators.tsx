import { useEffect, useState, useCallback } from 'react'
import { supabase } from '../lib/supabase'

interface Operator {
  id: string
  company_name: string | null
  contact_name: string | null
  contact_email: string | null
  contact_phone: string | null
  is_active: boolean
  created_at: string | null
  bus_count?: number
  route_count?: number
}

function ToggleSwitch({ checked, onChange, disabled }: { checked: boolean; onChange: () => void; disabled?: boolean }) {
  return (
    <button
      onClick={onChange}
      disabled={disabled}
      role="switch"
      aria-checked={checked}
      className={`relative inline-flex w-11 h-6 rounded-full border-2 transition-all disabled:opacity-40 focus:outline-none ${
        checked ? 'bg-[#10B981] border-[#10B981]' : 'bg-[#1C1C30] border-[#2A2A40]'
      }`}
    >
      <span
        className={`inline-block w-4 h-4 bg-white rounded-full shadow transition-transform ${
          checked ? 'translate-x-5' : 'translate-x-0.5'
        } mt-0.5`}
      />
    </button>
  )
}

function OperatorCard({ operator, onToggle }: { operator: Operator; onToggle: (id: string, val: boolean) => void }) {
  const [saving, setSaving] = useState(false)
  const initials = (operator.company_name ?? 'OP').slice(0, 2).toUpperCase()

  async function handleToggle() {
    setSaving(true)
    const next = !operator.is_active
    await supabase.from('operators').update({ is_active: next }).eq('id', operator.id)
    onToggle(operator.id, next)
    setSaving(false)
  }

  return (
    <div
      className="bg-[#0F0F1C] rounded-xl overflow-hidden transition-all"
      style={{
        border: operator.is_active ? '1px solid #EAB30840' : '1px solid #1C1C30',
      }}
    >
      <div className="flex">
        <div className="w-1 flex-shrink-0" style={{ backgroundColor: operator.is_active ? '#EAB308' : '#1C1C30' }} />
        <div className="flex-1 p-5">
          <div className="flex items-start gap-4">
            {/* Logo/avatar */}
            <div
              className="w-11 h-11 rounded-xl flex items-center justify-center flex-shrink-0 text-sm font-black"
              style={{
                backgroundColor: operator.is_active ? '#EAB30818' : '#15152A',
                border: operator.is_active ? '1px solid #EAB30830' : '1px solid #1C1C30',
                color: operator.is_active ? '#EAB308' : '#5A6070',
              }}
            >
              {initials}
            </div>

            <div className="flex-1 min-w-0">
              <div className="flex items-center gap-2 mb-0.5">
                <p className="text-white text-sm font-bold truncate">{operator.company_name ?? 'Unnamed Operator'}</p>
                <span
                  className="text-[10px] font-bold uppercase tracking-wider px-2 py-0.5 rounded-md flex-shrink-0"
                  style={{
                    color: operator.is_active ? '#10B981' : '#5A6070',
                    backgroundColor: operator.is_active ? '#10B98118' : '#5A607018',
                    border: `1px solid ${operator.is_active ? '#10B98130' : '#5A607030'}`,
                  }}
                >
                  {operator.is_active ? 'Active' : 'Inactive'}
                </span>
              </div>
              {operator.contact_name && (
                <p className="text-[#5A6070] text-xs">{operator.contact_name}</p>
              )}
              {(operator.contact_email || operator.contact_phone) && (
                <p className="text-[#2A2A40] text-xs mt-0.5">
                  {operator.contact_email ?? ''}{operator.contact_email && operator.contact_phone ? ' · ' : ''}{operator.contact_phone ?? ''}
                </p>
              )}
            </div>

            {/* Toggle */}
            <div className="flex items-center gap-2 flex-shrink-0">
              {saving && <div className="w-3 h-3 rounded-full border-2 border-[#EAB308] border-t-transparent animate-spin" />}
              <ToggleSwitch checked={operator.is_active} onChange={handleToggle} disabled={saving} />
            </div>
          </div>

          {/* Footer stats */}
          {(operator.bus_count !== undefined || operator.route_count !== undefined || operator.created_at) && (
            <div className="flex gap-5 mt-4 pt-4 border-t border-[#1C1C30]">
              {operator.bus_count !== undefined && (
                <div>
                  <p className="text-[#5A6070] text-[10px] uppercase tracking-wider">Buses</p>
                  <p className="text-white text-sm font-bold">{operator.bus_count}</p>
                </div>
              )}
              {operator.route_count !== undefined && (
                <div>
                  <p className="text-[#5A6070] text-[10px] uppercase tracking-wider">Routes</p>
                  <p className="text-white text-sm font-bold">{operator.route_count}</p>
                </div>
              )}
              {operator.created_at && (
                <div className="ml-auto text-right">
                  <p className="text-[#5A6070] text-[10px] uppercase tracking-wider">Since</p>
                  <p className="text-[#5A6070] text-xs">
                    {new Date(operator.created_at).toLocaleDateString('en-GB', { month: 'short', year: 'numeric' })}
                  </p>
                </div>
              )}
            </div>
          )}
        </div>
      </div>
    </div>
  )
}

export default function Operators() {
  const [operators, setOperators] = useState<Operator[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [search, setSearch] = useState('')

  const load = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const { data, error: err } = await supabase
        .from('operators')
        .select('id, company_name, contact_name, contact_email, contact_phone, is_active, created_at')
        .order('company_name', { ascending: true })
      if (err) throw err
      setOperators(data ?? [])
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : 'Failed to load operators')
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { load() }, [load])

  function handleToggle(id: string, val: boolean) {
    setOperators(prev => prev.map(op => op.id === id ? { ...op, is_active: val } : op))
  }

  const filtered = operators.filter(op => {
    if (!search) return true
    const q = search.toLowerCase()
    return (
      op.company_name?.toLowerCase().includes(q) ||
      op.contact_name?.toLowerCase().includes(q) ||
      op.contact_email?.toLowerCase().includes(q)
    )
  })

  const activeCount = filtered.filter(op => op.is_active).length

  return (
    <div>
      <div className="mb-8">
        <h2 className="text-white text-2xl font-black tracking-tight">Operators</h2>
        <p className="text-[#5A6070] text-sm mt-1">Bus operators on the platform</p>
      </div>

      <div className="flex items-center gap-3 mb-6">
        <input
          type="text"
          value={search}
          onChange={e => setSearch(e.target.value)}
          placeholder="Search operator…"
          className="bg-[#0F0F1C] border border-[#1C1C30] rounded-lg px-4 py-2 text-white text-sm placeholder-[#2A2A40] focus:outline-none focus:border-[#EAB308] w-64 transition-colors"
        />
        <div className="ml-auto flex items-center gap-4">
          {!loading && (
            <span className="text-[#5A6070] text-xs">
              <span className="text-[#10B981] font-semibold">{activeCount}</span>
              <span className="mx-1">/</span>
              {filtered.length} active
            </span>
          )}
          <button onClick={load} className="text-[#5A6070] hover:text-[#EAB308] text-xs font-semibold transition-colors">
            ↻ Refresh
          </button>
        </div>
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
        <div className="space-y-3">
          {filtered.length === 0 && (
            <div className="bg-[#0F0F1C] border border-[#1C1C30] rounded-xl p-10 text-center">
              <p className="text-[#5A6070] text-sm">No operators found</p>
            </div>
          )}
          {filtered.map(op => (
            <OperatorCard key={op.id} operator={op} onToggle={handleToggle} />
          ))}
        </div>
      )}
    </div>
  )
}
