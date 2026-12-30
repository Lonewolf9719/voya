import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:voya/core/router.dart';

void main() {
  testWidgets(
    'direct /operator/scan does not stack the operator dashboard',
    (tester) async {
      final router = GoRouter(
        initialLocation: '/',
        routes: _stubRoutes(appRoutes),
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      router.go('/operator/scan');
      await tester.pumpAndSettle();
      expect(find.text('/operator/scan'), findsOneWidget);
      expect(find.text('/operator', skipOffstage: false), findsNothing);

      if (router.canPop()) {
        router.pop();
        await tester.pumpAndSettle();
      }
      expect(find.text('/operator'), findsNothing);

      router.go('/operator');
      await tester.pumpAndSettle();
      expect(find.text('/operator'), findsOneWidget);

      router.push('/operator/scan');
      await tester.pumpAndSettle();
      expect(find.text('/operator/scan'), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('/operator'), findsOneWidget);
      expect(find.text('/operator/scan'), findsNothing);
    },
  );

  testWidgets(
    'direct /operator/onboarding does not stack the operator dashboard',
    (tester) async {
      final router = GoRouter(
        initialLocation: '/',
        routes: _stubRoutes(appRoutes),
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();

      router.go('/operator/onboarding');
      await tester.pumpAndSettle();
      expect(find.text('/operator/onboarding'), findsOneWidget);
      expect(find.text('/operator', skipOffstage: false), findsNothing);

      if (router.canPop()) {
        router.pop();
        await tester.pumpAndSettle();
      }
      expect(find.text('/operator'), findsNothing);

      router.go('/operator');
      await tester.pumpAndSettle();
      expect(find.text('/operator'), findsOneWidget);

      router.push('/operator/onboarding');
      await tester.pumpAndSettle();
      expect(find.text('/operator/onboarding'), findsOneWidget);

      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('/operator'), findsOneWidget);
      expect(find.text('/operator/onboarding'), findsNothing);

      router.go('/operator/onboarding');
      await tester.pumpAndSettle();
      router.go('/operator');
      await tester.pumpAndSettle();
      expect(find.text('/operator'), findsOneWidget);
      expect(find.text('/operator/onboarding'), findsNothing);
    },
  );
}

List<RouteBase> _stubRoutes(List<RouteBase> routes) {
  return [for (final route in routes) _stubRoute(route)];
}

RouteBase _stubRoute(RouteBase route) {
  if (route is GoRoute) {
    return GoRoute(
      path: route.path,
      routes: _stubRoutes(route.routes),
      builder: (context, state) => Scaffold(body: Text(state.matchedLocation)),
    );
  }
  if (route is StatefulShellRoute) {
    return StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) => navigationShell,
      branches: [
        for (final branch in route.branches)
          StatefulShellBranch(routes: _stubRoutes(branch.routes)),
      ],
    );
  }
  throw UnsupportedError('Unhandled route ${route.runtimeType}');
}
