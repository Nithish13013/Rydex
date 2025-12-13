import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'chat_screen.dart';

class RiderHome extends StatefulWidget {
  const RiderHome({super.key});

  @override
  State<RiderHome> createState() => _RiderHomeState();
}

class _RiderHomeState extends State<RiderHome> {
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;
  final searchController = TextEditingController();

  void _logout() async {
    await _auth.signOut();
    if (mounted) {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  // =========================================================
  // CANCEL RIDE (RIDER)
  // =========================================================
  Future<void> cancelRide(String rideId) async {
    await _firestore.collection('rideRequests').doc(rideId).update({
      'status': 'cancelled_by_rider',
      'cancelledAt': FieldValue.serverTimestamp(),
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Ride cancelled successfully")),
      );
    }
  }

  // ---------------------------------------------------------
  // SCHEDULE RIDE POPUP
  // ---------------------------------------------------------
  Future<void> scheduleRide(Map<String, dynamic> vehicle) async {
    final user = _auth.currentUser!;
    final pickupController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) {
        DateTime? pickedDate;
        TimeOfDay? pickedTime;

        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text("Schedule Ride"),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: pickupController,
                      decoration:
                          const InputDecoration(labelText: "Pickup Location"),
                    ),
                    const SizedBox(height: 8),

                    ListTile(
                      title: Text(
                        pickedDate == null
                            ? "Pick date"
                            : pickedDate.toString().split(' ')[0],
                      ),
                      trailing: const Icon(Icons.calendar_month),
                      onTap: () async {
                        final d = await showDatePicker(
                          context: context,
                          initialDate: DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (d != null) setState(() => pickedDate = d);
                      },
                    ),

                    ListTile(
                      title: Text(
                        pickedTime == null
                            ? "Pick time"
                            : pickedTime!.format(context),
                      ),
                      trailing: const Icon(Icons.access_time),
                      onTap: () async {
                        final t = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay.now(),
                        );
                        if (t != null) setState(() => pickedTime = t);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text("Cancel")),
                ElevatedButton(
                  child: const Text("Request"),
                  onPressed: () async {
                    if (pickedDate == null || pickedTime == null) return;

                    final schedule = DateTime(
                      pickedDate!.year,
                      pickedDate!.month,
                      pickedDate!.day,
                      pickedTime!.hour,
                      pickedTime!.minute,
                    );

                    Navigator.pop(context);

                    await _firestore.collection('rideRequests').add({
                      'riderId': user.uid,
                      'riderEmail': user.email,
                      'vehicleId': vehicle['id'],
                      'vehicleType': vehicle['type'],
                      'vehicleModel': vehicle['model'],
                      'pickupLocation': pickupController.text.trim(),
                      'city': vehicle['availableCity'],
                      'schedule': schedule.toIso8601String(),
                      'status': 'waiting',
                      'createdAt': FieldValue.serverTimestamp(),
                      'driverId': vehicle['driverId'],
                      'driverEmail': null,
                    });
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // =========================================================
  // UI
  // =========================================================
  @override
  Widget build(BuildContext context) {
    final user = _auth.currentUser!;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rider Dashboard'),
        leading: IconButton(
          icon: const Icon(Icons.logout),
          onPressed: _logout,
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          children: [

            // SEARCH
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: searchController,
                    decoration:
                        const InputDecoration(labelText: "Search city"),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () => setState(() {}),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // VEHICLES
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: searchController.text.trim().isEmpty
                    ? _firestore.collection('vehicles').snapshots()
                    : _firestore
                        .collection('vehicles')
                        .where('availableCity',
                            isEqualTo: searchController.text.trim())
                        .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  return ListView(
                    children: snapshot.data!.docs.map((v) {
                      final vehicle = {
                        'id': v.id,
                        'type': v['type'],
                        'model': v['model'],
                        'availableCity': v['availableCity'],
                        'driverId': v['driverId'],
                      };

                      return Card(
                        child: ListTile(
                          title: Text("${v['type']} - ${v['model']}"),
                          subtitle: Text("City: ${v['availableCity']}"),
                          trailing: ElevatedButton(
                            child: const Text("Schedule"),
                            onPressed: () => scheduleRide(vehicle),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ),

            const Divider(),
            const Text("My Bookings", style: TextStyle(fontSize: 18)),

            // BOOKINGS
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _firestore
                    .collection('rideRequests')
                    .where('riderId', isEqualTo: user.uid)
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  return ListView(
                    children: snapshot.data!.docs.map((r) {
                      final data = r.data() as Map<String, dynamic>;
                      final status = data['status'];

                      return Card(
                        child: ListTile(
                          title: Text(
                              "${data['vehicleType']} • ${data['vehicleModel']}"),
                          subtitle: Text("Status: $status"),

                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [

                              // CHAT
                              if (status == 'accepted')
                                IconButton(
                                  icon: const Icon(Icons.chat),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            ChatScreen(rideId: r.id),
                                      ),
                                    );
                                  },
                                ),

                              // CANCEL (ONLY AFTER ACCEPT)
                              if (status == 'accepted')
                                IconButton(
                                  icon: const Icon(Icons.cancel, color: Colors.red),
                                  onPressed: () => cancelRide(r.id),
                                ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
