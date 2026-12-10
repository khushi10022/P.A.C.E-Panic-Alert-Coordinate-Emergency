import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;
import '../shared/models/device_model.dart';

/// SheShield – Bluetooth Service (ESP32 Smart Safety Band)
///
/// Supports real BLE communication via `flutter_blue_plus` as well as a
/// clearly separated development simulation mode when hardware is unavailable.
class BluetoothService {
  // Expected ESP32 P.A.C.E. Band GATT UUIDs (must match firmware)
  static const String paceServiceUuid = '4fafc201-1fb5-459e-8fcc-c5c9c331914b';
  static const String sosCharacteristicUuid = 'beb5483e-36e1-4688-b7f5-ea07361b26a8';
  static const String buzzerCharacteristicUuid = 'beb5483e-36e1-4688-b7f5-ea07361b26a9';
  static const String batteryCharacteristicUuid = '00002a19-0000-1000-8000-00805f9b34fb';

  final bool useSimulation;

  BluetoothService({this.useSimulation = false});

  bool _isConnected = false;
  bool get isConnected => _isConnected;

  DeviceModel? _connectedDevice;
  DeviceModel? get connectedDevice => _connectedDevice;

  fbp.BluetoothDevice? _bleDevice;
  fbp.BluetoothCharacteristic? _buzzerChar;
  StreamSubscription? _scanSub;
  StreamSubscription? _connStateSub;
  StreamSubscription? _sosNotifySub;
  StreamSubscription? _batteryNotifySub;
  Timer? _simBatteryTimer;

  final _connectionStateController = StreamController<bool>.broadcast();
  final _devicesController = StreamController<List<DeviceModel>>.broadcast();
  final _batteryController = StreamController<int>.broadcast();
  final _sosTriggerController = StreamController<String>.broadcast();
  final _errorController = StreamController<String>.broadcast();

  Stream<bool> get connectionState => _connectionStateController.stream;
  Stream<List<DeviceModel>> get discoveredDevices => _devicesController.stream;
  Stream<int> get batteryLevel => _batteryController.stream;
  Stream<String> get sosTriggers => _sosTriggerController.stream;
  Stream<String> get errors => _errorController.stream;

  /// Check if Bluetooth adapter is supported and turned on
  Future<bool> isBluetoothReady() async {
    if (useSimulation) return true;
    try {
      final supported = await fbp.FlutterBluePlus.isSupported;
      if (!supported) {
        _errorController.add('Bluetooth Low Energy is not supported on this device.');
        return false;
      }
      final state = await fbp.FlutterBluePlus.adapterState.first;
      if (state != fbp.BluetoothAdapterState.on) {
        _errorController.add('Bluetooth is turned off. Please enable Bluetooth.');
        return false;
      }
      return true;
    } catch (e) {
      _errorController.add('Bluetooth check failed: $e');
      return false;
    }
  }

  /// Start scanning for nearby P.A.C.E. wearable bands
  Future<void> startScan() async {
    if (useSimulation) {
      debugPrint('🧪 [BLE-SIM] Starting simulated Bluetooth scan...');
      await Future.delayed(const Duration(seconds: 1));
      _devicesController.add([
        DeviceModel(
          id: 'SIM-PACE-BAND-001',
          name: 'P.A.C.E. Band (Simulated)',
          rssi: -45,
          isConnected: false,
          batteryLevel: 85,
          firmwareVersion: 'sim-1.0',
        ),
      ]);
      return;
    }

    if (!await isBluetoothReady()) {
      _devicesController.add([]);
      return;
    }

    try {
      await _scanSub?.cancel();
      _scanSub = fbp.FlutterBluePlus.scanResults.listen((results) {
        final mapped = results
            .where((r) => r.device.platformName.isNotEmpty)
            .map((r) => DeviceModel(
                  id: r.device.remoteId.str,
                  name: r.device.platformName,
                  rssi: r.rssi,
                  isConnected: false,
                  batteryLevel: 0,
                ))
            .toList();
        _devicesController.add(mapped);
      });

      await fbp.FlutterBluePlus.startScan(timeout: const Duration(seconds: 8));
    } catch (e) {
      debugPrint('🔵 BLE scan error: $e');
      _errorController.add('Unable to scan for BLE devices: $e');
      _devicesController.add([]);
    }
  }

  /// Stop scanning
  Future<void> stopScan() async {
    if (useSimulation) return;
    try {
      await fbp.FlutterBluePlus.stopScan();
    } catch (_) {}
  }

  /// Connect to a BLE device and discover GATT services/characteristics
  Future<bool> connect(DeviceModel device) async {
    if (useSimulation) {
      debugPrint('🧪 [BLE-SIM] Connecting to simulated device ${device.name}...');
      await Future.delayed(const Duration(seconds: 1));
      _isConnected = true;
      _connectedDevice = device.copyWith(isConnected: true);
      _connectionStateController.add(true);
      _startSimBatteryMonitoring();
      return true;
    }

    if (!await isBluetoothReady()) return false;

    try {
      final bleDev = fbp.BluetoothDevice.fromId(device.id);
      await bleDev.connect(timeout: const Duration(seconds: 12));
      _bleDevice = bleDev;

      await _connStateSub?.cancel();
      _connStateSub = bleDev.connectionState.listen((s) {
        final connected = s == fbp.BluetoothConnectionState.connected;
        _isConnected = connected;
        if (!connected) {
          _connectedDevice = null;
          _buzzerChar = null;
        }
        _connectionStateController.add(connected);
      });

      // Discover services & characteristics
      final services = await bleDev.discoverServices();
      int? battery;
      for (final svc in services) {
        for (final char in svc.characteristics) {
          final uuid = char.uuid.str.toLowerCase();
          if (uuid == buzzerCharacteristicUuid) {
            _buzzerChar = char;
          } else if (uuid == sosCharacteristicUuid && char.properties.notify) {
            await char.setNotifyValue(true);
            await _sosNotifySub?.cancel();
            _sosNotifySub = char.onValueReceived.listen((bytes) {
              if (bytes.isNotEmpty) {
                _sosTriggerController.add('wearable_button');
              }
            });
          } else if (uuid == batteryCharacteristicUuid) {
            if (char.properties.read) {
              final val = await char.read();
              if (val.isNotEmpty) {
                battery = val.first;
                _batteryController.add(battery);
              }
            }
            if (char.properties.notify) {
              await char.setNotifyValue(true);
              await _batteryNotifySub?.cancel();
              _batteryNotifySub = char.onValueReceived.listen((val) {
                if (val.isNotEmpty) _batteryController.add(val.first);
              });
            }
          }
        }
      }

      _isConnected = true;
      _connectedDevice = device.copyWith(
        isConnected: true,
        batteryLevel: battery ?? device.batteryLevel,
      );
      _connectionStateController.add(true);
      return true;
    } catch (e) {
      debugPrint('🔵 BLE connection failed: $e');
      _errorController.add('Failed to connect to ${device.name}: $e');
      return false;
    }
  }

  /// Disconnect from current device
  Future<void> disconnect() async {
    _simBatteryTimer?.cancel();
    await _sosNotifySub?.cancel();
    await _batteryNotifySub?.cancel();
    await _connStateSub?.cancel();

    if (!useSimulation && _bleDevice != null) {
      try {
        await _bleDevice!.disconnect();
      } catch (_) {}
    }

    _bleDevice = null;
    _buzzerChar = null;
    _isConnected = false;
    _connectedDevice = null;
    _connectionStateController.add(false);
  }

  /// Send SOS buzzer/vibration command to the wearable band
  Future<bool> triggerSosBuzzer() async {
    if (!_isConnected) return false;
    if (useSimulation) {
      debugPrint('🧪 [BLE-SIM] Simulated SOS buzzer triggered');
      return true;
    }
    final char = _buzzerChar;
    if (char == null) {
      debugPrint('🔵 Buzzer characteristic not found on connected device');
      return false;
    }
    try {
      await char.write([0x01], withoutResponse: !char.properties.write);
      return true;
    } catch (e) {
      debugPrint('🔵 Error writing SOS buzzer command: $e');
      return false;
    }
  }

  void _startSimBatteryMonitoring() {
    _simBatteryTimer?.cancel();
    _simBatteryTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (!_isConnected) {
        timer.cancel();
        return;
      }
      _batteryController.add(_connectedDevice?.batteryLevel ?? 85);
    });
  }

  /// Dispose resources
  void dispose() {
    _simBatteryTimer?.cancel();
    _scanSub?.cancel();
    _connStateSub?.cancel();
    _sosNotifySub?.cancel();
    _batteryNotifySub?.cancel();
    _connectionStateController.close();
    _devicesController.close();
    _batteryController.close();
    _sosTriggerController.close();
    _errorController.close();
  }
}
