// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Bemba (`bem`).
class AppLocalizationsBem extends AppLocalizations {
  AppLocalizationsBem([String locale = 'bem']) : super(locale);

  @override
  String get appName => 'Voya';

  @override
  String get tagline => 'Ichibelo ca Basi mu Zambia';

  @override
  String get loading => 'Ulofitwa…';

  @override
  String get retry => 'Yako nabo';

  @override
  String get cancel => 'Shalaulula';

  @override
  String get confirm => 'Pokelela';

  @override
  String get save => 'Sungisha';

  @override
  String get done => 'Yapwa';

  @override
  String get back => 'Bwela';

  @override
  String get next => 'Iya';

  @override
  String get close => 'Pinda';

  @override
  String get yes => 'Ee';

  @override
  String get no => 'Awe';

  @override
  String get ok => 'Cino';

  @override
  String get error => 'Nkosa';

  @override
  String get somethingWentWrong => 'Tapacitika bwino';

  @override
  String get noInternet => 'Tapali intaneti';

  @override
  String get offlineBanner => 'Muli offline — twalelanda pa cakusungwa';

  @override
  String get search => 'Fwaya';

  @override
  String get edit => 'Sengula';

  @override
  String get delete => 'Futa';

  @override
  String get signOut => 'Fuma';

  @override
  String get signOutConfirm => 'Mulafuma ne? Mulaishiba?';

  @override
  String get signOutYes => 'Ee, Fuma';

  @override
  String get active => 'Yafyuka';

  @override
  String get inactive => 'Yaimina';

  @override
  String get welcomeBack => 'Mwabwelela';

  @override
  String get signInSubtitle => 'Ingila ukulwisha ulendo wobe';

  @override
  String get emailAddress => 'Adilesi ya imelo';

  @override
  String get password => 'Cinchita ca kubulungwa';

  @override
  String get forgotPassword => 'Mwaiwala cinchita?';

  @override
  String get signIn => 'Ingila';

  @override
  String get noAccount => 'Tamuli na akawunti?';

  @override
  String get signUp => 'Lemba';

  @override
  String get enterEmail => 'Shopeni adilesi ya imelo';

  @override
  String get enterPassword => 'Shopeni cinchita ca kubulungwa';

  @override
  String get createAccount => 'Lenga Akawunti';

  @override
  String get fullName => 'Ishina lyonse';

  @override
  String get phoneNumber => 'Nambala ya foni';

  @override
  String get alreadyHaveAccount => 'Muli na akawunti kale?';

  @override
  String get enterFullName => 'Shopeni ishina lyonse';

  @override
  String get enterPhone => 'Shopeni nambala ya foni';

  @override
  String get chooseRole => 'Sala umulimo wobe';

  @override
  String get roleSubtitle => 'Mulaishikako Voya shani?';

  @override
  String get rolePassenger => 'Nine uluendo';

  @override
  String get rolePassengerDesc => 'Fwaya no kulema ulendo wa basi';

  @override
  String get roleOperator => 'Nine umwensi wa basi';

  @override
  String get roleOperatorDesc => 'Lalinganya imipanda, amabasi na malandilwa';

  @override
  String get continueButton => 'Iya';

  @override
  String get forgotPasswordTitle => 'Mwaiwala Cinchita';

  @override
  String get forgotPasswordSubtitle => 'Tulamutumila link ya kulemba bushya';

  @override
  String get sendResetLink => 'Tuma Link ya Kulemba';

  @override
  String get backToLogin => 'Bwela ku kuingila';

  @override
  String get resetPassword => 'Lemba Cinchita Bushya';

  @override
  String get newPassword => 'Cinchita cipya';

  @override
  String get confirmPassword => 'Pokelela cinchita';

  @override
  String get passwordsNoMatch => 'Ifinchita tafifwana';

  @override
  String get updatePassword => 'Sungisha Cinchita';

  @override
  String get helloTraveller => 'Mwaiseni, Uluendo 👋';

  @override
  String helloName(String name) {
    return 'Mwaiseni, $name 👋';
  }

  @override
  String get whereGoing => 'Mulaya kwi?';

  @override
  String get from => 'Ukufuma';

  @override
  String get to => 'Ukulaya';

  @override
  String get selectCity => 'Sala icalo';

  @override
  String get searchCity => 'Fwaya icalo...';

  @override
  String get date => 'Lusiku';

  @override
  String get passengers => 'Abalendo';

  @override
  String passengerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count abalendo',
    );
    return '$_temp0';
  }

  @override
  String get searchBuses => 'Fwaya Amabasi';

  @override
  String get popularRoutes => 'Imipanda Itemenwa';

  @override
  String get numberOfPassengers => 'Inomba ya abalendo';

  @override
  String get selectOriginAndDestination => 'Sala uko mufumina no uko mulaya';

  @override
  String get sameOriginDestination => 'Uko mufumina no uko mulaya tafifwana';

  @override
  String get noBusesFound => 'Tapafwanyike amabasi';

  @override
  String get tryDifferentDate => 'Emina lusiku lishingwe pena impanda';

  @override
  String get changeSearch => 'Sengula ukufwaya';

  @override
  String seatsLeft(int count) {
    return '$count imipando yashala';
  }

  @override
  String get soldOut => 'Yaupwa';

  @override
  String get book => 'Lemba';

  @override
  String get full => 'Yakuta';

  @override
  String get selectSeats => 'Sala Imipando';

  @override
  String get seatAvailable => 'Yashala';

  @override
  String get seatSelected => 'Yasalilwa';

  @override
  String get seatTaken => 'Yafyalwa';

  @override
  String get passengerDetails => 'Ifyebo fya Uluendo';

  @override
  String passengerNumber(int number) {
    return 'Uluendo $number';
  }

  @override
  String get paymentMethod => 'Njila ya Kulipa';

  @override
  String get payWithMobileMoney => 'Lipa na Finansa ya Foni';

  @override
  String get payWithCash => 'Lipa na Ndalama';

  @override
  String get mobileNumber => 'Nambala ya foni';

  @override
  String get totalAmount => 'Imfule yonse';

  @override
  String get confirmBooking => 'Pokelela Ukulema';

  @override
  String get bookingConfirmed => 'Ukulema Kwapokelelwa!';

  @override
  String get bookingReference => 'Nambala ya Ukulema';

  @override
  String get downloadTicket => 'Landako Tiket';

  @override
  String get shareTicket => 'Tumila Tiket';

  @override
  String get returnHome => 'Bwela Kumba';

  @override
  String get processingPayment => 'Ukulipa Kulofitwa';

  @override
  String get approvePrompt => 'Pokeleni ukulipa pa foni yenu';

  @override
  String get timeRemaining => 'Inshita yashala';

  @override
  String get paymentSuccessful => 'Ukulipa Kwacitika Bwino';

  @override
  String get paymentFailed => 'Ukulipa Kwafwa';

  @override
  String get tryAgain => 'Emina Nabo';

  @override
  String get myTickets => 'Amatiketi Yandi';

  @override
  String get upcoming => 'Ukufika';

  @override
  String get past => 'Yakafumine';

  @override
  String get cancelled => 'Yafutilapo';

  @override
  String get noUpcomingTrips => 'Tapali maulendo ukufika';

  @override
  String get bookBusToStart => 'Lema basi ukulwisha ulendo';

  @override
  String get searchRoutes => 'Fwaya imipanda';

  @override
  String get noPastTrips => 'Tapali maulendo yakafumine';

  @override
  String get completedTripsHere => 'Maulendo yapwa yalaonekela apa';

  @override
  String get noCancelledBookings => 'Tapali ukulema kwafutilapo';

  @override
  String get yourTicket => 'Itiket Yobe';

  @override
  String get passenger => 'Uluendo';

  @override
  String get seat => 'Impando';

  @override
  String get operator => 'Umwensi';

  @override
  String get departure => 'Ukufuma';

  @override
  String get arrival => 'Ukufika';

  @override
  String get duration => 'Inshita';

  @override
  String get myProfile => 'Ifyebo Fyandi';

  @override
  String get editProfile => 'Sengula Ifyebo';

  @override
  String get saveChanges => 'Sungisha Amasengulusho';

  @override
  String get settings => 'Malinganya';

  @override
  String get language => 'Ulimi';

  @override
  String get notifications => 'Amakonta';

  @override
  String get helpSupport => 'Twa no Pokelela';

  @override
  String get aboutVoya => 'Pa Voya';

  @override
  String get chooseLanguage => 'Sala Ulimi';

  @override
  String get languageSubtitle => 'Sala ulimi uwakufwaya';

  @override
  String get langEnglish => 'English';

  @override
  String get langBemba => 'Ichibemba';

  @override
  String get langNyanja => 'Chinyanja';

  @override
  String get langTonga => 'Chitonga';

  @override
  String get langLozi => 'Silozi';

  @override
  String get getStarted => 'Tampa';

  @override
  String get navSearch => 'Fwaya';

  @override
  String get navTickets => 'Amatiketi';

  @override
  String get navProfile => 'Ifyebo';

  @override
  String get adminPanel => 'Cipinda ca Admin';

  @override
  String get operatorDashboard => 'Cipinda ca Umwensi';

  @override
  String get confirmedStatus => 'Yapokelelwa';

  @override
  String get cancelledStatus => 'Yafutilapo';

  @override
  String get checkedInStatus => 'Yaingililapo';

  @override
  String get pendingStatus => 'Ukuindilila';
}
