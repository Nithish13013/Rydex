import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AddVehicle extends StatefulWidget {
  const AddVehicle({super.key});
  @override
  State<AddVehicle> createState() => _AddVehicleState();
}

class _AddVehicleState extends State<AddVehicle> {
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;

  final typeController = TextEditingController();
  final modelController = TextEditingController();
  final numberController = TextEditingController();
  final capacityController = TextEditingController();
  final cityController = TextEditingController();

  bool loading = false;

  Future<void> addVehicle() async {
    setState(() => loading = true);
    final user = _auth.currentUser!;
    try {
      // Limit to max 4 vehicles
      final existing = await _firestore.collection('vehicles').where('driverId', isEqualTo: user.uid).get();
      if (existing.docs.length >= 4) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("You can add up to 4 vehicles only")));
        setState(() => loading = false);
        return;
      }

      await _firestore.collection('vehicles').add({
        'driverId': user.uid,
        'type': typeController.text.trim(),
        'model': modelController.text.trim(),
        'number': numberController.text.trim(),
        'capacity': capacityController.text.trim(),
        'availableCity': cityController.text.trim(),
        'createdAt': DateTime.now(),
      });

      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Vehicle added")));
      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
    setState(() => loading = false);
  }

  @override
  void dispose() {
    typeController.dispose();
    modelController.dispose();
    numberController.dispose();
    capacityController.dispose();
    cityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Add Vehicle")),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(children: [
          TextField(controller: typeController, decoration: const InputDecoration(labelText: "Type (Car/Bike/Auto)")),
          TextField(controller: modelController, decoration: const InputDecoration(labelText: "Model")),
          TextField(controller: numberController, decoration: const InputDecoration(labelText: "Vehicle Number")),
          TextField(controller: capacityController, decoration: const InputDecoration(labelText: "Seating Capacity")),
          TextField(controller: cityController, decoration: const InputDecoration(labelText: "Available City")),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: addVehicle, child: loading ? const CircularProgressIndicator(color: Colors.white) : const Text("Add")),
        ]),
      ),
    );
  }
}
