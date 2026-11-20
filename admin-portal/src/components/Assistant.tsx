import { useState } from 'react'
import { supabase } from '../lib/supabase'

interface Turn {
  role: 'user' | 'assistant'
  text: string
}

export default function Assistant() {
  const [turns, setTurns] = useState<Turn[]>([
    {
      role: 'assistant',
      text: 'I’m Jarvis. Ask about platform stats, bookings, or routes. Stats use your admin session. I cannot confirm a payment.',
    },
  ])
  const [draft, setDraft] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)

  async function send() {
    const text = draft.trim()
    if (!text || busy) return
    const history = [...turns, { role: 'user' as const, text }]
    setTurns(history)
    setDraft('')
    setBusy(true)
    setError(null)
    const { data, error: err } = await supabase.functions.invoke('assistant', {
      body: {
        messages: history
          .filter(turn => turn.role === 'user' || turn.text)
          .map(turn => ({ role: turn.role, content: turn.text })),
      },
    })
    setBusy(false)
    if (err) {
      const message = err.message || 'The assistant is unavailable right now.'
      setError(message)
      setTurns(prev => [...prev, { role: 'assistant', text: message }])
      return
    }
    const payload = data as { message?: string; error?: string }
    setTurns(prev => [...prev, {
      role: 'assistant',
      text: payload.error ?? payload.message ?? 'No reply.',
    }])
  }

  return (
    <div>
      <div className="mb-8">
        <h2 className="text-white text-2xl font-black tracking-tight">Jarvis</h2>
        <p className="text-[#5A6070] text-sm mt-1">English only. Uses your admin login, not a service key.</p>
      </div>
      <div className="bg-[#0F0F1C] border border-[#1C1C30] rounded-xl p-5 space-y-3 min-h-[420px] flex flex-col">
        <div className="flex-1 space-y-3">
          {turns.map((turn, index) => (
            <div key={index} className={turn.role === 'user' ? 'text-right' : 'text-left'}>
              <span className={`inline-block max-w-[80%] rounded-xl px-4 py-2 text-sm ${
                turn.role === 'user' ? 'bg-[#EAB308] text-black' : 'bg-[#15152A] text-white'
              }`}>
                {turn.text}
              </span>
            </div>
          ))}
        </div>
        {error && <p className="text-[#EF4444] text-xs">{error}</p>}
        <div className="flex gap-2">
          <input
            value={draft}
            onChange={e => setDraft(e.target.value)}
            onKeyDown={e => { if (e.key === 'Enter') void send() }}
            placeholder="How many bookings are confirmed?"
            className="flex-1 bg-[#08080F] border border-[#1C1C30] rounded-lg px-4 py-2 text-white text-sm"
          />
          <button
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
