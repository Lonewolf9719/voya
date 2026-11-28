import { useEffect, useState, useCallback } from 'react'
import { supabase } from '../lib/supabase'

interface Profile {
  id: string
  user_id: string
  full_name: string | null
  email: string | null
  phone: string | null
  role: string | null
  created_at: string | null
}

const ROLES = ['passenger', 'operator', 'admin', 'conductor']

const ROLE_COLORS: Record<string, string> = {
  admin:     '#EAB308',
  operator:  '#8B5CF6',
  passenger: '#60A5FA',
  conductor: '#22C55E',
}

interface OperatorOption {
  id: string
  name: string
}

function RoleBadge({ role }: { role: string | null }) {
  const r = role ?? 'passenger'
  const color = ROLE_COLORS[r] ?? '#5A6070'
  return (
    <span
      className="text-[10px] font-bold uppercase tracking-wider px-2 py-1 rounded-md"
      style={{ color, backgroundColor: `${color}18`, border: `1px solid ${color}30` }}
    >
      {r}
    </span>
  )
}

function UserCard({
  user,
  operators,
  onRoleChange,
}: {
  user: Profile
  operators: OperatorOption[]
  onRoleChange: (id: string, role: string) => void
}) {
  const [saving, setSaving] = useState(false)
  const [choosingConductor, setChoosingConductor] = useState(false)
  const [operatorId, setOperatorId] = useState(operators[0]?.id ?? '')
  const initials = (user.full_name ?? user.email ?? 'U').slice(0, 2).toUpperCase()

  async function saveRole(newRole: string, forOperator?: string) {
    setSaving(true)
    const { error } = await supabase.rpc('set_user_role', {
      _user_id: user.user_id,
      _role: newRole,
      _operator_id: forOperator ?? null,
    })
    setSaving(false)
    if (error) {
      window.alert(error.message)
      return
    }
    setChoosingConductor(false)
    onRoleChange(user.id, newRole)
  }

  async function handleRole(e: React.ChangeEvent<HTMLSelectElement>) {
    const newRole = e.target.value
    if (newRole === 'conductor') {
      setChoosingConductor(true)
      return
    }
    await saveRole(newRole)
  }

  return (
    <div className="bg-[#0F0F1C] border border-[#1C1C30] hover:border-[#2A2A40] rounded-xl px-5 py-4 flex items-center gap-4 transition-colors">
      {/* Avatar */}
      <div className="w-10 h-10 rounded-full bg-[#EAB308]/15 border border-[#EAB308]/30 flex items-center justify-center flex-shrink-0">
        <span className="text-[#EAB308] text-sm font-bold">{initials}</span>
      </div>

      <div className="flex-1 min-w-0">
        <div className="flex items-center gap-2 mb-0.5">
          <p className="text-white text-sm font-semibold truncate">{user.full_name ?? 'No name'}</p>
          <RoleBadge role={user.role} />
        </div>
        <p className="text-[#5A6070] text-xs truncate">{user.email ?? user.phone ?? '—'}</p>
        {user.created_at && (
          <p className="text-[#2A2A40] text-[10px] mt-0.5">
            Joined {new Date(user.created_at).toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' })}
          </p>
        )}
      </div>

      {/* Role select */}
      <div className="flex items-center gap-2 flex-shrink-0">
        {saving && <div className="w-3 h-3 rounded-full border-2 border-[#EAB308] border-t-transparent animate-spin" />}
        <select
          value={choosingConductor ? 'conductor' : (user.role ?? 'passenger')}
          onChange={handleRole}
          disabled={saving}
          className="bg-[#15152A] border border-[#1C1C30] text-white text-xs rounded-lg px-3 py-1.5 focus:outline-none focus:border-[#EAB308] disabled:opacity-50 cursor-pointer"
        >
          {ROLES.map(r => (
            <option key={r} value={r}>{r}</option>
          ))}
        </select>
        {choosingConductor && (
          <>
            <select
              value={operatorId}
              onChange={e => setOperatorId(e.target.value)}
              className="bg-[#15152A] border border-[#1C1C30] text-white text-xs rounded-lg px-3 py-1.5 focus:outline-none focus:border-[#EAB308]"
            >
              {operators.length === 0 && <option value="">No operators</option>}
              {operators.map(op => (
                <option key={op.id} value={op.id}>{op.name}</option>
              ))}
            </select>
            <button
              type="button"
              disabled={saving || !operatorId}
              onClick={() => saveRole('conductor', operatorId)}
              className="text-[#22C55E] text-xs font-semibold disabled:opacity-40"
            >
              Save
            </button>
          </>
        )}
      </div>
    </div>
  )
}

export default function Users() {
  const [users, setUsers] = useState<Profile[]>([])
  const [operators, setOperators] = useState<OperatorOption[]>([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)
  const [search, setSearch] = useState('')

  const load = useCallback(async () => {
    setLoading(true)
    setError(null)
    try {
      const { data, error: err } = await supabase
        .from('profiles')
        .select('id, user_id, full_name, email, phone, role, created_at')
        .order('created_at', { ascending: false })
        .limit(200)
      if (err) throw err
      setUsers(data ?? [])
      const { data: operatorRows, error: operatorError } = await supabase
        .from('operators')
        .select('id, name')
        .order('name')
      if (operatorError) throw operatorError
      setOperators(operatorRows ?? [])
    } catch (e: unknown) {
      setError(e instanceof Error ? e.message : 'Failed to load users')
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => { load() }, [load])

  function handleRoleChange(id: string, role: string) {
    setUsers(prev => prev.map(u => u.id === id ? { ...u, role } : u))
  }

  const filtered = users.filter(u => {
    if (!search) return true
    const q = search.toLowerCase()
    return (
      u.full_name?.toLowerCase().includes(q) ||
      u.email?.toLowerCase().includes(q) ||
      u.phone?.toLowerCase().includes(q)
    )
  })

  return (
    <div>
      <div className="mb-8">
        <h2 className="text-white text-2xl font-black tracking-tight">Users</h2>
        <p className="text-[#5A6070] text-sm mt-1">All registered users</p>
      </div>

      <div className="flex items-center gap-3 mb-6">
        <input
          type="text"
          value={search}
          onChange={e => setSearch(e.target.value)}
          placeholder="Search name, email, phone…"
          className="bg-[#0F0F1C] border border-[#1C1C30] rounded-lg px-4 py-2 text-white text-sm placeholder-[#2A2A40] focus:outline-none focus:border-[#EAB308] w-72 transition-colors"
        />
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
          <div className="text-[#5A6070] text-xs mb-3">{filtered.length} user{filtered.length !== 1 ? 's' : ''}</div>
          <div className="space-y-2">
            {filtered.length === 0 && (
              <div className="bg-[#0F0F1C] border border-[#1C1C30] rounded-xl p-10 text-center">
                <p className="text-[#5A6070] text-sm">No users found</p>
              </div>
            )}
            {filtered.map(u => (
              <UserCard key={u.id} user={u} operators={operators} onRoleChange={handleRoleChange} />
            ))}
          </div>
        </>
      )}
    </div>
  )
}
