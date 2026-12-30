import 'package:flutter_test/flutter_test.dart';
import 'package:voya/core/constants.dart';
import 'package:voya/core/operator_access.dart';

void main() {
  group('redirectForOperatorRoute', () {
    test('conductors are sent from the dashboard to the scanner', () {
      expect(
        redirectForOperatorRoute(
          role: AppConstants.roleConductor,
          location: '/operator',
        ),
        '/operator/scan',
      );
    });

    test('conductors keep the scanner and lose onboarding', () {
      expect(
        redirectForOperatorRoute(
          role: AppConstants.roleConductor,
          location: '/operator/scan',
        ),
        isNull,
      );
      expect(
        redirectForOperatorRoute(
          role: AppConstants.roleConductor,
          location: '/operator/onboarding',
        ),
        '/operator/scan',
      );
    });

    test('operators and admins keep the dashboard and the scanner', () {
      for (final role in [AppConstants.roleOperator, AppConstants.roleAdmin]) {
        expect(
          redirectForOperatorRoute(role: role, location: '/operator'),
          isNull,
        );
        expect(
          redirectForOperatorRoute(role: role, location: '/operator/scan'),
          isNull,
        );
      }
    });

    test('passengers can open onboarding and nothing else', () {
      expect(
        redirectForOperatorRoute(
          role: AppConstants.rolePassenger,
          location: '/operator/onboarding',
        ),
        isNull,
      );
      expect(
        redirectForOperatorRoute(
          role: AppConstants.rolePassenger,
          location: '/operator',
        ),
        '/',
      );
      expect(
        redirectForOperatorRoute(
          role: AppConstants.rolePassenger,
          location: '/operator/scan',
        ),
        '/',
      );
    });

    test('routes outside the operator area are left alone', () {
      expect(
        redirectForOperatorRoute(
          role: AppConstants.roleConductor,
          location: '/profile',
        ),
        isNull,
      );
    });
  });

  group('profileOperatorLink', () {
    test('a conductor linked to a company scans tickets', () {
      expect(
        profileOperatorLink(
          role: AppConstants.roleConductor,
          linkedToOperator: true,
        ),
        ProfileOperatorLink.scanTickets,
      );
      expect(
        profileOperatorPath(ProfileOperatorLink.scanTickets),
        '/operator/scan',
      );
    });

    test('operators and linked companies open the dashboard', () {
      expect(
        profileOperatorLink(
          role: AppConstants.roleOperator,
          linkedToOperator: false,
        ),
        ProfileOperatorLink.dashboard,
      );
      expect(
        profileOperatorLink(
          role: AppConstants.roleAdmin,
          linkedToOperator: true,
        ),
        ProfileOperatorLink.dashboard,
      );
      expect(
        profileOperatorPath(ProfileOperatorLink.dashboard),
        '/operator',
      );
    });

    test('passengers are offered operator signup', () {
      expect(
        profileOperatorLink(
          role: AppConstants.rolePassenger,
          linkedToOperator: false,
        ),
        ProfileOperatorLink.becomeOperator,
      );
      expect(
        profileOperatorPath(ProfileOperatorLink.becomeOperator),
        '/operator/onboarding',
      );
    });
  });
}
