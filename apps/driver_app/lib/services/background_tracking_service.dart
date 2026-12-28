import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../firebase_options.dart';

class BackgroundTrackingService {
  static const String _driverIdKey = 'driverId';

  static Future<void> initialize() async {
    final service = FlutterBackgroundService();
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'driver_tracking_channel',
      'Driver Tracking',
      description: 'Shows when driver location tracking is active',
      importance: Importance.low,
    );
    final flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
    await flutterLocalNotificationsPlugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(channel);

    await service.configure(
      androidConfiguration: AndroidConfiguration(
        onStart: _onStart,
        autoStart: false,
        isForegroundMode: true,
        notificationChannelId: channel.id,
        initialNotificationTitle: 'Location Tracking',
        initialNotificationContent: 'Tracking driver location...',
      ),
      iosConfiguration: IosConfiguration(autoStart: false),
    );
  }

  static Future<void> start(String driverId) async {
    final service = FlutterBackgroundService();
    if (!(await service.isRunning())) {
      await service.startService();
    }
    service.invoke('setDriverId', {_driverIdKey: driverId});
  }

  static Future<void> stop() async {
    final service = FlutterBackgroundService();
    if (await service.isRunning()) {
      service.invoke('stop');
    }
  }

  // Background isolate entry
  @pragma('vm:entry-point')
  static void _onStart(ServiceInstance service) async {
    try {
      // Initialize Firebase in background isolate
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } catch (error, stackTrace) {
      developer.log(
        'Failed to initialize Firebase for background tracking',
        error: error,
        stackTrace: stackTrace,
      );
      return;
    }
    final firestore = FirebaseFirestore.instance;
    String? driverId;

    // Listen for driverId set from UI isolate
    service.on('setDriverId').listen((event) {
      driverId = event?[_driverIdKey] as String?;
    });

    // Periodic location updates
    Timer.periodic(const Duration(seconds: 10), (timer) async {
      if (driverId == null) return;
      try {
        final permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          await Geolocator.requestPermission();
        }
        if (!await Geolocator.isLocationServiceEnabled()) return;
        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        await firestore.collection('driver_locations').doc(driverId).set({
          'driverId': driverId,
          'latitude': position.latitude,
          'longitude': position.longitude,
          'timestamp': FieldValue.serverTimestamp(),
          'accuracy': position.accuracy,
          'heading': position.heading,
          'speed': position.speed,
        }, SetOptions(merge: true));
      } catch (error, stackTrace) {
        developer.log(
          'Failed to update driver location',
          error: error,
          stackTrace: stackTrace,
        );
      }
    });
  }
}
