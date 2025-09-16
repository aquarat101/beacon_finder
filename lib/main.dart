import 'package:flutter/material.dart';
import 'package:beacon_track_app/service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:flutter_background_service/flutter_background_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  // await initializeService();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Beacon Test',
      theme: ThemeData(
        primarySwatch: Colors.deepPurple,
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 48),
            textStyle: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
      home: const HomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool scanning = false;
  List<Map<String, dynamic>> inZoneBeacons = [];

  @override
  void initState() {
    super.initState();

    // ฟัง event จาก background service
    FlutterBackgroundService().on('log_beacon').listen((event) {
      if (event == null) return;

      final beaconId = event['beaconId'] ?? '';
      final name = event['name'] ?? 'Unknown';
      final rssi = event['rssi'] ?? 0;

      setState(() {
        if (!inZoneBeacons.any((b) => b['beaconId'] == beaconId)) {
          inZoneBeacons.add({'beaconId': beaconId, 'name': name, 'rssi': rssi});
        }
      });
    });
  }

  void startScan() async {
    await requestPermissions(context);
    await initializeService();
    FlutterBluePlus.startScan();
    setState(() {
      scanning = true;
      inZoneBeacons.clear();
    });
  }

  Future<void> stopScan() async {
    final service = FlutterBackgroundService();
    service.invoke('stop');
    await FlutterBluePlus.stopScan();
    setState(() {
      scanning = false;
    });
  }

  Future<void> requestPermissions(BuildContext context) async {
    final permissionsToRequest = [
      Permission.location,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationAlways,
    ];

    final statuses = await permissionsToRequest.request();
    if (statuses.values.any((status) => status != PermissionStatus.granted)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Please, allow all permission for using this app.',
          ),
          action: SnackBarAction(
            label: 'Open setting',
            onPressed: () => openAppSettings(),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: scanning ? Colors.red.shade100 : Colors.green.shade100,
      appBar: AppBar(
        title: const Text(
          "Beacon Track",
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: scanning ? Colors.red : Colors.green,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: Icon(
              scanning ? Icons.stop_circle : Icons.play_circle_fill,
              color: Colors.white,
              size: 28,
            ),
            tooltip: scanning ? "Stop Scan" : "Start Scan",
            onPressed: scanning ? stopScan : startScan,
          ),
        ],
      ),
      body: inZoneBeacons.isEmpty
          ? Center(
              child: Text(
                "ยังไม่พบ Beacon ${inZoneBeacons.isEmpty}",
                style: const TextStyle(fontSize: 18),
              ),
            )
          : ListView.builder(
              itemCount: inZoneBeacons.length,
              itemBuilder: (context, index) {
                final beacon = inZoneBeacons[index];
                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: ListTile(
                    leading: const Icon(Icons.bluetooth),
                    title: Text("${beacon['name']}"),
                    subtitle: Text(
                      "Beacon ID: ${beacon['beaconId']} Distance(RSSI): ${beacon['rssi']} dBm",
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.copy),
                      tooltip: 'Copy Beacon ID',
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: beacon['beaconId']),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Copied ${beacon['beaconId']}'),
                            duration: const Duration(seconds: 1),
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
    );
  }
}
