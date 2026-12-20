import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'models/market_user.dart';
import 'screens/account_screens.dart';
import 'screens/home_screen.dart';
import 'services/auth_service.dart';
import 'services/category_preferences.dart';
import 'services/firebase_setup.dart';
import 'services/market_service.dart';
import 'state/market_state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await initializeCampusFirebase();
    runApp(
      CampusMarketApp(
        auth: AuthService(),
        service: MarketService(FirebaseFirestore.instance, campusStorage),
      ),
    );
  } catch (_) {
    runApp(
      MaterialApp(
        theme: campusMarketTheme(),
        home: const Scaffold(
          body: Center(
            child: Text(
              'CampusMarket could not start. Check the Firebase setup in the README.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

class CampusMarketApp extends StatefulWidget {
  const CampusMarketApp({
    super.key,
    required this.auth,
    required this.service,
    this.categoryPreferences,
  });

  final AuthService auth;
  final MarketService service;
  final CategoryPreferences? categoryPreferences;

  @override
  State<CampusMarketApp> createState() => _CampusMarketAppState();
}

class _CampusMarketAppState extends State<CampusMarketApp> {
  late final Stream<MarketUser?> _session = widget.auth.userChanges;

  @override
  Widget build(BuildContext context) => StreamBuilder<MarketUser?>(
    stream: _session,
    builder: (context, snapshot) {
      final user = snapshot.data;
      final ready = user?.isCampusMember ?? false;
      final app = MaterialApp(
        key: ValueKey((
          snapshot.connectionState,
          user?.id,
          ready,
          snapshot.hasError,
        )),
        title: 'CampusMarket',
        debugShowCheckedModeBanner: false,
        theme: campusMarketTheme(),
        home: switch (snapshot) {
          AsyncSnapshot(hasError: true) => const Scaffold(
            body: Center(
              child: Text('Could not load the session. Reopen CampusMarket.'),
            ),
          ),
          AsyncSnapshot(connectionState: ConnectionState.waiting) =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
          _ when user == null => LoginScreen(authService: widget.auth),
          _ when !ready => VerifyEmailScreen(
            authService: widget.auth,
            email: user.email,
          ),
          _ => HomeScreen(onLogout: widget.auth.signOut),
        },
      );
      if (!ready || user == null) return app;
      return ChangeNotifierProvider(
        key: ValueKey(user.id),
        create: (_) => MarketState(
          widget.service,
          user,
          categoryPreferences: widget.categoryPreferences,
        ),
        child: app,
      );
    },
  );
}
