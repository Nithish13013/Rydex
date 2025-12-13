import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'chat_screen.dart';
import 'add_vehicles.dart';

class DriverHome extends StatefulWidget {
  const DriverHome({super.key});

  @override
  State<DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<DriverHome> {
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;

  void _logout() async {
    await _auth.signOut();
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  void _goToAddVehicle() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddVehicle()),
    );
  }

  // =========================================================
  // ACCEPT RIDE
  // =========================================================
  Future<void> _acceptRide(String rideId) async {
    final driver = _auth.currentUser!;

    await _firestore.collection('rideRequests').doc(rideId).update({
      'status': 'accepted',
      'driverId': driver.uid,
      'driverEmail': driver.email,
      'acceptedAt': FieldValue.serverTimestamp(),
    });

    await _firestore.collection('chats').doc(rideId).set({
      'rideId': rideId,
      'createdAt': FieldValue.serverTimestamp(),
      'participants': [driver.uid],
    });

    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Ride accepted")));
    }
  }

  // =========================================================
  // REJECT RIDE (BEFORE ACCEPT)
  // =========================================================
  Future<void> _rejectRide(String rideId) async {
    await _firestore.collection('rideRequests').doc(rideId).update({
      'status': 'rejected',
    });
  }

  // =========================================================
  // CANCEL RIDE (AFTER ACCEPT)
  // =========================================================
  Future<void> _cancelRide(String rideId) async {
    await _firestore.collection('rideRequests').doc(rideId).update({
      'status': 'cancelled_by_driver',
      'cancelledAt': FieldValue.serverTimestamp(),
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Ride cancelled")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final driver = _auth.currentUser!;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Driver Dashboard"),
        leading: IconButton(
          icon: const Icon(Icons.logout),
          onPressed: _logout,
        ),
        actions: [
          IconButton(
            onPressed: _goToAddVehicle,
            icon: const Icon(Icons.add),
          )
        ],
      ),
      body: Column(
        children: [
          // ================= PENDING REQUESTS =================
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Text(
              "Pending Ride Requests",
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestore
                  .collection('rideRequests')
                  .where('status', isEqualTo: 'waiting')
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final rides = snapshot.data!.docs;
                if (rides.isEmpty) {
                  return const Center(child: Text("No pending requests"));
                }

                return ListView.builder(
                  itemCount: rides.length,
                  itemBuilder: (context, index) {
                    final ride = rides[index];
                    final data = ride.data() as Map<String, dynamic>;

                    return Card(
                      child: ListTile(
                        title: Text(
                          "Rider: ${data['riderEmail'] ?? 'Unknown'}",
                        ),
                        subtitle: Text("City: ${data['city']}"),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.check,
                                  color: Colors.green),
                              onPressed: () => _acceptRide(ride.id),
                            ),
                            IconButton(
                              icon:
                                  const Icon(Icons.close, color: Colors.red),
                              onPressed: () => _rejectRide(ride.id),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          const Divider(),

          // ================= ACCEPTED RIDES =================
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Text(
              "My Accepted Rides",
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _firestore
                  .collection('rideRequests')
                  .where('status', isEqualTo: 'accepted')
                  .where('driverId', isEqualTo: driver.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final rides = snapshot.data!.docs;
                if (rides.isEmpty) {
                  return const Center(child: Text("No active rides"));
                }

                return ListView.builder(
                  itemCount: rides.length,
                  itemBuilder: (context, index) {
                    final ride = rides[index];
                    final data = ride.data() as Map<String, dynamic>;

                    return Card(
                      child: ListTile(
                        title: Text(
                          "Rider: ${data['riderEmail'] ?? 'Rider'}",
                        ),
                        subtitle: Text("Schedule: ${data['schedule']}"),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // CHAT
                            IconButton(
                              icon: const Icon(Icons.chat),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        ChatScreen(rideId: ride.id),
                                  ),
                                );
                              },
                            ),

                            // CANCEL (ONLY AFTER ACCEPT)
                            IconButton(
                              icon: const Icon(Icons.cancel,
                                  color: Colors.red),
                              onPressed: () => _cancelRide(ride.id),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
