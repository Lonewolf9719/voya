import { createClient } from '@supabase/supabase-js'

const supabaseUrl = 'https://wbdmfjxozwxetninqiew.supabase.co'
const supabaseKey = 'sb_publishable_Bbj8PLZAqaY9gE8oPhyVwg_cawjKUtg'

export const supabase = createClient(supabaseUrl, supabaseKey)
