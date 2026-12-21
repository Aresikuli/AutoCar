import 'dart:async';
import 'dart:io';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

class Link {
  static Guid id(int n) => Guid('bdfe000$n-a6da-47dd-a014-e9fa31b0c517');
  BluetoothDevice? device;
  BluetoothCharacteristic? tx;
  StreamSubscription? rx, status;
  Future<void> open(
    void Function(List<int>) receive,
    void Function() lost,
  ) async {
    if (Platform.isAndroid) {
      await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
      ].request();
    }
    await FlutterBluePlus.adapterState
        .where((v) => v == BluetoothAdapterState.on)
        .first
        .timeout(const Duration(seconds: 8));
    await FlutterBluePlus.startScan(
      withServices: [id(1)],
      timeout: const Duration(seconds: 8),
    );
    final found = FlutterBluePlus.scanResults
        .expand((r) => r)
        .first
        .timeout(const Duration(seconds: 9));
    device = (await found).device;
    await FlutterBluePlus.stopScan();
    final d = device!;
    await d.connect(timeout: const Duration(seconds: 8), mtu: null);
    status = d.connectionState.listen((s) {
      if (s == BluetoothConnectionState.disconnected) lost();
    });
    final service = (await d.discoverServices()).firstWhere(
      (s) => s.uuid == id(1),
    );
    tx = service.characteristics.firstWhere((c) => c.uuid == id(2));
    final notify = service.characteristics.firstWhere((c) => c.uuid == id(3));
    rx = notify.onValueReceived.listen(receive);
    await notify.setNotifyValue(true);
  }

  Future<void> write(List<int> data) => tx!.write(data, withoutResponse: true);
  Future<void> close() async {
    await status?.cancel();
    await rx?.cancel();
    await device?.disconnect();
    tx = null;
  }
}
