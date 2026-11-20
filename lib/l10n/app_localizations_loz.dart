// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Lozi (`loz`).
class AppLocalizationsLoz extends AppLocalizations {
  AppLocalizationsLoz([String locale = 'loz']) : super(locale);

  @override
  String get appName => 'Voya';

  @override
  String get tagline => 'Kubata Basi Mwa Zambia';

  @override
  String get loading => 'Kulindela…';

  @override
  String get retry => 'Leka Hape';

  @override
  String get cancel => 'Zamaisa';

  @override
  String get confirm => 'Lumela';

  @override
  String get save => 'Boloka';

  @override
  String get done => 'Kupelile';

  @override
  String get back => 'Kutaha';

  @override
  String get next => 'Pili';

  @override
  String get close => 'Vala';

  @override
  String get yes => 'Ee';

  @override
  String get no => 'Batili';

  @override
  String get ok => 'Kulilukile';

  @override
  String get error => 'Phoso';

  @override
  String get somethingWentWrong => 'Nto ye ñwi i si ke ya luka';

  @override
  String get noInternet => 'Ha ku na intaneti';

  @override
  String get offlineBanner => 'U si na mulelo — lu bonisa lika za kwañiswa';

  @override
  String get search => 'Bata';

  @override
  String get edit => 'Fetula';

  @override
  String get delete => 'Cisa';

  @override
  String get signOut => 'Zwa';

  @override
  String get signOutConfirm => 'Kana u bata ku zwa?';

  @override
  String get signOutYes => 'Ee, Zwa';

  @override
  String get active => 'Ya kusebeza';

  @override
  String get inactive => 'Ya kuima';

  @override
  String get welcomeBack => 'Muamuhelwa';

  @override
  String get signInSubtitle => 'Kena ku zwelapili ni musipili wahao';

  @override
  String get emailAddress => 'Kopi ya imelo';

  @override
  String get password => 'Puo ya siphiri';

  @override
  String get forgotPassword => 'U libezi puo ya siphiri?';

  @override
  String get signIn => 'Kena';

  @override
  String get noAccount => 'Ha u na akawunti?';

  @override
  String get signUp => 'Ñola';

  @override
  String get enterEmail => 'Ñola kopi ya imelo';

  @override
  String get enterPassword => 'Ñola puo ya siphiri';

  @override
  String get createAccount => 'Ezeza Akawunti';

  @override
  String get fullName => 'Libizo lahao kaufela';

  @override
  String get phoneNumber => 'Nomoro ya foni';

  @override
  String get alreadyHaveAccount => 'U se u na ni akawunti?';

  @override
  String get enterFullName => 'Ñola libizo lahao kaufela';

  @override
  String get enterPhone => 'Ñola nomoro ya foni';

  @override
  String get chooseRole => 'Keta musebezi wahao';

  @override
  String get roleSubtitle => 'U ka sebezanga Voya cwañi?';

  @override
  String get rolePassenger => 'Ki na musipili';

  @override
  String get rolePassengerDesc => 'Bata ni ku ñola musipili wa basi';

  @override
  String get roleOperator => 'Ki na muyendelezi wa basi';

  @override
  String get roleOperatorDesc => 'Laula linzila, libasi ni linako';

  @override
  String get continueButton => 'Pili';

  @override
  String get forgotPasswordTitle => 'U Libezi Puo ya Siphiri';

  @override
  String get forgotPasswordSubtitle => 'Lu ka ku romela link ya ku fetula';

  @override
  String get sendResetLink => 'Roma Link ya ku Fetula';

  @override
  String get backToLogin => 'Kutaha ku kena';

  @override
  String get resetPassword => 'Fetula Puo ya Siphiri';

  @override
  String get newPassword => 'Puo ya siphiri ye nca';

  @override
  String get confirmPassword => 'Tiisa puo ya siphiri';

  @override
  String get passwordsNoMatch => 'Lipuo za siphiri ha li lumelelani';

  @override
  String get updatePassword => 'Lukulusa Puo ya Siphiri';

  @override
  String get helloTraveller => 'Lumela, Musipili 👋';

  @override
  String helloName(String name) {
    return 'Lumela, $name 👋';
  }

  @override
  String get whereGoing => 'Muyaya kai?';

  @override
  String get from => 'Kuzwa';

  @override
  String get to => 'Kuya';

  @override
  String get selectCity => 'Keta muleneñi';

  @override
  String get searchCity => 'Bata muleneñi...';

  @override
  String get date => 'Sunda';

  @override
  String get passengers => 'Basipili';

  @override
  String passengerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'basipili $count',
    );
    return '$_temp0';
  }

  @override
  String get searchBuses => 'Bata Libasi';

  @override
  String get popularRoutes => 'Linzila Za Ratwa';

  @override
  String get numberOfPassengers => 'Palo ya basipili';

  @override
  String get selectOriginAndDestination => 'Keta mwakuzwela ni mwakuyela';

  @override
  String get sameOriginDestination => 'Mwakuzwela ni mwakuyela ha ku swani';

  @override
  String get noBusesFound => 'Libasi ha li si ka fumaneha';

  @override
  String get tryDifferentDate => 'Leka sunda ye ñwi kamba nzila ye ñwi';

  @override
  String get changeSearch => 'Fetula kubata';

  @override
  String seatsLeft(int count) {
    return 'Situlo $count si ñwi';
  }

  @override
  String get soldOut => 'Li felile';

  @override
  String get book => 'Ñola';

  @override
  String get full => 'Li tezi';

  @override
  String get selectSeats => 'Keta Litulo';

  @override
  String get seatAvailable => 'Li teñi';

  @override
  String get seatSelected => 'Li ketilwe';

  @override
  String get seatTaken => 'Li ngiwile';

  @override
  String get passengerDetails => 'Buñata bwa Musipili';

  @override
  String passengerNumber(int number) {
    return 'Musipili $number';
  }

  @override
  String get paymentMethod => 'Nzila ya Kulifa';

  @override
  String get payWithMobileMoney => 'Lifa ka Masheleñi a Foni';

  @override
  String get payWithCash => 'Lifa ka Masheleñi';

  @override
  String get mobileNumber => 'Nomoro ya foni';

  @override
  String get totalAmount => 'Masheleñi kaufela';

  @override
  String get confirmBooking => 'Tiisa Kuñola';

  @override
  String get bookingConfirmed => 'Kuñola Ku Tiisizwe!';

  @override
  String get bookingReference => 'Nomoro ya Kuñola';

  @override
  String get downloadTicket => 'Inula Tikiti';

  @override
  String get shareTicket => 'Abelana Tikiti';

  @override
  String get returnHome => 'Kutaha Kwa Ndu';

  @override
  String get processingPayment => 'Kulifa Ku Eziwa';

  @override
  String get approvePrompt => 'Amuhela kulifa kwa foni yahao';

  @override
  String get timeRemaining => 'Nako ye ñwi';

  @override
  String get paymentSuccessful => 'Kulifa Ku Sindile';

  @override
  String get paymentFailed => 'Kulifa Ha Ku Sindile';

  @override
  String get tryAgain => 'Leka Hape';

  @override
  String get myTickets => 'Litikiti Za Ka';

  @override
  String get upcoming => 'Za ku Taha';

  @override
  String get past => 'Za ku Fela';

  @override
  String get cancelled => 'Za Cisiwa';

  @override
  String get noUpcomingTrips => 'Ha ku na misipili ya ku taha';

  @override
  String get bookBusToStart => 'Ñola basi ku kalisa musipili';

  @override
  String get searchRoutes => 'Bata linzila';

  @override
  String get noPastTrips => 'Ha ku na misipili ya ku fela';

  @override
  String get completedTripsHere => 'Misipili ye felile i ka boniswa kwano';

  @override
  String get noCancelledBookings => 'Ha ku na kuñola ko ku cisiwa';

  @override
  String get yourTicket => 'Tikiti Yahao';

  @override
  String get passenger => 'Musipili';

  @override
  String get seat => 'Situlo';

  @override
  String get operator => 'Muyendelezi';

  @override
  String get departure => 'Kuzwa';

  @override
  String get arrival => 'Kufita';

  @override
  String get duration => 'Nako';

  @override
  String get myProfile => 'Bupaizi Bwa Ka';

  @override
  String get editProfile => 'Fetula Bupaizi';

  @override
  String get saveChanges => 'Boloka Ze Fetuliwa';

  @override
  String get settings => 'Liketulo';

  @override
  String get language => 'Puo';

  @override
  String get notifications => 'Liñando';

  @override
  String get helpSupport => 'Thuso';

  @override
  String get aboutVoya => 'Ka za Voya';

  @override
  String get chooseLanguage => 'Keta Puo';

  @override
  String get languageSubtitle => 'Keta puo ye u rata';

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
  String get getStarted => 'Kalisa';

  @override
  String get navSearch => 'Bata';

  @override
  String get navTickets => 'Litikiti';

  @override
  String get navProfile => 'Bupaizi';

  @override
  String get adminPanel => 'Sikwata sa Admin';

  @override
  String get operatorDashboard => 'Sikwata sa Muyendelezi';

  @override
  String get confirmedStatus => 'Ya Tiiswa';

  @override
  String get cancelledStatus => 'Ya Ciswa';

  @override
  String get checkedInStatus => 'Ya Keniswa';

  @override
  String get pendingStatus => 'Ya Lindela';
}
