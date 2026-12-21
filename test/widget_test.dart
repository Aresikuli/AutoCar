import 'package:autocar/controller.dart';
import 'package:autocar/core/learning.dart';
import 'package:autocar/dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Penalità e scelta alternativa', () {
    final p = Pilot(), d = [60, 80, 40];
    final s = p.state(d);
    expect(p.choose(d, 0), 0);
    expect(p.learn(s, 0, -20, d), -6);
    expect(p.choose(d, 0), 1);
    expect(p.choose([90, 12, 30], 0), 1);
  });
  testWidgets('Ghost, STOP e memoria separata', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final db = await SharedPreferences.getInstance();
    final r = Rover(db);
    await tester.pumpWidget(MaterialApp(home: Dashboard(r)));
    await tester.tap(find.text('Ghost'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(r.d, [100, 55, 100]);
    await tester.tap(find.text('Autonoma RL'));
    await tester.pump();
    await tester.ensureVisible(find.text('Avvia guida autonoma'));
    await tester.pump();
    await tester.tap(find.text('Avvia guida autonoma'));
    await tester.pump(const Duration(seconds: 2));
    expect(r.events, isNotEmpty);
    await tester.tap(find.text('STOP  /  EMERGENZA'));
    expect(r.request, 0);
    expect([r.x, r.y], [0, 0]);
    await tester.pump();
    r.arm(false);
    await tester.pump();
    final pad = find.byIcon(Icons.gamepad_outlined).last;
    await tester.ensureVisible(pad);
    await tester.pump();
    final finger = await tester.startGesture(tester.getCenter(pad));
    await finger.moveBy(const Offset(0, -45));
    expect(r.y, greaterThan(0));
    await finger.up();
    expect(r.y, 0);
    r.toggle();
    expect(r.events, isEmpty);
    r.toggle();
    expect(r.events, isNotEmpty);
    await tester.pumpWidget(const SizedBox());
    r.dispose();
  });
}
