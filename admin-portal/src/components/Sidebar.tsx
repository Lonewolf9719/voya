import type { Session } from '@supabase/supabase-js'
import { supabase } from '../lib/supabase'

type Tab = 'overview' | 'bookings' | 'users' | 'operators' | 'fees' | 'assistant'

interface SidebarProps {
  activeTab: Tab
  onTabChange: (tab: Tab) => void
  session: Session
}

const NAV_ITEMS: { id: Tab; label: string; icon: string }[] = [
  { id: 'overview',  label: 'Overview',  icon: '◈' },
  { id: 'bookings',  label: 'Bookings',  icon: '⊟' },
  { id: 'users',     label: 'Users',     icon: '◎' },
  { id: 'operators', label: 'Operators', icon: '⊕' },
  { id: 'fees', label: 'Fees', icon: '◌' },
  { id: 'assistant', label: 'Jarvis', icon: '✦' },
]

export default function Sidebar({ activeTab, onTabChange, session }: SidebarProps) {
  const email = session.user.email ?? ''
  const initials = email.slice(0, 2).toUpperCase()

  async function handleSignOut() {
    await supabase.auth.signOut()
  }

  return (
    <aside className="fixed inset-y-0 left-0 w-60 bg-[#0F0F1C] border-r border-[#1C1C30] flex flex-col z-30">
      {/* Brand */}
      <div className="px-6 py-7 border-b border-[#1C1C30]">
        <div className="flex items-center gap-2">
          <span className="text-2xl font-black tracking-tight text-white">VOYA</span>
          <span className="text-[10px] font-bold tracking-widest text-[#EAB308] border border-[#EAB308]/40 px-1.5 py-0.5 rounded">
            ADMIN
          </span>
        </div>
        <p className="text-[#2A2A40] text-[10px] tracking-widest uppercase mt-1">Command Console</p>
      </div>

      {/* Nav */}
      <nav className="flex-1 px-3 py-5 space-y-1">
        {NAV_ITEMS.map(item => (
          <button
            key={item.id}
            onClick={() => onTabChange(item.id)}
            className={`w-full flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm font-medium transition-all ${
              activeTab === item.id
                ? 'bg-[#EAB308]/10 text-[#EAB308] border border-[#EAB308]/20'
                : 'text-[#5A6070] hover:text-white hover:bg-[#15152A]'
            }`}
          >
            <span className="text-base w-5 text-center">{item.icon}</span>
            {item.label}
            {activeTab === item.id && (
              <span className="ml-auto w-1.5 h-1.5 rounded-full bg-[#EAB308]" />
            )}
          </button>
        ))}
      </nav>

      {/* User footer */}
      <div className="px-4 py-4 border-t border-[#1C1C30]">
        <div className="flex items-center gap-3 mb-3">
          <div className="w-8 h-8 rounded-full bg-[#EAB308]/20 border border-[#EAB308]/40 flex items-center justify-center flex-shrink-0">
            <span className="text-[#EAB308] text-xs font-bold">{initials}</span>
          </div>
          <div className="min-w-0 flex-1">
            <p className="text-white text-xs font-semibold truncate">{email}</p>
            <p className="text-[#EAB308] text-[10px] uppercase tracking-wider">Administrator</p>
          </div>
        </div>
        <button
          onClick={handleSignOut}
          className="w-full text-[#5A6070] hover:text-[#EF4444] text-xs font-medium py-2 px-3 rounded-lg hover:bg-[#EF4444]/10 transition-all text-left"
        >
          Sign out
        </button>
      </div>
    </aside>
  )
}
