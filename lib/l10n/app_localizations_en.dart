// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Voya';

  @override
  String get tagline => 'Zambia\'s Smart Bus Booking';

  @override
  String get loading => 'Loading…';

  @override
  String get retry => 'Retry';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get save => 'Save';

  @override
  String get done => 'Done';

  @override
  String get back => 'Back';

  @override
  String get next => 'Next';

  @override
  String get close => 'Close';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get ok => 'OK';

  @override
  String get error => 'Error';

  @override
  String get somethingWentWrong => 'Something went wrong';

  @override
  String get noInternet => 'No internet connection';

  @override
  String get offlineBanner => 'You\'re offline — showing cached data';

  @override
  String get search => 'Search';

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get signOut => 'Sign Out';

  @override
  String get signOutConfirm => 'Are you sure you want to sign out?';

  @override
  String get signOutYes => 'Yes, Sign Out';

  @override
  String get active => 'Active';

  @override
  String get inactive => 'Inactive';

  @override
  String get welcomeBack => 'Welcome back';

  @override
  String get signInSubtitle => 'Sign in to continue your journey';

  @override
  String get emailAddress => 'Email address';

  @override
  String get password => 'Password';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get signIn => 'Sign In';

  @override
  String get noAccount => 'Don\'t have an account?';

  @override
  String get signUp => 'Sign up';

  @override
  String get enterEmail => 'Please enter your email';

  @override
  String get enterPassword => 'Please enter your password';

  @override
  String get createAccount => 'Create Account';

  @override
  String get fullName => 'Full name';

  @override
  String get phoneNumber => 'Phone number';

  @override
  String get alreadyHaveAccount => 'Already have an account?';

  @override
  String get enterFullName => 'Please enter your full name';

  @override
  String get enterPhone => 'Please enter your phone number';

  @override
  String get chooseRole => 'Choose your role';

  @override
  String get roleSubtitle => 'How will you use Voya?';

  @override
  String get rolePassenger => 'I\'m a passenger';

  @override
  String get rolePassengerDesc => 'Search and book intercity bus trips';

  @override
  String get roleOperator => 'I\'m a bus operator';

  @override
  String get roleOperatorDesc => 'Manage routes, buses and schedules';

  @override
  String get continueButton => 'Continue';

  @override
  String get forgotPasswordTitle => 'Forgot Password';

  @override
  String get forgotPasswordSubtitle => 'We\'ll send you a reset link';

  @override
  String get sendResetLink => 'Send Reset Link';

  @override
  String get backToLogin => 'Back to login';

  @override
  String get resetPassword => 'Reset Password';

  @override
  String get newPassword => 'New password';

  @override
  String get confirmPassword => 'Confirm password';

  @override
  String get passwordsNoMatch => 'Passwords don\'t match';

  @override
  String get updatePassword => 'Update Password';

  @override
  String get helloTraveller => 'Hello, Traveller 👋';

  @override
  String helloName(String name) {
    return 'Hello, $name 👋';
  }

  @override
  String get whereGoing => 'Where are you going?';

  @override
  String get from => 'From';

  @override
  String get to => 'To';

  @override
  String get selectCity => 'Select city';

  @override
  String get searchCity => 'Search city...';

  @override
  String get date => 'Date';

  @override
  String get passengers => 'Passengers';

  @override
  String passengerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count passengers',
      one: '1 passenger',
    );
    return '$_temp0';
  }

  @override
  String get searchBuses => 'Search Buses';

  @override
  String get popularRoutes => 'Popular Routes';

  @override
  String get numberOfPassengers => 'Number of passengers';

  @override
  String get selectOriginAndDestination =>
      'Please select origin and destination';

  @override
  String get sameOriginDestination =>
      'Origin and destination cannot be the same';

  @override
  String get noBusesFound => 'No buses found';

  @override
  String get tryDifferentDate => 'Try a different date or route';

  @override
  String get changeSearch => 'Change search';

  @override
  String seatsLeft(int count) {
    return '$count seats left';
  }

  @override
  String get soldOut => 'Sold out';

  @override
  String get book => 'Book';

  @override
  String get full => 'Full';

  @override
  String get selectSeats => 'Select Seats';

  @override
  String get seatAvailable => 'Available';

  @override
  String get seatSelected => 'Selected';

  @override
  String get seatTaken => 'Taken';

  @override
  String get passengerDetails => 'Passenger Details';

  @override
  String passengerNumber(int number) {
    return 'Passenger $number';
  }

  @override
  String get paymentMethod => 'Payment Method';

  @override
  String get payWithMobileMoney => 'Pay with Mobile Money';

  @override
  String get payWithCash => 'Pay with Cash';

  @override
  String get mobileNumber => 'Mobile number';

  @override
  String get totalAmount => 'Total';

  @override
  String get confirmBooking => 'Confirm Booking';

  @override
  String get bookingConfirmed => 'Booking Confirmed!';

  @override
  String get bookingReference => 'Booking Reference';

  @override
  String get downloadTicket => 'Download Ticket';

  @override
  String get shareTicket => 'Share Ticket';

  @override
  String get returnHome => 'Return Home';

  @override
  String get processingPayment => 'Processing Payment';

  @override
  String get approvePrompt => 'Please approve the payment prompt on your phone';

  @override
  String get timeRemaining => 'Time remaining';

  @override
  String get paymentSuccessful => 'Payment Successful';

  @override
  String get paymentFailed => 'Payment Failed';

  @override
  String get tryAgain => 'Try Again';

  @override
  String get myTickets => 'My Tickets';

  @override
  String get upcoming => 'Upcoming';

  @override
  String get past => 'Past';

  @override
  String get cancelled => 'Cancelled';

  @override
  String get noUpcomingTrips => 'No upcoming trips';

  @override
  String get bookBusToStart => 'Book a bus to get started';

  @override
  String get searchRoutes => 'Search routes';

  @override
  String get noPastTrips => 'No past trips';

  @override
  String get completedTripsHere => 'Completed trips will appear here';

  @override
  String get noCancelledBookings => 'No cancelled bookings';

  @override
  String get yourTicket => 'Your Ticket';

  @override
  String get passenger => 'Passenger';

  @override
  String get seat => 'Seat';

  @override
  String get operator => 'Operator';

  @override
  String get departure => 'Departure';

  @override
  String get arrival => 'Arrival';

  @override
  String get duration => 'Duration';

  @override
  String get myProfile => 'My Profile';

  @override
  String get editProfile => 'Edit Profile';

  @override
  String get saveChanges => 'Save Changes';

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get notifications => 'Notifications';

  @override
  String get helpSupport => 'Help & Support';

  @override
  String get aboutVoya => 'About Voya';

  @override
  String get chooseLanguage => 'Choose Language';

  @override
  String get languageSubtitle => 'Select your preferred language';

  @override
  String get langEnglish => 'English';

  @override
  String get langBemba => 'Bemba';

  @override
  String get langNyanja => 'Nyanja';

  @override
  String get langTonga => 'Tonga';

  @override
  String get langLozi => 'Lozi';

  @override
  String get getStarted => 'Get Started';

  @override
  String get navSearch => 'Search';

  @override
  String get navTickets => 'Tickets';

  @override
  String get navProfile => 'Profile';

  @override
  String get adminPanel => 'Admin Panel';

  @override
  String get operatorDashboard => 'Operator Dashboard';

  @override
  String get confirmedStatus => 'Confirmed';

  @override
  String get cancelledStatus => 'Cancelled';

  @override
  String get checkedInStatus => 'Checked In';

  @override
  String get pendingStatus => 'Pending';
}
