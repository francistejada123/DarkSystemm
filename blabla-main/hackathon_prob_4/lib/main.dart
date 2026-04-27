import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/ticket_provider.dart';
import 'services/notification_service.dart';
import 'services/ai_chatbot_service.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/submit_concern_screen.dart';
import 'screens/my_tickets_screen.dart';
import 'screens/admin_dashboard.dart';
import 'screens/staff_dashboard.dart';
import 'screens/resolved_tickets_screen.dart';
import 'screens/escalated_tickets_screen.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e, st) {
    debugPrint('Firebase initialization failed: $e');
    debugPrint('$st');
    await Firebase.initializeApp();
  }

  try {
    await NotificationService.initialize();
  } catch (e, st) {
    debugPrint('Notification service initialization failed: $e');
    debugPrint('$st');
  }

  // Load Gemini API key from storage
  await AiChatbotService.loadApiKeyFromStorage();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => TicketProvider()),
      ],
      child: MaterialApp(
        title: 'Concern Ticketing System',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          primarySwatch: Colors.blue,
          fontFamily: 'Segoe UI',
        ),
        home: const SplashScreen(),
        routes: {
          '/login': (context) => const LoginScreen(),
          '/submit': (context) => const SubmitConcernScreen(),
          '/my_tickets': (context) => const MyTicketsScreen(),
          '/admin_dashboard': (context) => const AdminDashboard(),
          '/staff_dashboard': (context) => const StaffDashboard(),
          '/resolved_tickets': (context) => const ResolvedTicketsScreen(),
          '/escalated_tickets': (context) => const EscalatedTicketsScreen(),
        },
      ),
    );
  }
}
