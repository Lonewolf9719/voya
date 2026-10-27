class AppConstants {
  // Supabase
  static const supabaseUrl = 'https://wbdmfjxozwxetninqiew.supabase.co';
  static const supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6IndiZG1manhvend4ZXRuaW5xaWV3Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzI1MTk4MjUsImV4cCI6MjA4ODA5NTgyNX0.ZetW86T_4aHY3fyevqWEkQeM6Q26rPO2hGWE9N23jeI';

  // Firebase
  static const fcmSenderId = '581482862117';

  // App
  static const appName = 'Voya';
  static const supportPhone = '+260770390339';

  // Zambian cities for search autocomplete
  static const zambianCities = [
    'Lusaka',
    'Ndola',
    'Kitwe',
    'Livingstone',
    'Chipata',
    'Kabwe',
    'Solwezi',
    'Kasama',
    'Mansa',
    'Mongu',
    'Chingola',
    'Mufulira',
    'Luanshya',
    'Mazabuka',
    'Choma',
    'Petauke',
    'Sesheke',
    'Kalabo',
    'Samfya',
    'Mpika',
  ];

  // Bus classes
  static const busClasses = ['Economy', 'Business', 'Luxury'];

  // Booking statuses
  static const statusConfirmed = 'Confirmed';
  static const statusCancelled = 'Cancelled';
  static const statusCompleted = 'Completed';
  static const statusCheckedIn = 'Checked-in';
  static const statusNoShow = 'No-show';

  // User roles
  static const rolePassenger = 'passenger';
  static const roleOperator = 'operator';
  static const roleAdmin = 'admin';
  static const roleConductor = 'conductor';
}
