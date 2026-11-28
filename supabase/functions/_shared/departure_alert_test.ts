import { assertEquals } from 'jsr:@std/assert@1'
import { departureAlertCopy, isDelayMinutes } from './departure_alert.ts'

Deno.test('delay and departure copy is a fixed template', () => {
  assertEquals(isDelayMinutes(30), true)
  assertEquals(isDelayMinutes(20), false)
  assertEquals(departureAlertCopy({
    operatorName: 'Baobab',
    origin: 'Lusaka',
    destination: 'Ndola',
    departureTime: '08:00',
    kind: 'delay',
    delayMinutes: 30,
  }), {
    title: 'Bus delayed',
    body: 'Baobab: Lusaka → Ndola at 08:00 is delayed by 30 minutes.',
  })
  assertEquals(departureAlertCopy({
    operatorName: 'Baobab',
    origin: 'Lusaka',
    destination: 'Ndola',
    departureTime: '08:00',
    kind: 'departed',
    delayMinutes: null,
  }).body, 'Baobab: Lusaka → Ndola at 08:00 has departed.')
})
