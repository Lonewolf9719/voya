import { assertEquals } from 'jsr:@std/assert@1'
import { isStaleFcmToken, parseServiceAccount, sendPush, signServiceAccountJwt } from './fcm.ts'

function pemFromDer(der: ArrayBuffer): string {
  const bytes = new Uint8Array(der)
  let binary = ''
  for (const byte of bytes) binary += String.fromCharCode(byte)
  const body = btoa(binary).match(/.{1,64}/g)?.join('\n') ?? ''
  return `-----BEGIN PRIVATE KEY-----\n${body}\n-----END PRIVATE KEY-----\n`
}

Deno.test('stale FCM tokens are the unregistered ones, not a bad payload', () => {
  assertEquals(isStaleFcmToken(404, {
    error: { status: 'NOT_FOUND', details: [{ errorCode: 'UNREGISTERED' }] },
  }), true)
  assertEquals(isStaleFcmToken(400, {
    error: {
      status: 'INVALID_ARGUMENT',
      message: 'The registration token is not a valid FCM registration token',
      details: [{ errorCode: 'INVALID_ARGUMENT' }],
    },
  }), true)
  assertEquals(isStaleFcmToken(400, {
    error: { status: 'INVALID_ARGUMENT', message: 'Request contains an invalid argument', details: [{ errorCode: 'INVALID_ARGUMENT' }] },
  }), false)
  assertEquals(isStaleFcmToken(500, { error: { status: 'INTERNAL' } }), false)
})

Deno.test('service account JSON must include the messaging fields', () => {
  let failed = false
  try {
    parseServiceAccount('{"project_id":"voya"}')
  } catch {
    failed = true
  }
  assertEquals(failed, true)
})

Deno.test('the Google JWT is RS256 and sendPush drops a dead token', async () => {
  const pair = await crypto.subtle.generateKey(
    {
      name: 'RSASSA-PKCS1-v1_5',
      modulusLength: 2048,
      publicExponent: new Uint8Array([1, 0, 1]),
      hash: 'SHA-256',
    },
    true,
    ['sign', 'verify'],
  )
  const pkcs8 = await crypto.subtle.exportKey('pkcs8', pair.privateKey)
  const account = parseServiceAccount(JSON.stringify({
    project_id: 'voya-test',
    client_email: 'push@voya-test.iam.gserviceaccount.com',
    private_key: pemFromDer(pkcs8),
    token_uri: 'https://oauth2.googleapis.com/token',
  }))
  const jwt = await signServiceAccountJwt(account, 1_700_000_000)
  const [header, payload, signature] = jwt.split('.')
  assertEquals(JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(header.replaceAll('-', '+').replaceAll('_', '/')), (c) => c.charCodeAt(0)))).alg, 'RS256')
  const claims = JSON.parse(new TextDecoder().decode(Uint8Array.from(atob(payload.replaceAll('-', '+').replaceAll('_', '/')), (c) => c.charCodeAt(0))))
  assertEquals(claims.scope, 'https://www.googleapis.com/auth/firebase.messaging')
  const signed = new TextEncoder().encode(`${header}.${payload}`)
  const sigBytes = Uint8Array.from(atob(signature.replaceAll('-', '+').replaceAll('_', '/') + '='.repeat((4 - signature.length % 4) % 4)), (c) => c.charCodeAt(0))
  assertEquals(
    await crypto.subtle.verify('RSASSA-PKCS1-v1_5', pair.publicKey, sigBytes, signed),
    true,
  )

  const calls: string[] = []
  const fetchImpl: typeof fetch = (input, init) => {
    const url = String(input)
    calls.push(url)
    if (url.includes('oauth2.googleapis.com')) {
      return Promise.resolve(new Response(JSON.stringify({ access_token: 'ya29.test', expires_in: 3600 }), { status: 200 }))
    }
    const body = JSON.parse(String(init?.body)) as { message: { token: string } }
    const status = body.message.token === 'dead' ? 404 : 200
    const payloadBody = status === 404
      ? { error: { status: 'NOT_FOUND', details: [{ errorCode: 'UNREGISTERED' }] } }
      : { name: 'projects/voya-test/messages/1' }
    return Promise.resolve(new Response(JSON.stringify(payloadBody), { status }))
  }

  const result = await sendPush({
    account,
    tokens: ['alive', 'dead', 'alive'],
    title: 'Bus departed',
    body: 'Voya: Lusaka → Ndola at 08:00 has departed.',
    data: { kind: 'departed' },
    fetchImpl,
    now: () => 1_700_000_000_000,
  })
  assertEquals(result.sent, 1)
  assertEquals(result.staleTokens, ['dead'])
  assertEquals(result.failed, 0)
  assertEquals(calls.some((url) => url.includes('/v1/projects/voya-test/messages:send')), true)
})
