// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Nyanja Chewa Chichewa (`ny`).
class AppLocalizationsNy extends AppLocalizations {
  AppLocalizationsNy([String locale = 'ny']) : super(locale);

  @override
  String get appName => 'Voya';

  @override
  String get tagline => 'Kusaka Basi Mwanzeru mu Zambia';

  @override
  String get loading => 'Kukonzekera…';

  @override
  String get retry => 'Yesaninso';

  @override
  String get cancel => 'Leka';

  @override
  String get confirm => 'Tsimikiza';

  @override
  String get save => 'Sunga';

  @override
  String get done => 'Tatha';

  @override
  String get back => 'Bwererani';

  @override
  String get next => 'Pita';

  @override
  String get close => 'Tseka';

  @override
  String get yes => 'Inde';

  @override
  String get no => 'Ayi';

  @override
  String get ok => 'Chabwino';

  @override
  String get error => 'Cholakwika';

  @override
  String get somethingWentWrong => 'Chinachake chinalakwa';

  @override
  String get noInternet => 'Palibe intaneti';

  @override
  String get offlineBanner => 'Ndinu offline — tikusonyeza deta yosungidwa';

  @override
  String get search => 'Fufuta';

  @override
  String get edit => 'Sinthani';

  @override
  String get delete => 'Chotsani';

  @override
  String get signOut => 'Tulukani';

  @override
  String get signOutConfirm => 'Mukufuna kutuluka bwino?';

  @override
  String get signOutYes => 'Inde, Tulukani';

  @override
  String get active => 'Ikugwira';

  @override
  String get inactive => 'Siikugwira';

  @override
  String get welcomeBack => 'Tawanizani';

  @override
  String get signInSubtitle => 'Lowani kuti mupitirize ulendo wanu';

  @override
  String get emailAddress => 'Adilesi ya imelo';

  @override
  String get password => 'Mawu achinsinsi';

  @override
  String get forgotPassword => 'Mwayiwala mawu achinsinsi?';

  @override
  String get signIn => 'Lowani';

  @override
  String get noAccount => 'Mulibe akawunti?';

  @override
  String get signUp => 'Lembani';

  @override
  String get enterEmail => 'Lowetsani adilesi ya imelo';

  @override
  String get enterPassword => 'Lowetsani mawu achinsinsi';

  @override
  String get createAccount => 'Pangani Akawunti';

  @override
  String get fullName => 'Dzina lanu lonse';

  @override
  String get phoneNumber => 'Nambala ya foni';

  @override
  String get alreadyHaveAccount => 'Muli ndi akawunti kale?';

  @override
  String get enterFullName => 'Lowetsani dzina lanu lonse';

  @override
  String get enterPhone => 'Lowetsani nambala ya foni';

  @override
  String get chooseRole => 'Sankhani udindo wanu';

  @override
  String get roleSubtitle => 'Mugwiritse ntchito Voya bwanji?';

  @override
  String get rolePassenger => 'Ndine wopita ulendo';

  @override
  String get rolePassengerDesc => 'Sakani ndikubukira ulendo wa basi';

  @override
  String get roleOperator => 'Ndine woyendetsa basi';

  @override
  String get roleOperatorDesc => 'Samalani njira, mabasi ndi nthawi';

  @override
  String get continueButton => 'Pita';

  @override
  String get forgotPasswordTitle => 'Yiwala Mawu Achinsinsi';

  @override
  String get forgotPasswordSubtitle => 'Tidzakutumizira link yosinthira';

  @override
  String get sendResetLink => 'Tumizani Link Yosinthira';

  @override
  String get backToLogin => 'Bwererani kulowa';

  @override
  String get resetPassword => 'Sinthani Mawu Achinsinsi';

  @override
  String get newPassword => 'Mawu achinsinsi atsopano';

  @override
  String get confirmPassword => 'Tsimikizani mawu achinsinsi';

  @override
  String get passwordsNoMatch => 'Mawu achinsinsi sizifanana';

  @override
  String get updatePassword => 'Yenjezetsa Mawu Achinsinsi';

  @override
  String get helloTraveller => 'Moni, Mwina Ulendo 👋';

  @override
  String helloName(String name) {
    return 'Moni, $name 👋';
  }

  @override
  String get whereGoing => 'Mukupita kuti?';

  @override
  String get from => 'Kuchokera';

  @override
  String get to => 'Kupita ku';

  @override
  String get selectCity => 'Sankhani mzinda';

  @override
  String get searchCity => 'Sakani mzinda...';

  @override
  String get date => 'Tsiku';

  @override
  String get passengers => 'Anthu oyenda';

  @override
  String passengerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'anthu $count oyenda',
      one: 'munthu 1 woyenda',
    );
    return '$_temp0';
  }

  @override
  String get searchBuses => 'Sakani Mabasi';

  @override
  String get popularRoutes => 'Njira Zodabwitsa';

  @override
  String get numberOfPassengers => 'Chiwerengero cha anthu oyenda';

  @override
  String get selectOriginAndDestination =>
      'Sankhani malo ochokera ndi malo okhalira';

  @override
  String get sameOriginDestination =>
      'Malo ochokera ndi malo okhalira siyenera kufanana';

  @override
  String get noBusesFound => 'Mabasi sapezeka';

  @override
  String get tryDifferentDate => 'Yesani tsiku lina kapena njira ina';

  @override
  String get changeSearch => 'Sinthani kusaka';

  @override
  String seatsLeft(int count) {
    return 'malo $count asala';
  }

  @override
  String get soldOut => 'Atha';

  @override
  String get book => 'Bukira';

  @override
  String get full => 'Wadzala';

  @override
  String get selectSeats => 'Sankhani Malo';

  @override
  String get seatAvailable => 'Palikopo';

  @override
  String get seatSelected => 'Pasankhidwa';

  @override
  String get seatTaken => 'Pagwiritsidwa';

  @override
  String get passengerDetails => 'Zambiri za Woyenda';

  @override
  String passengerNumber(int number) {
    return 'Woyenda $number';
  }

  @override
  String get paymentMethod => 'Njira Yolipira';

  @override
  String get payWithMobileMoney => 'Lipani ndi Ndalama za Foni';

  @override
  String get payWithCash => 'Lipani ndi Ndalama Zenizeni';

  @override
  String get mobileNumber => 'Nambala ya foni';

  @override
  String get totalAmount => 'Ndalama zonse';

  @override
  String get confirmBooking => 'Tsimikizani Kubukira';

  @override
  String get bookingConfirmed => 'Kubukira Kutsimikiziwa!';

  @override
  String get bookingReference => 'Nambala ya Kubukira';

  @override
  String get downloadTicket => 'Tsitsani Tikiti';

  @override
  String get shareTicket => 'Thandizani Tikiti';

  @override
  String get returnHome => 'Bwererani Kwanu';

  @override
  String get processingPayment => 'Kulipirira Kukuyenda';

  @override
  String get approvePrompt => 'Lowetsani kulipirira pa foni yanu';

  @override
  String get timeRemaining => 'Nthawi yotsala';

  @override
  String get paymentSuccessful => 'Kulipirira Kupambana';

  @override
  String get paymentFailed => 'Kulipirira Kulephera';

  @override
  String get tryAgain => 'Yesaninso';

  @override
  String get myTickets => 'Matikiti Anga';

  @override
  String get upcoming => 'Akubwera';

  @override
  String get past => 'Akupita';

  @override
  String get cancelled => 'Achotsedwa';

  @override
  String get noUpcomingTrips => 'Palibe maulendo akubwera';

  @override
  String get bookBusToStart => 'Bukira basi kuti muyambe ulendo';

  @override
  String get searchRoutes => 'Sakani njira';

  @override
  String get noPastTrips => 'Palibe maulendo akupita';

  @override
  String get completedTripsHere => 'Maulendo othelera adzaonekera apa';

  @override
  String get noCancelledBookings => 'Palibe kubukira kochotsedwa';

  @override
  String get yourTicket => 'Tikiti Yanu';

  @override
  String get passenger => 'Woyenda';

  @override
  String get seat => 'Malo';

  @override
  String get operator => 'Woyendetsa';

  @override
  String get departure => 'Kutuluka';

  @override
  String get arrival => 'Kufika';

  @override
  String get duration => 'Nthawi';

  @override
  String get myProfile => 'Mbiri Yanga';

  @override
  String get editProfile => 'Sinthani Mbiri';

  @override
  String get saveChanges => 'Sungani Zosintha';

  @override
  String get settings => 'Zokhazikika';

  @override
  String get language => 'Chilankhulo';

  @override
  String get notifications => 'Zindikirani';

  @override
  String get helpSupport => 'Thandizo';

  @override
  String get aboutVoya => 'Za Voya';

  @override
  String get chooseLanguage => 'Sankhani Chilankhulo';

  @override
  String get languageSubtitle => 'Sankhani chilankhulo chokufunani';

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
  String get getStarted => 'Yambani';

  @override
  String get navSearch => 'Sakani';

  @override
  String get navTickets => 'Matikiti';

  @override
  String get navProfile => 'Mbiri';

  @override
  String get adminPanel => 'Chipinda cha Admin';

  @override
  String get operatorDashboard => 'Chipinda cha Woyendetsa';

  @override
  String get confirmedStatus => 'Yatsimikiziwa';

  @override
  String get cancelledStatus => 'Yachotsedwa';

  @override
  String get checkedInStatus => 'Yalowedwa';

  @override
  String get pendingStatus => 'Ikudikira';
}
