import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'firebase_options.dart';
import 'screens/ai_screen.dart';
import 'screens/body_scanner_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/meal_schedule_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/scanner_screen.dart';
import 'screens/stats_screen.dart';
import 'services/auth_service.dart';
import 'services/fitness_store.dart';
import 'services/meal_store.dart';
import 'services/notification_service.dart';
import 'services/plan_reminders.dart';
import 'utils/hub_binding.dart';
import 'widgets/ai_widgets.dart';
import 'widgets/glass_widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Android reads the Firebase client configuration from google-services.json.
  await Firebase.initializeApp(
    options: !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? null
        : DefaultFirebaseOptions.currentPlatform,
  );
  if (!kIsWeb) {
    // Must be registered before runApp so pushes reach a closed app.
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }
  runApp(const FitaiApp());
}

class FitaiApp extends StatelessWidget {
  const FitaiApp({super.key});

  @override
  Widget build(BuildContext context) {
    // GetMaterialApp gives GetX its navigator (Get.to, Get.snackbar, Get.dialog).
    return GetMaterialApp(
      title: 'Fitai',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: kBg,
        fontFamily: 'System',
        colorScheme: const ColorScheme.dark(
          primary: kGreen,
          surface: Color(0xFF1B1E1C),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

/// Shows the login screen until someone is signed in, then the app.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<User?>? _sub;
  User? _user;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _sub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user == null) {
        MealStore.instance.detach();
        FitnessStore.instance.detach();
        HubBinding.dispose();
      } else {
        MealStore.instance.attach(user);
        FitnessStore.instance.attach(user.uid);
        // Start the hub's live listeners and push notifications.
        HubBinding().dependencies();
      }
      if (mounted) {
        setState(() {
          _user = user;
          _ready = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: kGreen)),
      );
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: _user == null
          ? const LoginScreen(key: ValueKey('login'))
          : AnimatedBuilder(
        key: const ValueKey('signed-in'),
        animation: MealStore.instance,
        builder: (context, _) {
          final done = MealStore.instance.onboarded;
          if (done == null) {
            final err = MealStore.instance.loadError;
            if (err != null) return _LoadErrorScreen(message: err);
            return const Scaffold(
              body: Center(child: CircularProgressIndicator(color: kGreen)),
            );
          }
          // New accounts answer a few quick questions first.
          if (!done) return const OnboardingScreen();
          return const MainNavigationScreen();
        },
      ),
    );
  }
}

class _LoadErrorScreen extends StatelessWidget {
  const _LoadErrorScreen({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 52, color: Colors.white38),
              const SizedBox(height: 16),
              Text(message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, height: 1.4)),
              const SizedBox(height: 22),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kGreen,
                  foregroundColor: Colors.black,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
                ),
                onPressed: () => MealStore.instance.retry(),
                child: const Text('Try again', style: TextStyle(fontWeight: FontWeight.w800)),
              ),
              TextButton(
                onPressed: AuthService.signOut,
                child: const Text('Log out', style: TextStyle(color: Colors.white54)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Tapping a meal reminder opens the meal schedule.
    PlanReminders.onTap = (payload) {
      if (payload == 'meal') Get.to(() => const MealScheduleScreen());
    };
    PlanReminders.launchPayload().then((p) {
      if (p == 'meal' && mounted) Get.to(() => const MealScheduleScreen());
    }).catchError((_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Meal reminders cover the next 7 days: top them up when the app comes back.
    if (state == AppLifecycleState.resumed) FitnessStore.instance.refreshReminders();
  }

  // Tabs: 0 Home, 1 Scan, 2 Body Scan, 3 AI, 4 Profile
  final List<Widget> _screens = const [
    CommunityFeedScreen(),
    ScannerScreen(),
    BodyScannerScreen(),
    AiScreen(),
    AnalyticsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true, // content scrolls behind the floating glass buttons
      resizeToAvoidBottomInset: false, // each screen handles its own keyboard
      // IndexedStack keeps every tab alive, so the AI chat is not lost when you switch tabs.
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _circleItem(Icons.home_rounded, 0),
              _scanPill(),
              _circleItem(Icons.accessibility_new_rounded, 2), // Body Scanner Tab
              _aiItem(),
              _circleItem(Icons.person_rounded, 4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _circleItem(IconData icon, int index) {
    final on = _currentIndex == index;
    return GlassCard(
      onTap: () => setState(() => _currentIndex = index),
      radius: 30,
      blur: 18,
      tint: on ? kGreen : Colors.white,
      opacity: on ? 0.2 : 0.08,
      padding: const EdgeInsets.all(15),
      child: Icon(icon, size: 24, color: on ? kGreen : Colors.white70),
    );
  }

  Widget _aiItem() {
    final on = _currentIndex == 3;
    return GlassCard(
      onTap: () => setState(() => _currentIndex = 3),
      radius: 30,
      blur: 18,
      tint: on ? kGreen : Colors.white,
      opacity: on ? 0.2 : 0.08,
      padding: const EdgeInsets.all(15),
      child: const GeminiStar(size: 24),
    );
  }

  Widget _scanPill() {
    final on = _currentIndex == 1;
    return GlassCard(
      onTap: () => setState(() => _currentIndex = 1),
      radius: 30,
      blur: 18,
      tint: on ? kGreen : Colors.white,
      opacity: on ? 0.35 : 0.12,
      padding: const EdgeInsets.fromLTRB(18, 5, 5, 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // White text on a darker backing so it stays readable over any screen.
          const Text(
            'Scan',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              shadows: [Shadow(color: Colors.black54, blurRadius: 6)],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: kGreen,
              boxShadow: [
                BoxShadow(color: kGreen.withOpacity(on ? 0.6 : 0.3), blurRadius: 12),
              ],
            ),
            child: const Icon(Icons.camera_alt_rounded, size: 20, color: Colors.black),
          ),
        ],
      ),
    );
  }
}