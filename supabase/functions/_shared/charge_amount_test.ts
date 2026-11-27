import { assertEquals } from 'jsr:@std/assert@1'
import { chargeAmount, passengerCount } from './charge_amount.ts'

Deno.test('a snapshotted total is the amount charged', () => {
  assertEquals(chargeAmount({
    bus_price: 150,
    passengers: [{}, {}],
    total_amount: 340,
  }), 340)
  assertEquals(chargeAmount({
    bus_price: 150,
    passengers: [{}, {}],
    total_amount: '340.00',
  }), 340)
})

Deno.test('a zero total is a real snapshot', () => {
  assertEquals(chargeAmount({
    bus_price: 150,
    passengers: [{}],
    total_amount: 0,
  }), 0)
})

Deno.test('legacy bookings charge the fare times seats', () => {
  assertEquals(chargeAmount({
    bus_price: 80,
    passengers: [{}, {}],
    total_amount: null,
  }), 160)
  assertEquals(chargeAmount({
    bus_price: '80',
    passengers: [{}, {}, {}],
  }), 240)
  assertEquals(passengerCount([]), 1)
  assertEquals(chargeAmount({
    bus_price: 80,
    passengers: [],
    total_amount: '',
  }), 80)
})

Deno.test('a corrupt snapshot is not replaced with the fare', () => {
  assertEquals(Number.isNaN(chargeAmount({
    bus_price: 80,
    passengers: [{}],
    total_amount: 'nope',
  })), true)
})
