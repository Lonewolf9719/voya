// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Tonga (`toi`).
class AppLocalizationsToi extends AppLocalizations {
  AppLocalizationsToi([String locale = 'toi']) : super(locale);

  @override
  String get appName => 'Voya';

  @override
  String get tagline => 'Kusala Basi mwa Zambia';

  @override
  String get loading => 'Kulindila…';

  @override
  String get retry => 'Amba Nganwe';

  @override
  String get cancel => 'Siya';

  @override
  String get confirm => 'Amila';

  @override
  String get save => 'Sunga';

  @override
  String get done => 'Yapedwa';

  @override
  String get back => 'Bwezyela';

  @override
  String get next => 'Pita';

  @override
  String get close => 'Vala';

  @override
  String get yes => 'Ee';

  @override
  String get no => 'Nko';

  @override
  String get ok => 'Kulibwana';

  @override
  String get error => 'Cuuso';

  @override
  String get somethingWentWrong => 'Cakwe cakaipa';

  @override
  String get noInternet => 'Takuli intaneti';

  @override
  String get offlineBanner => 'Muli offline — tulasandula leza lyakabikkilwa';

  @override
  String get search => 'Langa';

  @override
  String get edit => 'Sinthanya';

  @override
  String get delete => 'Sumpula';

  @override
  String get signOut => 'Buma';

  @override
  String get signOutConfirm => 'Mufuna kubuma nganwe?';

  @override
  String get signOutYes => 'Ee, Buma';

  @override
  String get active => 'Yakusebenza';

  @override
  String get inactive => 'Yaimana';

  @override
  String get welcomeBack => 'Mwabuka';

  @override
  String get signInSubtitle => 'Ingila kuti upitilize ulendo wako';

  @override
  String get emailAddress => 'Adiresi ya imelo';

  @override
  String get password => 'Sichitazyo';

  @override
  String get forgotPassword => 'Mwakaliyaizya sichitazyo?';

  @override
  String get signIn => 'Ingila';

  @override
  String get noAccount => 'Takuli akawunti?';

  @override
  String get signUp => 'Lemba';

  @override
  String get enterEmail => 'Ingizya adiresi ya imelo';

  @override
  String get enterPassword => 'Ingizya sichitazyo';

  @override
  String get createAccount => 'Bumba Akawunti';

  @override
  String get fullName => 'Zina lyako lyoonse';

  @override
  String get phoneNumber => 'Nambala ya foni';

  @override
  String get alreadyHaveAccount => 'Muli akawunti kale?';

  @override
  String get enterFullName => 'Ingizya zina lyako lyoonse';

  @override
  String get enterPhone => 'Ingizya nambala ya foni';

  @override
  String get chooseRole => 'Sala mulimo wako';

  @override
  String get roleSubtitle => 'Ulagwisha Voya buti?';

  @override
  String get rolePassenger => 'Ndime musisi';

  @override
  String get rolePassengerDesc => 'Langa no kulemba ulendo wa basi';

  @override
  String get roleOperator => 'Ndime mulangi wa basi';

  @override
  String get roleOperatorDesc => 'Lalinganya nzila, mabasi amulalila';

  @override
  String get continueButton => 'Pita';

  @override
  String get forgotPasswordTitle => 'Kaliyaizya Sichitazyo';

  @override
  String get forgotPasswordSubtitle => 'Tulakutumina link yakusinthanya';

  @override
  String get sendResetLink => 'Tuma Link Yakusinthanya';

  @override
  String get backToLogin => 'Bwezyela kuingila';

  @override
  String get resetPassword => 'Sinthanya Sichitazyo';

  @override
  String get newPassword => 'Sichitazyo cipya';

  @override
  String get confirmPassword => 'Amila sichitazyo';

  @override
  String get passwordsNoMatch => 'Izichitazyo tazifwani';

  @override
  String get updatePassword => 'Lulusamya Sichitazyo';

  @override
  String get helloTraveller => 'Mwabuka, Musisi 👋';

  @override
  String helloName(String name) {
    return 'Mwabuka, $name 👋';
  }

  @override
  String get whereGoing => 'Muya kuli?';

  @override
  String get from => 'Kuzwa';

  @override
  String get to => 'Kuya';

  @override
  String get selectCity => 'Sala musyobo';

  @override
  String get searchCity => 'Langa musyobo...';

  @override
  String get date => 'Buzuba';

  @override
  String get passengers => 'Basisi';

  @override
  String passengerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'basisi $count',
    );
    return '$_temp0';
  }

  @override
  String get searchBuses => 'Langa Mabasi';

  @override
  String get popularRoutes => 'Nzila Zyakondwa';

  @override
  String get numberOfPassengers => 'Nambala ya basisi';

  @override
  String get selectOriginAndDestination => 'Sala kuzwa amboo kuya';

  @override
  String get sameOriginDestination => 'Kuzwa amboo kuya takulingani';

  @override
  String get noBusesFound => 'Mabasi taayakapezigwa';

  @override
  String get tryDifferentDate => 'Amba buzuba bwimbi pena nzila imbi';

  @override
  String get changeSearch => 'Sinthanya kulanga';

  @override
  String seatsLeft(int count) {
    return 'Izitulo $count ziyo';
  }

  @override
  String get soldOut => 'Yapela';

  @override
  String get book => 'Lemba';

  @override
  String get full => 'Yadzala';

  @override
  String get selectSeats => 'Sala Izitulo';

  @override
  String get seatAvailable => 'Yalipo';

  @override
  String get seatSelected => 'Yasalilwa';

  @override
  String get seatTaken => 'Yagwilwa';

  @override
  String get passengerDetails => 'Bupaizi bwa Musisi';

  @override
  String passengerNumber(int number) {
    return 'Musisi $number';
  }

  @override
  String get paymentMethod => 'Nzila Yakubbalansya';

  @override
  String get payWithMobileMoney => 'Bbalansya na Ndalama za Foni';

  @override
  String get payWithCash => 'Bbalansya na Ndalama';

  @override
  String get mobileNumber => 'Nambala ya foni';

  @override
  String get totalAmount => 'Ndalama zyoonse';

  @override
  String get confirmBooking => 'Amila Kulemba';

  @override
  String get bookingConfirmed => 'Kulemba Kwaamiliwa!';

  @override
  String get bookingReference => 'Nambala ya Kulemba';

  @override
  String get downloadTicket => 'Inula Tikiti';

  @override
  String get shareTicket => 'Avwana Tikiti';

  @override
  String get returnHome => 'Bwezyela Kumba';

  @override
  String get processingPayment => 'Kubbalansya Kuyenda';

  @override
  String get approvePrompt => 'Amila kubbalansya kufoni yako';

  @override
  String get timeRemaining => 'Ciindi ciyoyo';

  @override
  String get paymentSuccessful => 'Kubbalansya Kupona';

  @override
  String get paymentFailed => 'Kubbalansya Kayobwede';

  @override
  String get tryAgain => 'Amba Nganwe';

  @override
  String get myTickets => 'Matikiti Aangu';

  @override
  String get upcoming => 'Aayo Kubwela';

  @override
  String get past => 'Aayo Kupita';

  @override
  String get cancelled => 'Aasiyigwa';

  @override
  String get noUpcomingTrips => 'Takuli maulendo aayo kubwela';

  @override
  String get bookBusToStart => 'Lemba basi kusampa ulendo';

  @override
  String get searchRoutes => 'Langa nzila';

  @override
  String get noPastTrips => 'Takuli maulendo aayo kupita';

  @override
  String get completedTripsHere => 'Maulendo aamalilizya aalaabonwa aawa';

  @override
  String get noCancelledBookings => 'Takuli kulemba kwasiyigwa';

  @override
  String get yourTicket => 'Tikiti Yako';

  @override
  String get passenger => 'Musisi';

  @override
  String get seat => 'Citulo';

  @override
  String get operator => 'Mulangi';

  @override
  String get departure => 'Kuzwa';

  @override
  String get arrival => 'Kufika';

  @override
  String get duration => 'Ciindi';

  @override
  String get myProfile => 'Bupaizi Bwangu';

  @override
  String get editProfile => 'Sinthanya Bupaizi';

  @override
  String get saveChanges => 'Sunga Izisinthyo';

  @override
  String get settings => 'Izingangumina';

  @override
  String get language => 'Lulimi';

  @override
  String get notifications => 'Izilalilo';

  @override
  String get helpSupport => 'Tondezyo';

  @override
  String get aboutVoya => 'Ka Voya';

  @override
  String get chooseLanguage => 'Sala Lulimi';

  @override
  String get languageSubtitle => 'Sala lulimi ulwofuna';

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
  String get getStarted => 'Tanga';

  @override
  String get navSearch => 'Langa';

  @override
  String get navTickets => 'Matikiti';

  @override
  String get navProfile => 'Bupaizi';

  @override
  String get adminPanel => 'Cikwati ca Admin';

  @override
  String get operatorDashboard => 'Cikwati ca Mulangi';

  @override
  String get confirmedStatus => 'Yaamiliwa';

  @override
  String get cancelledStatus => 'Yasiyigwa';

  @override
  String get checkedInStatus => 'Yaingilwa';

  @override
  String get pendingStatus => 'Yalindila';
}
