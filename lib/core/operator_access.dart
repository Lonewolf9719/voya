import 'constants.dart';

/// Profile row for operator tools. Conductors board passengers and never
/// see the company dashboard or the "become an operator" signup.
enum ProfileOperatorLink { dashboard, scanTickets, becomeOperator }

ProfileOperatorLink profileOperatorLink({
  required String role,
  required bool linkedToOperator,
}) {
  if (role == AppConstants.roleConductor) {
    return ProfileOperatorLink.scanTickets;
  }
  if (role == AppConstants.roleOperator || linkedToOperator) {
    return ProfileOperatorLink.dashboard;
  }
  return ProfileOperatorLink.becomeOperator;
}

String profileOperatorPath(ProfileOperatorLink link) {
  switch (link) {
    case ProfileOperatorLink.dashboard:
      return '/operator';
    case ProfileOperatorLink.scanTickets:
      return '/operator/scan';
    case ProfileOperatorLink.becomeOperator:
      return '/operator/onboarding';
  }
}

/// Redirect for `/operator` routes, or null when the location is allowed.
///
/// Conductors may open the scanner only. Operators and admins keep the
/// dashboard and the scanner. Passengers may open onboarding to register.
String? redirectForOperatorRoute({
  required String? role,
  required String location,
}) {
  if (!location.startsWith('/operator')) return null;

  if (role == AppConstants.roleConductor) {
    if (location == '/operator/scan' ||
        location.startsWith('/operator/scan/')) {
      return null;
    }
    return '/operator/scan';
  }

  if (location == '/operator/onboarding') return null;
  if (role == AppConstants.roleOperator || role == AppConstants.roleAdmin) {
    return null;
  }
  return '/';
}
