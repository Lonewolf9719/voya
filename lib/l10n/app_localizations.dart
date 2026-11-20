import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_bem.dart';
import 'app_localizations_en.dart';
import 'app_localizations_loz.dart';
import 'app_localizations_ny.dart';
import 'app_localizations_toi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('bem'),
    Locale('ny'),
    Locale('toi'),
    Locale('loz')
  ];

  /// Application name
  ///
  /// In en, this message translates to:
  /// **'Voya'**
  String get appName;

  /// App tagline
  ///
  /// In en, this message translates to:
  /// **'Zambia\'s Smart Bus Booking'**
  String get tagline;

  /// Generic loading text
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get loading;

  /// Retry button
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// Cancel button
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Confirm button
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// Save button
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// Done button
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// Back button
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// Next button
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// Close button
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// Yes option
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No option
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// OK button
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// Error label
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// Generic error message
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get somethingWentWrong;

  /// Offline state message
  ///
  /// In en, this message translates to:
  /// **'No internet connection'**
  String get noInternet;

  /// Offline banner text
  ///
  /// In en, this message translates to:
  /// **'You\'re offline — showing cached data'**
  String get offlineBanner;

  /// Search label
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// Edit button
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// Delete button
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// Sign out button
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get signOut;

  /// Sign out confirmation dialog message
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to sign out?'**
  String get signOutConfirm;

  /// Confirm sign out
  ///
  /// In en, this message translates to:
  /// **'Yes, Sign Out'**
  String get signOutYes;

  /// Active status label
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// Inactive status label
  ///
  /// In en, this message translates to:
  /// **'Inactive'**
  String get inactive;

  /// Login screen heading
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// Login screen subtitle
  ///
  /// In en, this message translates to:
  /// **'Sign in to continue your journey'**
  String get signInSubtitle;

  /// Email field label
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get emailAddress;

  /// Password field label
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// Forgot password link
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// Sign in button
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signIn;

  /// No account prompt
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get noAccount;

  /// Sign up link
  ///
  /// In en, this message translates to:
  /// **'Sign up'**
  String get signUp;

  /// Email validation message
  ///
  /// In en, this message translates to:
  /// **'Please enter your email'**
  String get enterEmail;

  /// Password validation message
  ///
  /// In en, this message translates to:
  /// **'Please enter your password'**
  String get enterPassword;

  /// Sign up screen heading
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get createAccount;

  /// Full name field label
  ///
  /// In en, this message translates to:
  /// **'Full name'**
  String get fullName;

  /// Phone number field label
  ///
  /// In en, this message translates to:
  /// **'Phone number'**
  String get phoneNumber;

  /// Already have account prompt
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get alreadyHaveAccount;

  /// Full name validation
  ///
  /// In en, this message translates to:
  /// **'Please enter your full name'**
  String get enterFullName;

  /// Phone validation
  ///
  /// In en, this message translates to:
  /// **'Please enter your phone number'**
  String get enterPhone;

  /// Role selection heading
  ///
  /// In en, this message translates to:
  /// **'Choose your role'**
  String get chooseRole;

  /// Role selection subtitle
  ///
  /// In en, this message translates to:
  /// **'How will you use Voya?'**
  String get roleSubtitle;

  /// Passenger role option
  ///
  /// In en, this message translates to:
  /// **'I\'m a passenger'**
  String get rolePassenger;

  /// Passenger role description
  ///
  /// In en, this message translates to:
  /// **'Search and book intercity bus trips'**
  String get rolePassengerDesc;

  /// Operator role option
  ///
  /// In en, this message translates to:
  /// **'I\'m a bus operator'**
  String get roleOperator;

  /// Operator role description
  ///
  /// In en, this message translates to:
  /// **'Manage routes, buses and schedules'**
  String get roleOperatorDesc;

  /// Continue button
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueButton;

  /// Forgot password screen title
  ///
  /// In en, this message translates to:
  /// **'Forgot Password'**
  String get forgotPasswordTitle;

  /// Forgot password subtitle
  ///
  /// In en, this message translates to:
  /// **'We\'ll send you a reset link'**
  String get forgotPasswordSubtitle;

  /// Send reset link button
  ///
  /// In en, this message translates to:
  /// **'Send Reset Link'**
  String get sendResetLink;

  /// Back to login link
  ///
  /// In en, this message translates to:
  /// **'Back to login'**
  String get backToLogin;

  /// Reset password screen title
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get resetPassword;

  /// New password field
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// Confirm password field
  ///
  /// In en, this message translates to:
  /// **'Confirm password'**
  String get confirmPassword;

  /// Password mismatch error
  ///
  /// In en, this message translates to:
  /// **'Passwords don\'t match'**
  String get passwordsNoMatch;

  /// Update password button
  ///
  /// In en, this message translates to:
  /// **'Update Password'**
  String get updatePassword;

  /// Greeting for unknown user
  ///
  /// In en, this message translates to:
  /// **'Hello, Traveller 👋'**
  String get helloTraveller;

  /// Greeting with user name
  ///
  /// In en, this message translates to:
  /// **'Hello, {name} 👋'**
  String helloName(String name);

  /// Home screen heading
  ///
  /// In en, this message translates to:
  /// **'Where are you going?'**
  String get whereGoing;

  /// Origin label
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get from;

  /// Destination label
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get to;

  /// City picker placeholder
  ///
  /// In en, this message translates to:
  /// **'Select city'**
  String get selectCity;

  /// City search hint
  ///
  /// In en, this message translates to:
  /// **'Search city...'**
  String get searchCity;

  /// Date label
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get date;

  /// Passengers label
  ///
  /// In en, this message translates to:
  /// **'Passengers'**
  String get passengers;

  /// Passenger count with pluralization
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 passenger} other{{count} passengers}}'**
  String passengerCount(int count);

  /// Search buses button
  ///
  /// In en, this message translates to:
  /// **'Search Buses'**
  String get searchBuses;

  /// Popular routes section heading
  ///
  /// In en, this message translates to:
  /// **'Popular Routes'**
  String get popularRoutes;

  /// Passenger picker sheet title
  ///
  /// In en, this message translates to:
  /// **'Number of passengers'**
  String get numberOfPassengers;

  /// Validation: missing origin or destination
  ///
  /// In en, this message translates to:
  /// **'Please select origin and destination'**
  String get selectOriginAndDestination;

  /// Validation: same origin and destination
  ///
  /// In en, this message translates to:
  /// **'Origin and destination cannot be the same'**
  String get sameOriginDestination;

  /// Empty results heading
  ///
  /// In en, this message translates to:
  /// **'No buses found'**
  String get noBusesFound;

  /// Empty results subtitle
  ///
  /// In en, this message translates to:
  /// **'Try a different date or route'**
  String get tryDifferentDate;

  /// Change search action
  ///
  /// In en, this message translates to:
  /// **'Change search'**
  String get changeSearch;

  /// Available seats label
  ///
  /// In en, this message translates to:
  /// **'{count} seats left'**
  String seatsLeft(int count);

  /// Sold out label
  ///
  /// In en, this message translates to:
  /// **'Sold out'**
  String get soldOut;

  /// Book button on results card
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get book;

  /// Full bus label
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get full;

  /// Seat selection step heading
  ///
  /// In en, this message translates to:
  /// **'Select Seats'**
  String get selectSeats;

  /// Available seat label
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get seatAvailable;

  /// Selected seat label
  ///
  /// In en, this message translates to:
  /// **'Selected'**
  String get seatSelected;

  /// Taken seat label
  ///
  /// In en, this message translates to:
  /// **'Taken'**
  String get seatTaken;

  /// Passenger details step heading
  ///
  /// In en, this message translates to:
  /// **'Passenger Details'**
  String get passengerDetails;

  /// Passenger number label
  ///
  /// In en, this message translates to:
  /// **'Passenger {number}'**
  String passengerNumber(int number);

  /// Payment step heading
  ///
  /// In en, this message translates to:
  /// **'Payment Method'**
  String get paymentMethod;

  /// Mobile money payment option
  ///
  /// In en, this message translates to:
  /// **'Pay with Mobile Money'**
  String get payWithMobileMoney;

  /// Cash payment option
  ///
  /// In en, this message translates to:
  /// **'Pay with Cash'**
  String get payWithCash;

  /// Mobile money number field
  ///
  /// In en, this message translates to:
  /// **'Mobile number'**
  String get mobileNumber;

  /// Total amount label
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get totalAmount;

  /// Confirm booking button
  ///
  /// In en, this message translates to:
  /// **'Confirm Booking'**
  String get confirmBooking;

  /// Confirmation screen heading
  ///
  /// In en, this message translates to:
  /// **'Booking Confirmed!'**
  String get bookingConfirmed;

  /// Booking reference label
  ///
  /// In en, this message translates to:
  /// **'Booking Reference'**
  String get bookingReference;

  /// Download ticket button
  ///
  /// In en, this message translates to:
  /// **'Download Ticket'**
  String get downloadTicket;

  /// Share ticket button
  ///
  /// In en, this message translates to:
  /// **'Share Ticket'**
  String get shareTicket;

  /// Return home button
  ///
  /// In en, this message translates to:
  /// **'Return Home'**
  String get returnHome;

  /// Payment pending screen heading
  ///
  /// In en, this message translates to:
  /// **'Processing Payment'**
  String get processingPayment;

  /// Payment pending instruction
  ///
  /// In en, this message translates to:
  /// **'Please approve the payment prompt on your phone'**
  String get approvePrompt;

  /// Countdown label
  ///
  /// In en, this message translates to:
  /// **'Time remaining'**
  String get timeRemaining;

  /// Payment success heading
  ///
  /// In en, this message translates to:
  /// **'Payment Successful'**
  String get paymentSuccessful;

  /// Payment failed heading
  ///
  /// In en, this message translates to:
  /// **'Payment Failed'**
  String get paymentFailed;

  /// Try again button
  ///
  /// In en, this message translates to:
  /// **'Try Again'**
  String get tryAgain;

  /// My tickets screen title
  ///
  /// In en, this message translates to:
  /// **'My Tickets'**
  String get myTickets;

  /// Upcoming trips tab
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get upcoming;

  /// Past trips tab
  ///
  /// In en, this message translates to:
  /// **'Past'**
  String get past;

  /// Cancelled trips tab
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get cancelled;

  /// Empty upcoming tab heading
  ///
  /// In en, this message translates to:
  /// **'No upcoming trips'**
  String get noUpcomingTrips;

  /// Empty upcoming tab subtitle
  ///
  /// In en, this message translates to:
  /// **'Book a bus to get started'**
  String get bookBusToStart;

  /// Search routes action label
  ///
  /// In en, this message translates to:
  /// **'Search routes'**
  String get searchRoutes;

  /// Empty past tab heading
  ///
  /// In en, this message translates to:
  /// **'No past trips'**
  String get noPastTrips;

  /// Empty past tab subtitle
  ///
  /// In en, this message translates to:
  /// **'Completed trips will appear here'**
  String get completedTripsHere;

  /// Empty cancelled tab heading
  ///
  /// In en, this message translates to:
  /// **'No cancelled bookings'**
  String get noCancelledBookings;

  /// Ticket screen title
  ///
  /// In en, this message translates to:
  /// **'Your Ticket'**
  String get yourTicket;

  /// Passenger label on ticket
  ///
  /// In en, this message translates to:
  /// **'Passenger'**
  String get passenger;

  /// Seat label
  ///
  /// In en, this message translates to:
  /// **'Seat'**
  String get seat;

  /// Operator label
  ///
  /// In en, this message translates to:
  /// **'Operator'**
  String get operator;

  /// Departure label
  ///
  /// In en, this message translates to:
  /// **'Departure'**
  String get departure;

  /// Arrival label
  ///
  /// In en, this message translates to:
  /// **'Arrival'**
  String get arrival;

  /// Duration label
  ///
  /// In en, this message translates to:
  /// **'Duration'**
  String get duration;

  /// Profile screen title
  ///
  /// In en, this message translates to:
  /// **'My Profile'**
  String get myProfile;

  /// Edit profile button
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get editProfile;

  /// Save changes button
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get saveChanges;

  /// Settings section heading
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// Language settings option
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// Notifications settings option
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// Help & support option
  ///
  /// In en, this message translates to:
  /// **'Help & Support'**
  String get helpSupport;

  /// About Voya option
  ///
  /// In en, this message translates to:
  /// **'About Voya'**
  String get aboutVoya;

  /// Language picker screen title
  ///
  /// In en, this message translates to:
  /// **'Choose Language'**
  String get chooseLanguage;

  /// Language picker subtitle
  ///
  /// In en, this message translates to:
  /// **'Select your preferred language'**
  String get languageSubtitle;

  /// English language option
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get langEnglish;

  /// Bemba language option
  ///
  /// In en, this message translates to:
  /// **'Bemba'**
  String get langBemba;

  /// Nyanja language option
  ///
  /// In en, this message translates to:
  /// **'Nyanja'**
  String get langNyanja;

  /// Tonga language option
  ///
  /// In en, this message translates to:
  /// **'Tonga'**
  String get langTonga;

  /// Lozi language option
  ///
  /// In en, this message translates to:
  /// **'Lozi'**
  String get langLozi;

  /// Get started button on language picker
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get getStarted;

  /// Bottom nav search tab
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// Bottom nav tickets tab
  ///
  /// In en, this message translates to:
  /// **'Tickets'**
  String get navTickets;

  /// Bottom nav profile tab
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// Admin panel tooltip
  ///
  /// In en, this message translates to:
  /// **'Admin Panel'**
  String get adminPanel;

  /// Operator dashboard tooltip
  ///
  /// In en, this message translates to:
  /// **'Operator Dashboard'**
  String get operatorDashboard;

  /// Confirmed booking status
  ///
  /// In en, this message translates to:
  /// **'Confirmed'**
  String get confirmedStatus;

  /// Cancelled booking status
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get cancelledStatus;

  /// Checked in booking status
  ///
  /// In en, this message translates to:
  /// **'Checked In'**
  String get checkedInStatus;

  /// Pending booking status
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pendingStatus;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['bem', 'en', 'loz', 'ny', 'toi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'bem':
      return AppLocalizationsBem();
    case 'en':
      return AppLocalizationsEn();
    case 'loz':
      return AppLocalizationsLoz();
    case 'ny':
      return AppLocalizationsNy();
    case 'toi':
      return AppLocalizationsToi();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
