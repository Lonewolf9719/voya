// Hand-written contract for the live VOYA schema. Regenerate with
// `supabase gen types typescript --project-id wbdmfjxozwxetninqiew`
// after the migrations in this folder are applied.

export type BookingStatus =
  | 'Pending Payment'
  | 'Confirmed'
  | 'Payment Failed'
  | 'Cancelled'
  | 'Checked-in'
  | 'Completed'
  | 'No-show'
  | 'Refunded'

export type PaymentProvider =
  | 'mtn_momo'
  | 'airtel_money'
  | 'zamtel_kwacha'
  | 'cash'

export type AppRole = 'admin' | 'user'
export type ProfileRole = 'passenger' | 'operator' | 'admin' | 'conductor'

export interface Profile {
  id: string
  user_id: string
  full_name: string | null
  phone: string | null
  email: string | null
  avatar_url: string | null
  role: ProfileRole
  operator_id: string | null
  created_at: string
  updated_at: string
}

export interface Operator {
  id: string
  name: string
  phone: string | null
  email: string | null
  logo_url: string | null
  contact_person: string | null
  description: string | null
  is_active: boolean
  created_at: string
}

export interface Booking {
  id: string
  user_id: string
  reference: string
  bus_id: string
  bus_price: number
  fare_subtotal: number | null
  booking_fee: number | null
  total_amount: number | null
  operator_commission: number | null
  operator_payout: number | null
  platform_fee: number | null
  status: BookingStatus
  payment_provider: PaymentProvider
  payment_phone: string | null
  travel_date: string | null
  bus_origin: string
  bus_destination: string
  passengers: Array<{
    name: string
    phone?: string
    idNumber?: string
    seatNumber: string
  }>
}

/** Live singleton. operator_commission_rate is a fraction of the fare, 0 to 1, not a percent. */
export interface FeeSettings {
  singleton: boolean
  booking_fee_per_seat_zmw: number
  operator_commission_enabled: boolean
  operator_commission_rate: number
  updated_at: string
}
