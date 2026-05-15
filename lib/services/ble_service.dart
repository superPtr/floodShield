import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter_ble_peripheral/flutter_ble_peripheral.dart';
import 'package:permission_handler/permission_handler.dart';

class BleService {
  static const String distressServiceUuid =
      "12345678-1234-5678-1234-56789abcdef0";

  final FlutterBlePeripheral _peripheral = FlutterBlePeripheral();
  StreamSubscription<List<ScanResult>>? _scanSubscription;

  Future<bool> requestBlePermissions() async {
    if (!Platform.isAndroid) return true;

    final bluetoothScan = await Permission.bluetoothScan.request();
    final bluetoothAdvertise = await Permission.bluetoothAdvertise.request();
    final bluetoothConnect = await Permission.bluetoothConnect.request();
    final location = await Permission.locationWhenInUse.request();

    debugPrint(
      'BLE permissions: '
      'scan=${bluetoothScan.isGranted}, '
      'advertise=${bluetoothAdvertise.isGranted}, '
      'connect=${bluetoothConnect.isGranted}, '
      'location=${location.isGranted}',
    );

    return bluetoothScan.isGranted &&
        bluetoothAdvertise.isGranted &&
        bluetoothConnect.isGranted &&
        location.isGranted;
  }

  Future<bool> isBluetoothEnabled() async {
    final state = await FlutterBluePlus.adapterState.first;
    debugPrint('BLE: adapter state = $state');
    return state == BluetoothAdapterState.on;
  }

  Future<void> startDistressBeacon() async {
    debugPrint('BLE: startDistressBeacon called');

    final ok = await requestBlePermissions();
    if (!ok) {
      throw Exception('Bluetooth permissions not granted');
    }

    final advertiseData = AdvertiseData(
      includeDeviceName: true,
      serviceUuid: distressServiceUuid,
      manufacturerId: 1234,
      manufacturerData: Uint8List.fromList([1, 9, 9]),
    );

    await _peripheral.start(
      advertiseData: advertiseData,
      advertiseSettings: AdvertiseSettings(
        advertiseMode: AdvertiseMode.advertiseModeLowLatency,
        txPowerLevel: AdvertiseTxPower.advertiseTxPowerHigh,
        connectable: false,
        timeout: 0,
      ),
    );

    debugPrint('BLE: beacon START SUCCESS');
  }

  Future<void> stopDistressBeacon() async {
    await _peripheral.stop();
    debugPrint('BLE: Distress beacon stopped');
  }

  Future<void> startVictimScan({
    required void Function(List<ScanResult> results) onResults,
  }) async {
    debugPrint('BLE: startVictimScan called');

    final ok = await requestBlePermissions();
    if (!ok) {
      throw Exception('Bluetooth permissions not granted');
    }

    final state = await FlutterBluePlus.adapterState.first;
    if (state != BluetoothAdapterState.on) {
      throw Exception('Bluetooth is OFF');
    }

    await FlutterBluePlus.stopScan();
    await _scanSubscription?.cancel();

    _scanSubscription = FlutterBluePlus.scanResults.listen((results) {
      if (results.isEmpty) return;

      debugPrint('BLE: found ${results.length} devices');
      onResults(results);
    });

    await FlutterBluePlus.startScan(
      timeout: const Duration(seconds: 30),
    );
  }

  Future<void> stopVictimScan() async {
    await FlutterBluePlus.stopScan();
    await _scanSubscription?.cancel();
    _scanSubscription = null;
    debugPrint('BLE: scan stopped');
  }

  String rssiToCloseness(int rssi) {
    if (rssi >= -60) return 'Strong';
    if (rssi >= -75) return 'Medium';
    return 'Weak';
  }

  void dispose() {
    _scanSubscription?.cancel();
  }
}