import { assertEquals } from 'jsr:@std/assert@1'
import {
  base64UrlToBytes,
  canonicalTicketPayload,
  ed25519SeedToPkcs8,
  encodeTicketQr,
  publicKeyBase64Url,
  signCanonical,
  sortSeats,
} from './ticket.ts'

function hexToBytes(hex: string): Uint8Array {
  const bytes = new Uint8Array(hex.length / 2)
  for (let i = 0; i < bytes.length; i++) bytes[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16)
  return bytes
}

function bytesToHex(bytes: Uint8Array): string {
  return [...bytes].map((byte) => byte.toString(16).padStart(2, '0')).join('')
}

// RFC 8032 test vector 1. This is a public test key, not the production signer.
const rfcSeed = hexToBytes('9d61b19deffd5a60ba844af492ec2cc44449c5697b326919703bac031cae7f60')
const rfcPublic = '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo'
const rfcEmptySignature = hexToBytes(
  'e5564300c360ac729086e2cc806e828a84877f1eb8e5d974d873e065224901555fb8821590a33bacc61e39701cf9b46bd25bf5f0595bbe24655141438e7a100b',
)

const claims = {
  booking_id: '11111111-1111-4111-8111-111111111111',
  reference: 'AB12CD34',
  operator_id: '22222222-2222-4222-8222-222222222222',
  bus_id: '33333333-3333-4333-8333-333333333333',
  travel_date: '2026-12-01',
  seats: ['12', '1', '3'],
  ticket_rev: 1,
  key_id: 'voya-ed25519-1',
}

Deno.test('canonical ticket payload keeps a fixed key order and numeric seats', () => {
  assertEquals(sortSeats(['12', '1', '3']), ['1', '3', '12'])
  assertEquals(
    canonicalTicketPayload(claims),
    '{"v":1,"booking_id":"11111111-1111-4111-8111-111111111111","reference":"AB12CD34","operator_id":"22222222-2222-4222-8222-222222222222","bus_id":"33333333-3333-4333-8333-333333333333","travel_date":"2026-12-01","seats":["1","3","12"],"ticket_rev":1,"key_id":"voya-ed25519-1"}',
  )
})

Deno.test('Ed25519 PKCS8 matches the RFC 8032 test vector', async () => {
  const der = ed25519SeedToPkcs8(rfcSeed)
  assertEquals(await publicKeyBase64Url(der), rfcPublic)
  const signature = await signCanonical(der, '')
  const raw = Uint8Array.from(atob(signature.replaceAll('-', '+').replaceAll('_', '/') + '=='), (char) => char.charCodeAt(0))
  assertEquals(bytesToHex(raw.subarray(0, 64)), bytesToHex(rfcEmptySignature))
})

Deno.test('a signed payload round-trips through the QR and verifies', async () => {
  const der = ed25519SeedToPkcs8(rfcSeed)
  const payload = canonicalTicketPayload(claims)
  const signature = await signCanonical(der, payload)
  const qr = encodeTicketQr(payload, signature, claims.key_id)
  assertEquals(qr.startsWith('VOYA1.voya-ed25519-1.'), true)
  const keyBytes = new ArrayBuffer(der.byteLength)
  new Uint8Array(keyBytes).set(der)
  const privateKey = await crypto.subtle.importKey('pkcs8', keyBytes, { name: 'Ed25519' }, true, ['sign'])
  const jwk = await crypto.subtle.exportKey('jwk', privateKey) as { x?: string }
  const publicKey = await crypto.subtle.importKey(
    'jwk',
    { kty: 'OKP', crv: 'Ed25519', x: jwk.x },
    { name: 'Ed25519' },
    false,
    ['verify'],
  )
  const message = new TextEncoder().encode(payload)
  const messageBytes = new ArrayBuffer(message.byteLength)
  new Uint8Array(messageBytes).set(message)
  const signatureBytes = base64UrlToBytes(signature)
  const signatureBuffer = new ArrayBuffer(signatureBytes.byteLength)
  new Uint8Array(signatureBuffer).set(signatureBytes)
  assertEquals(
    await crypto.subtle.verify({ name: 'Ed25519' }, publicKey, signatureBuffer, messageBytes),
    true,
  )
  assertEquals(
    signature,
    'rGi0Jeps8mP5g23DDW9J9Forh745G9AkncBWabEK9ApixlxNedYYhBjNlEDuLCu6So-I-y66p2LYs5vkKXgsAQ',
  )
})
