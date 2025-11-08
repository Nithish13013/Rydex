import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:location/location.dart';
import 'package:http/http.dart' as http;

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
    Navigator.pushReplacementNamed(context, '/login');
  }

  void _goToRideMap(String rideId) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DriverRideMap(rideId: rideId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Dashboard'),
        leading: IconButton(
          icon: const Icon(Icons.logout),
          onPressed: _logout,
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: _firestore
            .collection('rideRequests')
            .where('status', isEqualTo: 'waiting')
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("No rides available."));
          }

          final rides = snapshot.data!.docs;

          return ListView.builder(
            itemCount: rides.length,
            itemBuilder: (context, index) {
              final ride = rides[index];
              final pickup = ride['pickup'];
              final destination = ride['destination'];

              return Card(
                child: ListTile(
                  title:
                      Text("Pickup: ${pickup['lat']}, ${pickup['lng']}"),
                  subtitle: Text("Destination: $destination"),
                  trailing: ElevatedButton(
                    onPressed: () => _goToRideMap(ride.id),
                    child: const Text("Accept"),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class DriverRideMap extends StatefulWidget {
  final String rideId;
  const DriverRideMap({required this.rideId, super.key});

  @override
  State<DriverRideMap> createState() => _DriverRideMapState();
}

class _DriverRideMapState extends State<DriverRideMap> {
  final MapController _mapController = MapController();
  final _firestore = FirebaseFirestore.instance;
  final _auth = FirebaseAuth.instance;

  LocationData? _driverLocation;
  bool _loading = true;
  List<LatLng> _routePoints = [];

  static const _orsApiKey =
      'eyJvcmciOiI1YjNjZTM1OTc4NTExMTAwMDFjZjYyNDgiLCJpZCI6IjhiNDI1MDZjMTRmNDRiMGFhYmMxZjA2ZjFjZGJkNTI2IiwiaCI6Im11cm11cjY0In0=';

  @override
  void initState() {
    super.initState();
    _initDriver();
  }

  Future<void> _initDriver() async {
    // Update ride to accepted
    final driver = _auth.currentUser!;
    await _firestore.collection('rideRequests').doc(widget.rideId).update({
      'driverId': driver.uid,
      'driverName': driver.email,
      'status': 'accepted',
    });

    // Get current location
    Location location = Location();
    bool serviceEnabled = await location.serviceEnabled();
    if (!serviceEnabled) await location.requestService();
    PermissionStatus permissionGranted = await location.hasPermission();
    if (permissionGranted == PermissionStatus.denied) {
      permissionGranted = await location.requestPermission();
    }

    final loc = await location.getLocation();
    setState(() {
      _driverLocation = loc;
      _loading = false;
    });

    // Draw initial route
    final rideDoc =
        await _firestore.collection('rideRequests').doc(widget.rideId).get();
    final pickup = rideDoc['pickup'];
    await _drawRoute(
      LatLng(loc.latitude!, loc.longitude!),
      LatLng(pickup['lat'], pickup['lng']),
    );

    // Listen to live location changes
    location.onLocationChanged.listen((newLoc) async {
      setState(() {
        _driverLocation = newLoc;
      });

      // Update Firestore
      await _firestore.collection('rideRequests').doc(widget.rideId).update({
        'driverLocation': {'lat': newLoc.latitude, 'lng': newLoc.longitude}
      });

      // Update polyline
      await _drawRoute(
        LatLng(newLoc.latitude!, newLoc.longitude!),
        LatLng(pickup['lat'], pickup['lng']),
      );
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

  void _logout() async {
    await _auth.signOut();
    Navigator.pushReplacementNamed(context, '/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Ride Live Map"),
        leading: IconButton(
          icon: const Icon(Icons.logout),
          onPressed: _logout,
        ),
      ),
      body: _loading || _driverLocation == null
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder<DocumentSnapshot>(
              stream: _firestore
                  .collection('rideRequests')
                  .doc(widget.rideId)
                  .snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const SizedBox();
                final ride = snapshot.data!;
                final pickup = ride['pickup'];
                final driverLoc = ride['driverLocation'];

                return FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: LatLng(driverLoc?['lat'] ?? _driverLocation!.latitude!,
                        driverLoc?['lng'] ?? _driverLocation!.longitude!),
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
                          color: Colors.blue,
                          strokeWidth: 4,
                        ),
                      ],
                    ),
                    MarkerLayer(
                      markers: [
                        // Driver Marker
                        if (_driverLocation != null)
                          Marker(
                            point: LatLng(_driverLocation!.latitude!,
                                _driverLocation!.longitude!),
                            width: 60,
                            height: 60,
                            child: const Icon(Icons.local_taxi,
                                color: Colors.green, size: 35),
                          ),
                        // Rider Marker
                        Marker(
                          point: LatLng(pickup['lat'], pickup['lng']),
                          width: 60,
                          height: 60,
                          child: const Icon(Icons.location_pin,
                              color: Colors.red, size: 35),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
    );
  }
}
