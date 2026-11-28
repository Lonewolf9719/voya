// FCM HTTP v1. The legacy https://fcm.googleapis.com/fcm/send endpoint is shut down.
// FCM_SERVICE_ACCOUNT_JSON is the Firebase service-account file. It is never logged.

const FCM_SCOPE = 'https://www.googleapis.com/auth/firebase.messaging'
const tokenCache = new Map<string, { token: string; expiresAt: number }>()

export type ServiceAccount = {
  project_id: string
  client_email: string
  private_key: string
  token_uri: string
}

export type PushRequest = {
  account: ServiceAccount
  tokens: string[]
  title: string
  body: string
  data?: Record<string, string>
  fetchImpl?: typeof fetch
  now?: () => number
}

export type PushResult = {
  sent: number
  failed: number
  staleTokens: string[]
}

export function resetFcmTokenCache(): void {
  tokenCache.clear()
}

export function parseServiceAccount(raw: string): ServiceAccount {
  let parsed: unknown
  try {
    parsed = JSON.parse(raw)
  } catch {
    throw new Error('FCM service account is not valid JSON')
  }
  if (!parsed || typeof parsed !== 'object') {
    throw new Error('FCM service account is not valid JSON')
  }
  const row = parsed as Record<string, unknown>
  const projectId = typeof row.project_id === 'string' ? row.project_id.trim() : ''
  const clientEmail = typeof row.client_email === 'string' ? row.client_email.trim() : ''
  const privateKey = typeof row.private_key === 'string' ? row.private_key : ''
  const tokenUri = typeof row.token_uri === 'string' && row.token_uri.trim()
    ? row.token_uri.trim()
    : 'https://oauth2.googleapis.com/token'
  if (!projectId || !clientEmail || !privateKey.includes('PRIVATE KEY')) {
    throw new Error('FCM service account is missing project_id, client_email, or private_key')
  }
  return {
    project_id: projectId,
    client_email: clientEmail,
    private_key: privateKey,
    token_uri: tokenUri,
  }
}

export function isStaleFcmToken(status: number, payload: unknown): boolean {
  if (status !== 400 && status !== 404) return false
  const error = payload && typeof payload === 'object'
    ? (payload as { error?: { status?: string; message?: string; details?: unknown } }).error
    : undefined
  if (!error) return status === 404
  const message = (error.message ?? '').toLowerCase()
  const details = Array.isArray(error.details) ? error.details : []
  for (const detail of details) {
    if (!detail || typeof detail !== 'object') continue
    const code = (detail as { errorCode?: string }).errorCode
    if (code === 'UNREGISTERED') return true
    if (code === 'INVALID_ARGUMENT' && message.includes('token')) return true
  }
  if (error.status === 'NOT_FOUND' || error.status === 'UNREGISTERED') return true
  return message.includes('not a valid fcm registration token') || message.includes('unregistered')
}

function bytesToBase64Url(bytes: Uint8Array): string {
  let binary = ''
  for (const byte of bytes) binary += String.fromCharCode(byte)
  return btoa(binary).replaceAll('+', '-').replaceAll('/', '_').replaceAll('=', '')
}

function arrayBuffer(bytes: Uint8Array): ArrayBuffer {
  const copy = new ArrayBuffer(bytes.byteLength)
  new Uint8Array(copy).set(bytes)
  return copy
}

function pemToPkcs8(pem: string): Uint8Array {
  const body = pem
    .replace(/-----BEGIN PRIVATE KEY-----/g, '')
    .replace(/-----END PRIVATE KEY-----/g, '')
    .replace(/\s+/g, '')
  const binary = atob(body)
  const bytes = new Uint8Array(binary.length)
  for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i)
  return bytes
}

export async function signServiceAccountJwt(
  account: ServiceAccount,
  nowSeconds: number,
): Promise<string> {
  const header = bytesToBase64Url(new TextEncoder().encode(JSON.stringify({
    alg: 'RS256',
    typ: 'JWT',
  })))
  const claims = bytesToBase64Url(new TextEncoder().encode(JSON.stringify({
    iss: account.client_email,
    scope: FCM_SCOPE,
    aud: account.token_uri,
    iat: nowSeconds,
    exp: nowSeconds + 3600,
  })))
  const unsigned = `${header}.${claims}`
  const key = await crypto.subtle.importKey(
    'pkcs8',
    arrayBuffer(pemToPkcs8(account.private_key)),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  )
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    new TextEncoder().encode(unsigned),
  )
  return `${unsigned}.${bytesToBase64Url(new Uint8Array(signature))}`
}

async function accessToken(
  account: ServiceAccount,
  fetchImpl: typeof fetch,
  now: () => number,
): Promise<string> {
  const cached = tokenCache.get(account.client_email)
  const nowMs = now()
  if (cached && cached.expiresAt > nowMs + 60_000) return cached.token

  const assertion = await signServiceAccountJwt(account, Math.floor(nowMs / 1000))
  const response = await fetchImpl(account.token_uri, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  })
  const payload = await response.json().catch(() => null) as { access_token?: string; expires_in?: number } | null
  if (!response.ok || !payload?.access_token) {
    throw new Error('FCM access token request failed')
  }
  const expiresIn = typeof payload.expires_in === 'number' ? payload.expires_in : 3600
  tokenCache.set(account.client_email, {
    token: payload.access_token,
    expiresAt: nowMs + expiresIn * 1000,
  })
  return payload.access_token
}

export async function sendPush(request: PushRequest): Promise<PushResult> {
  const fetchImpl = request.fetchImpl ?? fetch
  const now = request.now ?? Date.now
  const tokens = [...new Set(request.tokens.map((token) => token.trim()).filter(Boolean))]
  if (tokens.length === 0) return { sent: 0, failed: 0, staleTokens: [] }

  const bearer = await accessToken(request.account, fetchImpl, now)
  const url = `https://fcm.googleapis.com/v1/projects/${request.account.project_id}/messages:send`
  const data: Record<string, string> = {}
  for (const [key, value] of Object.entries(request.data ?? {})) {
    data[key] = String(value)
  }

  const queue = [...tokens]
  let sent = 0
  let failed = 0
  const staleTokens: string[] = []

  async function worker(): Promise<void> {
    while (queue.length > 0) {
      const token = queue.shift()
      if (!token) return
      const response = await fetchImpl(url, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${bearer}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          message: {
            token,
            notification: { title: request.title, body: request.body },
            data,
          },
        }),
      })
      if (response.ok) {
        sent += 1
        continue
      }
      const payload = await response.json().catch(() => null)
      if (isStaleFcmToken(response.status, payload)) staleTokens.push(token)
      else failed += 1
    }
  }

  const workers = Math.min(5, queue.length)
  await Promise.all(Array.from({ length: workers }, () => worker()))
  return { sent, failed, staleTokens }
}

export async function deleteStaleTokens(
  admin: { from: (table: string) => { delete: () => { in: (column: string, values: string[]) => PromiseLike<{ error: { message: string } | null }> } } },
  tokens: string[],
): Promise<void> {
  if (tokens.length === 0) return
  const { error } = await admin.from('device_tokens').delete().in('token', tokens)
  if (error) console.error('Could not remove stale push tokens')
}
