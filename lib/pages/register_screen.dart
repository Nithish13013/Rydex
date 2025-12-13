import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;

  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  String selectedRole = 'Rider';
  bool loading = false;

  void registerUser() async {
    setState(() => loading = true);
    try {
      await _auth.createUserWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text.trim(),
      );

      await _firestore.collection('users').doc(_auth.currentUser!.uid).set({
        'email': emailController.text.trim(),
        'role': selectedRole,
        'createdAt': DateTime.now(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Registered as $selectedRole successfully!")),
      );
      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
    setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Rydex Register")),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          TextField(controller: emailController, decoration: const InputDecoration(labelText: "Email")),
          const SizedBox(height: 10),
          TextField(controller: passwordController, obscureText: true, decoration: const InputDecoration(labelText: "Password")),
          const SizedBox(height: 20),
          DropdownButton<String>(
            value: selectedRole,
            items: const [
              DropdownMenuItem(value: 'Rider', child: Text('Rider')),
              DropdownMenuItem(value: 'Driver', child: Text('Driver')),
            ],
            onChanged: (value) => setState(() => selectedRole = value!),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: registerUser,
            child: loading ? const CircularProgressIndicator(color: Colors.white) : const Text("Register"),
          ),
        ]),
      ),
    );
  }
}
