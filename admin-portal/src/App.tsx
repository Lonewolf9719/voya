import { useEffect, useState } from 'react'
import type { Session } from '@supabase/supabase-js'
import { supabase } from './lib/supabase'
import Login from './pages/Login'
import Dashboard from './pages/Dashboard'

export default function App() {
  const [session, setSession] = useState<Session | null>(null)
  const [isAdmin, setIsAdmin] = useState(false)
  const [loading, setLoading] = useState(true)
  const [authError, setAuthError] = useState<string | null>(null)

  useEffect(() => {
    supabase.auth.getSession().then(({ data: { session } }) => {
      setSession(session)
      if (session) checkAdmin(session.user.id)
      else setLoading(false)
    })

    const { data: { subscription } } = supabase.auth.onAuthStateChange((_event, session) => {
      setSession(session)
      if (session) checkAdmin(session.user.id)
      else { setIsAdmin(false); setLoading(false) }
    })

    return () => subscription.unsubscribe()
  }, [])

  async function checkAdmin(userId: string) {
    setLoading(true)
    setAuthError(null)
    const { data: profile, error: profileError } = await supabase
      .from('profiles')
      .select('role')
      .eq('user_id', userId)
      .maybeSingle()
    if (profileError) {
      setAuthError(profileError.message)
      setIsAdmin(false)
      setLoading(false)
      return
    }
    const { data: roles, error: rolesError } = await supabase
      .from('user_roles')
      .select('role')
      .eq('user_id', userId)
    const roleAdmin = !rolesError && (roles ?? []).some(row => row.role === 'admin')
    if (profile?.role === 'admin' || roleAdmin) {
      setIsAdmin(true)
    } else {
      setIsAdmin(false)
      await supabase.auth.signOut()
    }
    setLoading(false)
  }

  if (loading) {
    return (
      <div className="min-h-screen bg-[#08080F] flex items-center justify-center">
        <div className="flex flex-col items-center gap-4">
          <div className="w-10 h-10 rounded-full border-2 border-[#EAB308] border-t-transparent animate-spin" />
          <span className="text-[#5A6070] text-sm tracking-widest uppercase">Authenticating</span>
        </div>
      </div>
    )
  }

  if (authError) {
    return (
      <div className="min-h-screen bg-[#08080F] flex items-center justify-center p-6">
        <div className="bg-[#EF4444]/10 border border-[#EF4444]/30 rounded-xl p-5 max-w-md">
          <p className="text-[#EF4444] text-sm">{authError}</p>
        </div>
      </div>
    )
  }

  if (!session || !isAdmin) return <Login />

  return <Dashboard session={session} />
}
