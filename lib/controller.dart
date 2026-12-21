import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/link.dart';
import 'core/learning.dart';

class Rover extends ChangeNotifier {
  Rover(this.db) {
    load();
    timer = Timer.periodic(const Duration(milliseconds: 100), tick);
  }
  final SharedPreferences db;
  late Timer timer;
  Link link = Link();
  Pilot pilot = Pilot();
  Ghost sim = Ghost();
  bool ghost = false, online = false, busy = false, auto = false, armed = false;
  int seq = 0, rssi = 0, battery = 255, delay = -1, ack = -1, mode = 0;
  int motor = 0, invert = 0, action = 0, previous = -1, cycles = 0;
  double speed = .38, epsilon = .12;
  Offset stick = Offset.zero;
  Frame d = [0, 0, 0], trim = [0, 0, 0, 0];
  List<Map<String, dynamic>> events = [];
  final log = <String>[];
  final times = <int, int>{};
  String status = 'Disconnesso';
  int get now => DateTime.now().millisecondsSinceEpoch;
  int last = 0, testEnd = 0;
  bool get ready => ghost || online && now - last < 650 && ack >= 0;
  String get key => ghost ? 'ghost' : 'real';
  void load() {
    pilot = Pilot();
    final saved = db.getString(key);
    events = [];
    if (saved != null) {
      final m = jsonDecode(saved);
      pilot.q.setAll(0, List<int>.from(m['q']));
      events = List<Map<String, dynamic>>.from(m['events']);
      trim = List<int>.from(m['trim']);
      invert = m['invert'];
    } else {
      trim = [0, 0, 0, 0];
      invert = 0;
    }
  }

  void save() => db.setString(
    key,
    jsonEncode({
      'q': pilot.q,
      'events': events,
      'trim': trim,
      'invert': invert,
    }),
  );
  void trace(String line) {
    log.insert(0, line);
    if (log.length > 60) log.removeLast();
  }

  void reset() {
    stop();
    d = [0, 0, 0];
    rssi = 0;
    battery = 255;
    times.clear();
    update = 255;
    ack = delay = -1;
    mode = 0;
    log.clear();
  }

  void toggle() {
    if (online || busy) return;
    reset();
    ghost = !ghost;
    sim = Ghost();
    load();
    status = ghost ? 'Ghost' : 'Disconnesso';
    notifyListeners();
  }

  Future<void> connect() async {
    if (busy || ghost) return;
    if (online) {
      await disconnect();
      return;
    }
    reset();
    busy = true;
    status = 'Ricerca…';
    notifyListeners();
    final current = link = Link();
    try {
      await current.open(receive, () {
        if (current == link) disconnect('Link perso');
      });
      if (current != link) return;
      online = true;
      busy = false;
      last = now;
      status = 'BLE';
      notifyListeners();
    } catch (e) {
      if (current == link) await disconnect('BLE non disponibile', e);
    }
  }

  Future<void> disconnect([
    String message = 'Disconnesso',
    Object? error,
  ]) async {
    final old = link;
    reset();
    online = false;
    busy = true;
    link = Link();
    try {
      await old.close();
    } catch (e) {
      trace('$e');
    }
    if (error != null) trace('$error');
    busy = false;
    status = message;
    notifyListeners();
  }

  void stop() {
    armed = auto = false;
    stick = Offset.zero;
    previous = -1;
    motor = 0;
    if (online) send();
    notifyListeners();
  }

  void arm(bool autonomous) {
    stop();
    if (!ready || autonomous && d.contains(0)) return;
    auto = autonomous;
    armed = true;
    cycles = 0;
    decide();
    notifyListeners();
  }

  void test(int i) {
    stop();
    if (ready) {
      motor = i;
      testEnd = now + 400;
    }
  }

  int get x =>
      speed == 0 || !armed
          ? 0
          : auto
          ? (action == 1
              ? -40
              : action == 2
              ? 40
              : 0)
          : (stick.dx * speed * 100).round();
  int get y =>
      !armed
          ? 0
          : auto
          ? (action == 0 ? (speed * 45).round() : 0)
          : (-stick.dy * speed * 100).round();
  int get request =>
      armed && speed == 0
          ? 0
          : motor != 0
          ? 3
          : !armed
          ? 0
          : auto
          ? 2
          : 1;
  int update = 255;
  void send() {
    seq = (seq + 1) % 256;
    times[seq] = now;
    final p = [
      1,
      seq,
      request,
      x & 255,
      y & 255,
      ...trim.map((v) => v & 255),
      invert,
      motor != 0 ? motor : action,
      update,
      update < 81 ? pilot.q[update] & 255 : 0,
    ];
    trace('TX  #$seq  M$request  $x / $y');
    final current = link;
    current.write(p).catchError((Object e) {
      if (current == link && online) disconnect('Errore TX', e);
    });
  }

  void receive(Frame p) {
    if (p.length != 13 || p[0] != 1) {
      trace('RX  formato errato');
      return;
    }
    if (!times.containsKey(p[1]) || now - times[p[1]]! > 500) return;
    last = now;
    ack = p[1];
    mode = p[2];
    delay = last - (times[ack] ?? last);
    battery = p[9];
    d = List.generate(3, (i) => p[3 + i * 2] + 256 * p[4 + i * 2]);
    trace('RX  #$ack  M$mode  $d  ${delay}ms');
    if (p[11] == update && update < 81 && p[12] == (pilot.q[update] & 255)) {
      update = 255;
    }
    if (armed && auto && d.contains(0)) stop();
  }

  void decide() {
    if (!armed || d.contains(0) || speed == 0) {
      previous = -1;
      return;
    }
    final near = d.reduce((a, b) => a < b ? a : b);
    if (previous >= 0) {
      final hit = ghost && sim.impact;
      final reward =
          hit
              ? -30
              : near < 12
              ? -20
              : near < 22
              ? -8
              : action == 0
              ? 6
              : 3;
      final name =
          hit
              ? 'Urto simulato'
              : near < 12
              ? 'Distanza critica'
              : near < 22
              ? 'Quasi urto'
              : ['Avanzamento', 'Curva sinistra', 'Curva destra'][action];
      if (auto) {
        pilot.learn(previous, action, reward, d);
        update = previous * 3 + action;
      }
      events.insert(0, {
        'name': name,
        'd': d,
        'reward': reward,
        'time': DateTime.now().toIso8601String(),
        'auto': auto,
      });
      if (events.length > 200) events.removeLast();
      save();
    }
    action =
        auto
            ? pilot.choose(d, epsilon)
            : x.abs() > y.abs()
            ? (x < 0 ? 1 : 2)
            : 0;
    previous = auto || stick.distance > .1 ? pilot.state(d) : -1;
  }

  void tick(Timer t) {
    if (motor != 0 && now >= testEnd) stop();
    if (online) {
      if (now - last > 1800) {
        disconnect('Timeout BLE');
        return;
      }
      if (!ready && (armed || motor != 0)) stop();
      if (t.tick % 25 == 0) {
        final current = link;
        current.device!
            .readRssi()
            .then((v) {
              if (current == link) rssi = v;
            })
            .catchError((Object _) {});
      }
      send();
    } else if (ghost) {
      d = sim.step(x, y);
      mode = request;
      battery = 87;
      trace('SIM  M$mode  $d');
    } else {
      return;
    }
    if (armed && ++cycles % 5 == 0) decide();
    notifyListeners();
  }

  @override
  void dispose() {
    timer.cancel();
    link.close();
    super.dispose();
  }
}
