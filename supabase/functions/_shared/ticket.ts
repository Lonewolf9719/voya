// Ed25519 ticket signatures. The private key is TICKET_SIGNING_PRIVATE_KEY.
// Accepted forms: a PKCS8 PEM, a 32-byte seed in base64, or
// {"key_id":"voya-ed25519-1","private_key":"<pem or seed>"}.
// The matching public key is derived here and stored in ticket_signing_keys.

import type { SupabaseClient } from 'npm:@supabase/supabase-js@2'

export const DEFAULT_TICKET_KEY_ID = 'voya-ed25519-1'

export type TicketClaims = {
  booking_id: string
  reference: string
  operator_id: string
  bus_id: string
  travel_date: string
  seats: string[]
  ticket_rev: number
  key_id: string
}

export type IssuedTicket = {
  signed: boolean
  already?: boolean
  reason?: string
  ticket_rev?: number
  ticket_payload?: string
  ticket_sig?: string
  ticket_key_id?: string
  public_key?: string
}

const ED25519_PKCS8_PREFIX = new Uint8Array([
  0x30, 0x2e, 0x02, 0x01, 0x00, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70, 0x04, 0x22, 0x04, 0x20,
])

export function sortSeats(seats: string[]): string[] {
  return [...seats].sort((a, b) => {
    const na = Number(a)
    const nb = Number(b)
    const aInt = Number.isInteger(na) && String(na) === a
    const bInt = Number.isInteger(nb) && String(nb) === b
    if (aInt && bInt) return na - nb
    return a < b ? -1 : a > b ? 1 : 0
  })
}

export function canonicalTicketPayload(input: TicketClaims): string {
  if (!Number.isInteger(input.ticket_rev) || input.ticket_rev < 1) {
    throw new Error('ticket_rev must be a positive integer')
  }
  const seats = sortSeats(input.seats).map((seat) => JSON.stringify(seat)).join(',')
  return `{"v":1,"booking_id":${JSON.stringify(input.booking_id)},"reference":${JSON.stringify(input.reference)},"operator_id":${JSON.stringify(input.operator_id)},"bus_id":${JSON.stringify(input.bus_id)},"travel_date":${JSON.stringify(input.travel_date)},"seats":[${seats}],"ticket_rev":${input.ticket_rev},"key_id":${JSON.stringify(input.key_id)}}`
}

export function bytesToBase64Url(bytes: Uint8Array): string {
  let binary = ''
  for (const byte of bytes) binary += String.fromCharCode(byte)
  return btoa(binary).replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '')
}

export function base64UrlToBytes(value: string): Uint8Array {
  const padded = value.replaceAll('-', '+').replaceAll('_', '/') + '='.repeat((4 - (value.length % 4)) % 4)
  const binary = atob(padded)
  const bytes = new Uint8Array(binary.length)
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i)
  return bytes
}

export function encodeTicketQr(payload: string, signature: string, keyId: string): string {
  const payloadBytes = new TextEncoder().encode(payload)
  return `VOYA1.${keyId}.${bytesToBase64Url(payloadBytes)}.${signature}`
}

function pemToDer(pem: string): Uint8Array {
  const body = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, '')
    .replace(/-----END PRIVATE KEY-----/g, '')
    .replace(/\s+/g, '')
  return base64UrlToBytes(body.replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', ''))
}

export function ed25519SeedToPkcs8(seed: Uint8Array): Uint8Array {
  const der = new Uint8Array(ED25519_PKCS8_PREFIX.length + seed.length)
  der.set(ED25519_PKCS8_PREFIX, 0)
  der.set(seed, ED25519_PKCS8_PREFIX.length)
  return der
}

function decodePrivateMaterial(material: string): Uint8Array {
  const trimmed = material.trim()
  if (trimmed.includes('BEGIN PRIVATE KEY')) return pemToDer(trimmed)
  const seed = base64UrlToBytes(trimmed.replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', ''))
  if (seed.length !== 32) throw new Error('Ticket signing key must be a PKCS8 PEM or a 32-byte seed')
  return ed25519SeedToPkcs8(seed)
}

export type SigningMaterial = {
  keyId: string
  privateDer: Uint8Array
}

export function readSigningMaterial(raw = Deno.env.get('TICKET_SIGNING_PRIVATE_KEY') ?? ''): SigningMaterial {
  const secret = raw.trim()
  if (!secret) throw new Error('Ticket signing is not configured')
  let material = secret
  let keyId = (Deno.env.get('TICKET_SIGNING_KEY_ID') ?? '').trim() || DEFAULT_TICKET_KEY_ID
  if (secret.startsWith('{')) {
    let parsed: unknown
    try {
      parsed = JSON.parse(secret)
    } catch {
      throw new Error('Ticket signing key JSON is invalid')
    }
    const row = parsed as { key_id?: unknown; private_key?: unknown }
    if (typeof row.private_key !== 'string' || !row.private_key.trim()) {
      throw new Error('Ticket signing key JSON is invalid')
    }
    material = row.private_key
    if (typeof row.key_id === 'string' && row.key_id.trim()) keyId = row.key_id.trim()
  }
  if (!/^[A-Za-z0-9_-]{1,64}$/.test(keyId)) throw new Error('Ticket signing key id is invalid')
  return { keyId, privateDer: decodePrivateMaterial(material) }
}

function arrayBuffer(bytes: Uint8Array): ArrayBuffer {
  const copy = new ArrayBuffer(bytes.byteLength)
  new Uint8Array(copy).set(bytes)
  return copy
}

async function importPrivateKey(der: Uint8Array): Promise<CryptoKey> {
  return crypto.subtle.importKey(
    'pkcs8',
    arrayBuffer(der),
    { name: 'Ed25519' },
    true,
    ['sign'],
  )
}

export async function publicKeyBase64Url(der: Uint8Array): Promise<string> {
  const key = await importPrivateKey(der)
  const jwk = await crypto.subtle.exportKey('jwk', key) as { x?: string }
  if (!jwk.x) throw new Error('Could not derive the ticket public key')
  return jwk.x
}

export async function signCanonical(der: Uint8Array, payload: string): Promise<string> {
  const key = await importPrivateKey(der)
  const signature = await crypto.subtle.sign(
    { name: 'Ed25519' },
    key,
    new TextEncoder().encode(payload),
  )
  return bytesToBase64Url(new Uint8Array(signature))
}

type BookingRow = {
  id: string
  reference: string
  operator_id: string | null
  bus_id: string | null
  travel_date: string | null
  status: string
  ticket_rev: number | null
  ticket_payload: string | null
  ticket_sig: string | null
  ticket_key_id: string | null
  passengers: unknown
  seat_number: string | null
}

function seatsFromBooking(row: BookingRow, seatRows: { seat_number: string }[]): string[] {
  const fromTable = seatRows
    .map((seat) => String(seat.seat_number ?? '').trim())
    .filter(Boolean)
  if (fromTable.length > 0) return fromTable
  if (!Array.isArray(row.passengers)) {
    return row.seat_number ? [String(row.seat_number).trim()] : []
  }
  const fromPassengers = row.passengers
    .map((person) => {
      if (!person || typeof person !== 'object') return ''
      const record = person as { seatNumber?: unknown; seat_number?: unknown }
      return String(record.seatNumber ?? record.seat_number ?? '').trim()
    })
    .filter(Boolean)
  if (fromPassengers.length > 0) return fromPassengers
  return row.seat_number ? [String(row.seat_number).trim()] : []
}

async function rememberPublicKey(
  admin: SupabaseClient,
  keyId: string,
  publicKey: string,
): Promise<void> {
  const { error } = await admin.from('ticket_signing_keys').upsert(
    { key_id: keyId, public_key: publicKey },
    { onConflict: 'key_id' },
  )
  if (error) throw new Error('Could not publish the ticket public key')
}

export async function publishSigningKey(admin: SupabaseClient): Promise<{ key_id: string; public_key: string }> {
  const material = readSigningMaterial()
  const publicKey = await publicKeyBase64Url(material.privateDer)
  await rememberPublicKey(admin, material.keyId, publicKey)
  return { key_id: material.keyId, public_key: publicKey }
}

export async function issueTicket(admin: SupabaseClient, bookingId: string): Promise<IssuedTicket> {
  const material = readSigningMaterial()
  const publicKey = await publicKeyBase64Url(material.privateDer)
  await rememberPublicKey(admin, material.keyId, publicKey)

  const { data, error } = await admin
    .from('bookings')
    .select('id, reference, operator_id, bus_id, travel_date, status, ticket_rev, ticket_payload, ticket_sig, ticket_key_id, passengers, seat_number')
    .eq('id', bookingId)
    .maybeSingle()
  if (error || !data) return { signed: false, reason: 'not_found' }
  const row = data as BookingRow
  if (row.status !== 'Confirmed' && row.status !== 'Checked-in') {
    return { signed: false, reason: 'not_confirmed' }
  }
  if (row.ticket_payload && row.ticket_sig && row.ticket_key_id) {
    return {
      signed: true,
      already: true,
      ticket_rev: row.ticket_rev ?? 1,
      ticket_payload: row.ticket_payload,
      ticket_sig: row.ticket_sig,
      ticket_key_id: row.ticket_key_id,
      public_key: publicKey,
    }
  }
  if (!row.operator_id || !row.bus_id || !row.reference || !row.travel_date) {
    return { signed: false, reason: 'incomplete' }
  }

  const { data: seatRows, error: seatError } = await admin
    .from('booking_seats')
    .select('seat_number')
    .eq('booking_id', bookingId)
  if (seatError) return { signed: false, reason: 'incomplete' }

  const payload = canonicalTicketPayload({
    booking_id: row.id,
    reference: row.reference,
    operator_id: row.operator_id,
    bus_id: row.bus_id,
    travel_date: String(row.travel_date).slice(0, 10),
    seats: seatsFromBooking(row, (seatRows ?? []) as { seat_number: string }[]),
    ticket_rev: row.ticket_rev ?? 1,
    key_id: material.keyId,
  })
  const signature = await signCanonical(material.privateDer, payload)
  const { error: updateError } = await admin
    .from('bookings')
    .update({
      ticket_payload: payload,
      ticket_sig: signature,
      ticket_key_id: material.keyId,
    })
    .eq('id', bookingId)
    .in('status', ['Confirmed', 'Checked-in'])
  if (updateError) return { signed: false, reason: 'not_confirmed' }

  return {
    signed: true,
    ticket_rev: row.ticket_rev ?? 1,
    ticket_payload: payload,
    ticket_sig: signature,
    ticket_key_id: material.keyId,
    public_key: publicKey,
  }
}
