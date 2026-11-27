import { useState } from 'react'
import type { Session } from '@supabase/supabase-js'
import Sidebar from '../components/Sidebar'
import Overview from '../components/Overview'
import Bookings from '../components/Bookings'
import Users from '../components/Users'
import Operators from '../components/Operators'
import Fees from '../components/Fees'
import Assistant from '../components/Assistant'

type Tab = 'overview' | 'bookings' | 'users' | 'operators' | 'fees' | 'assistant'

interface DashboardProps {
  session: Session
}

export default function Dashboard({ session }: DashboardProps) {
  const [activeTab, setActiveTab] = useState<Tab>('overview')

  function renderContent() {
    switch (activeTab) {
      case 'overview':  return <Overview />
      case 'bookings':  return <Bookings />
      case 'users':     return <Users />
      case 'operators': return <Operators />
      case 'fees': return <Fees />
      case 'assistant': return <Assistant />
    }
  }

  return (
    <div className="min-h-screen bg-[#08080F] flex">
      <Sidebar activeTab={activeTab} onTabChange={setActiveTab} session={session} />

      {/* Main content — offset by sidebar width */}
      <main className="flex-1 ml-60 min-h-screen overflow-auto">
        <div className="max-w-6xl mx-auto px-8 py-8">
          {renderContent()}
        </div>
      </main>
    </div>
  )
}
