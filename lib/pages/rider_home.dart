import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:location/location.dart';
import 'package:http/http.dart' as http;

class RiderHome extends StatefulWidget {
  const RiderHome({super.key});

  @override
  State<RiderHome> createState() => _RiderHomeState();
}

class _RiderHomeState extends State<RiderHome> {
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;
  final MapController _mapController = MapController();

  LocationData? _currentLocation;
  bool _loading = true;
  List<LatLng> _routePoints = [];

  static const _orsApiKey =
      'eyJvcmciOiI1YjNjZTM1OTc4NTExMTAwMDFjZjYyNDgiLCJpZCI6IjhiNDI1MDZjMTRmNDRiMGFhYmMxZjA2ZjFjZGJkNTI2IiwiaCI6Im11cm11cjY0In0=';

  @override
  void initState() {
    super.initState();
    _getLocation();
  }

  Future<void> _getLocation() async {
    Location location = Location();
    bool serviceEnabled = await location.serviceEnabled();
    if (!serviceEnabled) {
      serviceEnabled = await location.requestService();
      if (!serviceEnabled) return;
    }

    PermissionStatus permissionGranted = await location.hasPermission();
    if (permissionGranted == PermissionStatus.denied) {
      permissionGranted = await location.requestPermission();
      if (permissionGranted != PermissionStatus.granted) return;
    }

    final loc = await location.getLocation();
    setState(() {
      _currentLocation = loc;
      _loading = false;
    });
  }

  Future<void> _drawRoute(LatLng start, LatLng end) async {
    final url =
        'https://api.openrouteservice.org/v2/directions/driving-car?api_key=$_orsApiKey&start=${start.longitude},${start.latitude}&end=${end.longitude},${end.latitude}';
    final res = await http.get(Uri.parse(url));
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      final coords = data['features'][0]['geometry']['coordinates'] as List;
      setState(() {
        _routePoints =
            coords.map((c) => LatLng(c[1].toDouble(), c[0].toDouble())).toList();
      });
    }
  }

  void _bookRide() async {
    final destinationController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Enter destination"),
        content: TextField(
          controller: destinationController,
          decoration: const InputDecoration(hintText: "Eg: Airport"),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _firestore.collection('rideRequests').doc(_auth.currentUser!.uid).set({
                'riderId': _auth.currentUser!.uid,
                'riderName': _auth.currentUser!.email,
                'pickup': {
                  'lat': _currentLocation!.latitude,
                  'lng': _currentLocation!.longitude
                },
                'destination': destinationController.text.trim(),
                'status': 'waiting',
                'driverId': null,
                'driverLocation': null,
              });
            },
            child: const Text("Book Ride"),
          )
        ],
      ),
    );
  }

  void _logout() async {
    await _auth.signOut();
    Navigator.pushReplacementNamed(context, '/login');
  }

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
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _bookRide,
        icon: const Icon(Icons.directions_car),
        label: const Text("Book Ride"),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: _firestore.collection('rideRequests').doc(user.uid).snapshots(),
        builder: (context, snapshot) {
          if (_loading) return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text("No active ride. Tap 'Book Ride'"));
          }

          final ride = snapshot.data!;
          final pickup = ride['pickup'];
          final driverLoc = ride['driverLocation'];
          final status = ride['status'];
          final destination = ride['destination'];

          if (driverLoc != null) {
            _drawRoute(
              LatLng(driverLoc['lat'], driverLoc['lng']),
              LatLng(pickup['lat'], pickup['lng']),
            );
          }

          return Column(
            children: [
              Expanded(
                child: FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: LatLng(pickup['lat'], pickup['lng']),
                    initialZoom: 14,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.rydexapp',
                    ),
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: _routePoints,
                          color: Colors.green,
                          strokeWidth: 4,
                        ),
                      ],
                    ),
                    MarkerLayer(markers: [
                      Marker(
                        point: LatLng(pickup['lat'], pickup['lng']),
                        width: 60,
                        height: 60,
                        child: const Icon(Icons.location_pin,
                            color: Colors.red, size: 35),
                      ),
                      if (driverLoc != null)
                        Marker(
                          point: LatLng(driverLoc['lat'], driverLoc['lng']),
                          width: 60,
                          height: 60,
                          child: const Icon(Icons.local_taxi,
                              color: Colors.blue, size: 35),
                        ),
                    ]),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                status == 'accepted'
                    ? "🚗 Driver is on the way!"
                    : "⏳ Waiting for driver...",
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Text("Destination: $destination"),
              const SizedBox(height: 15),
            ],
          );
        },
      ),
    );
  }
}
