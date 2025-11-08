import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'pages/firebase_options.dart';
import 'pages/login_screen.dart';
import 'pages/driver_home.dart';
import 'pages/rider_home.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  Future<Widget> _getStartScreen() async {
    final user = FirebaseAuth.instance.currentUser;

    // ✅ If user not logged in → go to login
    if (user == null) return const LoginScreen();

    // ✅ If logged in → fetch role from Firestore
    final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();

    if (!doc.exists) return const LoginScreen();

    final role = doc['role'];

    if (role == 'Driver') {
      return const DriverHome();
    } else {
      return const RiderHome();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rydex App',
      debugShowCheckedModeBanner: false,

      // ✅ Named routes for logout navigation
      routes: {
        '/login': (context) => const LoginScreen(),
        '/driverHome': (context) => const DriverHome(),
        '/riderHome': (context) => const RiderHome(),
      },

      home: FutureBuilder<Widget>(
        future: _getStartScreen(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          } else if (snapshot.hasError) {
            return const Scaffold(
              body: Center(child: Text("Error loading app")),
            );
          } else {
            return snapshot.data!;
          }
        },
      ),
    );
  }
}
