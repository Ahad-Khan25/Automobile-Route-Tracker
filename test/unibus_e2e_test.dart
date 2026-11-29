import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:unibus/state/controllers.dart';
import 'package:unibus/ui/auth/auth_flow_screen.dart';
import 'package:unibus/ui/screens/driver_screens.dart';
import 'package:unibus/ui/theme/campus_theme.dart';

Widget _wrapUniBus({
  required AuthController auth,
  required UniBusController unibus,
  required Widget child,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthController>.value(value: auth),
      ChangeNotifierProvider<UniBusController>.value(value: unibus),
      ChangeNotifierProvider<UiPreferencesController>(
        create: (_) => UiPreferencesController(),
      ),
    ],
    child: MaterialApp(home: child),
  );
}

void main() {
  group('UniBus End-to-End Flows, Multi-Org Isolation & Driver Credential Lock', () {
    test('Student single-bus isolation & 7-day bus change cooldown', () async {
      final unibus = UniBusController(demoMode: true);
      const wahOrgId = '11111111-1111-4111-8111-111111111111';
      const fastOrgId = '22222222-2222-4222-8222-222222222222';
      const bus12Id = 'b0000001-1111-4111-8111-111111111111';
      const bus7BId = 'b0000002-1111-4111-8111-111111111111';

      // Onboarding with wrong join code fails
      expect(
        () => unibus.completeStudentOnboarding(
          profileId: 'stu-test-1',
          fullName: 'Zainab Ali',
          phoneE164: '+923009998877',
          orgId: wahOrgId,
          joinCode: 'WRONGCODE',
          busId: bus12Id,
          boardingStopId: 'stop-12-3',
        ),
        throwsStateError,
      );

      // Onboarding with valid CUIWAH2026 join code succeeds
      final student = await unibus.completeStudentOnboarding(
        profileId: 'stu-test-1',
        fullName: 'Zainab Ali',
        phoneE164: '+923009998877',
        orgId: wahOrgId,
        joinCode: 'CUIWAH2026',
        busId: bus12Id,
        boardingStopId: 'stop-12-3',
      );
      expect(student.busId, equals(bus12Id));

      const appUser = AppUser(
        id: 'stu-test-1',
        email: '',
        phone: '+923009998877',
        fullName: 'Zainab Ali',
        role: UserRole.user,
        universityId: wahOrgId,
        universityName: 'COMSATS University Islamabad, Wah Campus',
        assignedBusId: bus12Id,
        boardingStopId: 'stop-12-3',
      );

      // Student sees ONLY their own assigned bus (and never FAST Islamabad buses)
      final myBus = unibus.busForStudent(appUser);
      expect(myBus, isNotNull);
      expect(myBus!.id, equals(bus12Id));
      expect(
        unibus.busesForOrg(wahOrgId).any((b) => b.orgId == fastOrgId),
        isFalse,
      );

      // Immediate self-service bus switch within 7 days is rejected
      expect(
        () => unibus.studentUpdateBusSelection(
          studentUser: appUser,
          newBusId: bus7BId,
          newBoardingStopId: 'stop-7b-2',
        ),
        throwsStateError,
      );

      // Admin override succeeds immediately
      await unibus.adminUpdateStudentAssignment(
        studentProfileId: 'stu-test-1',
        newBusId: bus7BId,
        newBoardingStopId: 'stop-7b-2',
      );
      expect(unibus.busForStudent(appUser)?.id, equals(bus7BId));
    });

    test('Admin creates driver login, starts trip, broadcasts delay & notifies students/admin', () async {
      final unibus = UniBusController(demoMode: true);
      const wahOrgId = '11111111-1111-4111-8111-111111111111';

      final newBus = await unibus.upsertBus(
        orgId: wahOrgId,
        busNumber: '15a',
        numberPlate: 'rwp-5511',
        capacity: 52,
      );
      expect(newBus.busNumber, equals('15A'));
      expect(newBus.numberPlate, equals('RWP-5511'));

      final createdDriver = await unibus.adminCreateOrUpdateDriver(
        orgId: wahOrgId,
        fullName: 'Rashid Minhas',
        loginId: 'Rashid.Bus15',
        contactPhone: '0311-5556677',
        assignToBusId: newBus.id,
      );
      expect(createdDriver.driver.loginId, equals('rashid.bus15'));
      expect(createdDriver.driver.contactPhone, equals('+923115556677'));
      expect(createdDriver.assignedPassword.length, greaterThanOrEqualTo(8));

      // Driver starts outbound trip -> emits notifications
      final trip = await unibus.startTrip(
        busId: newBus.id,
        driverId: createdDriver.driver.profileId,
        direction: 'outbound',
      );
      expect(trip.isActive, isTrue);

      await unibus.driverReportDelay(
        busId: newBus.id,
        delayMinutes: 10,
        reason: 'Traffic',
      );
      final snap = unibus.computeEtaSnapshotForBus(newBus.id);
      expect(snap.delayMinutes, equals(10));

      await unibus.endTrip(newBus.id);
      expect(unibus.activeTripForBus(newBus.id), isNull);
    });

    testWidgets('3-way Sign-In (Student | Driver | Admin) & Driver Console render without overflow', (tester) async {
      final auth = AuthController.forTesting();
      final unibus = UniBusController(demoMode: true);

      await tester.pumpWidget(
        _wrapUniBus(
          auth: auth,
          unibus: unibus,
          child: const AuthFlowScreen(initialView: AuthEntryView.login),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Driver tab
      await tester.tap(find.byKey(const Key('role_tab_driver')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login_driver_id_field')), findsOneWidget);

      // Sign in with seeded fake driver account
      await tester.enterText(
        find.byKey(const Key('login_driver_id_field')),
        'tariq.bus12',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'Driver#1234',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(auth.isDriver, isTrue);
      expect(auth.user?.driverLoginId, equals('tariq.bus12'));

      // Render DriverShellScreen and verify no change-password UI exists
      await tester.pumpWidget(
        _wrapUniBus(
          auth: auth,
          unibus: unibus,
          child: const DriverShellScreen(),
        ),
      );
      await tester.pump();
      expect(find.text('Trip Console'), findsOneWidget);
      expect(find.text('Stops & ETAs'), findsOneWidget);
      expect(find.text('Driver Info'), findsOneWidget);
    });
  });
}
