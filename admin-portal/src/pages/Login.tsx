import { useState } from 'react'
import { supabase } from '../lib/supabase'

export default function Login() {
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)

  async function handleLogin(e: React.FormEvent) {
    e.preventDefault()
    setLoading(true)
    setError(null)

    const { error } = await supabase.auth.signInWithPassword({ email, password })
    if (error) setError(error.message)
    // If successful, App.tsx's onAuthStateChange will handle the rest.
    // If not admin, App.tsx will sign them out, and state will reset.
    setLoading(false)
  }

  return (
    <div className="min-h-screen bg-[#08080F] flex items-center justify-center p-4">
      {/* Subtle grid background */}
      <div
        className="fixed inset-0 opacity-[0.03] pointer-events-none"
        style={{
          backgroundImage: 'linear-gradient(#EAB308 1px, transparent 1px), linear-gradient(90deg, #EAB308 1px, transparent 1px)',
          backgroundSize: '40px 40px',
        }}
      />

      <div className="relative w-full max-w-sm">
        {/* Logo / branding */}
        <div className="text-center mb-10">
          <div className="inline-flex items-center gap-2 mb-3">
            <span className="text-4xl font-black tracking-tight text-white">VOYA</span>
            <span className="text-xs font-bold tracking-widest text-[#EAB308] border border-[#EAB308]/40 px-2 py-1 rounded">
              ADMIN
            </span>
          </div>
          <p className="text-[#5A6070] text-xs tracking-widest uppercase">Command Console</p>
        </div>

        {/* Card */}
        <div className="bg-[#0F0F1C] border border-[#1C1C30] rounded-2xl p-8 shadow-2xl">
          <h1 className="text-white font-bold text-lg mb-1">Sign in</h1>
          <p className="text-[#5A6070] text-sm mb-8">Admin access only</p>

          <form onSubmit={handleLogin} className="space-y-5">
            <div>
              <label className="block text-[#5A6070] text-xs font-semibold uppercase tracking-wider mb-2">
                Email
              </label>
              <input
                type="email"
                value={email}
                onChange={e => setEmail(e.target.value)}
                required
                autoComplete="email"
                placeholder="admin@voya.com"
                className="w-full bg-[#08080F] border border-[#1C1C30] rounded-lg px-4 py-3 text-white text-sm placeholder-[#2A2A40] focus:outline-none focus:border-[#EAB308] transition-colors"
              />
            </div>

            <div>
              <label className="block text-[#5A6070] text-xs font-semibold uppercase tracking-wider mb-2">
                Password
              </label>
              <input
                type="password"
                value={password}
                onChange={e => setPassword(e.target.value)}
                required
                autoComplete="current-password"
                placeholder="••••••••"
                className="w-full bg-[#08080F] border border-[#1C1C30] rounded-lg px-4 py-3 text-white text-sm placeholder-[#2A2A40] focus:outline-none focus:border-[#EAB308] transition-colors"
              />
            </div>

            {error && (
              <div className="bg-[#EF4444]/10 border border-[#EF4444]/30 rounded-lg px-4 py-3">
                <p className="text-[#EF4444] text-sm">{error}</p>
              </div>
            )}

            <button
              type="submit"
              disabled={loading}
              className="w-full bg-[#EAB308] hover:bg-[#CA9A07] disabled:opacity-50 disabled:cursor-not-allowed text-black font-bold text-sm rounded-lg px-4 py-3 transition-colors flex items-center justify-center gap-2"
            >
              {loading ? (
                <>
                  <div className="w-4 h-4 rounded-full border-2 border-black border-t-transparent animate-spin" />
                  Signing in…
                </>
              ) : (
                'Sign In'
              )}
            </button>
          </form>
        </div>

        <p className="text-center text-[#2A2A40] text-xs mt-8">
          The Lonewolf · Voya Platform
        </p>
      </div>
    </div>
  )
}
