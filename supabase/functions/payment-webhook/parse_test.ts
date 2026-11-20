import { assertEquals } from 'jsr:@std/assert@1'
import { amountMatches, parseWebhook } from './parse.ts'

const bookingId = '11111111-1111-4111-8111-111111111111'

Deno.test('live success payload uses reference as the booking id', () => {
  const parsed = parseWebhook({
    event: 'payment.success',
    data: { transaction_id: 'EP-1', reference: bookingId },
  })
  assertEquals(parsed, {
    kind: 'payment',
    event: 'payment.success',
    bookingId,
    transactionId: 'EP-1',
    amount: null,
    currency: null,
  })
})

Deno.test('payment.failed is accepted and payment.test is ignored', () => {
  assertEquals(parseWebhook({
    event: 'payment.failed',
    data: { transaction_id: 'EP-2', reference: bookingId },
  }).kind, 'payment')
  assertEquals(parseWebhook({ event: 'payment.test', data: {} }), { kind: 'test' })
})

Deno.test('a human booking reference is not treated as the booking id', () => {
  const parsed = parseWebhook({
    event: 'payment.success',
    data: { transaction_id: 'EP-3', reference: 'AB12CD34' },
  })
  assertEquals(parsed.kind, 'invalid')
})

Deno.test('a present amount and currency are kept for the fare check', () => {
  const parsed = parseWebhook({
    event: 'payment.success',
    data: {
      transaction_id: 'EP-4',
      reference: bookingId,
      amount: '150.00',
      currency: 'zmw',
    },
  })
  if (parsed.kind !== 'payment' || parsed.amount === null) {
    throw new Error('expected an amount')
  }
  assertEquals(parsed.amount, 150)
  assertEquals(parsed.currency, 'ZMW')
  assertEquals(amountMatches(parsed.amount, 150), true)
  assertEquals(amountMatches(parsed.amount, 300), false)
})
