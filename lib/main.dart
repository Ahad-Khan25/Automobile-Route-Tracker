import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config.dart';
import 'state/controllers.dart';
import 'ui/app_root.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // ignore: deprecated_member_use
    await Supabase.initialize(
      url: kSupabaseUrl,
      // ignore: deprecated_member_use
      anonKey: kSupabaseAnonKey,
    );
  } catch (e) {
    debugPrint('Supabase initialization warning (offline fallback active): $e');
  }

  runApp(const CampusNavigatorBootstrap());
}

/// Root provider wiring for Campus Navigator.
/// Keeps [main.dart] strictly focused on initializing Supabase + providers and running [AppRoot].
class CampusNavigatorBootstrap extends StatefulWidget {
  const CampusNavigatorBootstrap({super.key});

  @override
  State<CampusNavigatorBootstrap> createState() =>
      _CampusNavigatorBootstrapState();
}

class _CampusNavigatorBootstrapState extends State<CampusNavigatorBootstrap> {
  late final SectionsController _sectionsController;
  late final LocationsController _locationsController;
  late final RoutesController _routesController;
  late final NavigationController _navigationController;
  late final AuthController _authController;
  late final SupportController _supportController;
  late final NavigatorChatController _navigatorChatController;
  late final LocationCaptureController _locationCaptureController;
  late final UniBusController _uniBusController;

  @override
  void initState() {
    super.initState();
    _sectionsController = SectionsController();
    _locationsController = LocationsController(
      onLocationsUpdated: (locations) {
        _sectionsController.updateLocationCounts(locations);
      },
    );
    _routesController = RoutesController(
      onRouteChanged: (locationId, hasRoute) {
        _locationsController.markHasRoute(locationId, hasRoute);
      },
    );
    _navigationController = NavigationController(_routesController);

    _authController = AuthController(
      onAuthChanged: _syncActiveUniversityAndAuth,
    );
    _supportController = SupportController(_authController);
    _navigatorChatController = NavigatorChatController(
      _authController,
      _supportController,
    );
    _locationCaptureController = LocationCaptureController(
      locationsController: _locationsController,
      sectionsController: _sectionsController,
      routesController: _routesController,
      authController: _authController,
    );
    _uniBusController = UniBusController();
  }

  void _syncActiveUniversityAndAuth() {
    final uniId = _authController.currentUniversityId;
    _sectionsController.setActiveUniversity(uniId);
    _locationsController.setActiveUniversity(uniId);
    _routesController.setActiveUniversity(uniId);
    _supportController.onAuthUpdated();
    if (_authController.status == AuthStatus.signedOut) {
      _locationCaptureController.clearOutbox();
    }
  }

  @override
  void dispose() {
    _uniBusController.dispose();
    _locationCaptureController.dispose();
    _navigatorChatController.dispose();
    _supportController.dispose();
    _navigationController.dispose();
    _routesController.dispose();
    _locationsController.dispose();
    _sectionsController.dispose();
    _authController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthController>.value(value: _authController),
        ChangeNotifierProvider<SectionsController>.value(
          value: _sectionsController,
        ),
        ChangeNotifierProvider<LocationsController>.value(
          value: _locationsController,
        ),
        ChangeNotifierProvider<RoutesController>.value(
          value: _routesController,
        ),
        ChangeNotifierProvider<NavigationController>.value(
          value: _navigationController,
        ),
        ChangeNotifierProvider<SupportController>.value(
          value: _supportController,
        ),
        ChangeNotifierProvider<NavigatorChatController>.value(
          value: _navigatorChatController,
        ),
        ChangeNotifierProvider<LocationCaptureController>.value(
          value: _locationCaptureController,
        ),
        ChangeNotifierProvider<UniBusController>.value(
          value: _uniBusController,
        ),
      ],
      child: const AppRoot(),
    );
  }
}
