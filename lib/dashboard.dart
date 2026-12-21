import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'controller.dart';
import 'radar.dart';

class Dashboard extends StatefulWidget {
  const Dashboard(this.r, {super.key});
  final Rover r;
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  Rover get r => widget.r;
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat();
  int? pointer;
  int page = 0, selected = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) r.stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pulse.dispose();
    super.dispose();
  }

  Widget card(List<Widget> children) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: panel,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Colors.white10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
  Widget label(String s) => Text(
    s,
    style: const TextStyle(
      fontWeight: FontWeight.w700,
      letterSpacing: 1.3,
      fontSize: 12,
      color: Colors.white70,
    ),
  );
  Widget setting(String name, double v, ValueChanged<double> change) => Column(
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          label(name),
          Text('${(100 * v).round()}%', style: const TextStyle(color: mint)),
        ],
      ),
      Slider(value: v, onChanged: change),
    ],
  );
  Widget pad() {
    void move(Offset pos) {
      if (!r.armed || r.auto) return;
      final v = (pos - const Offset(79, 79)) / 56;
      r.stick =
          v.distance < .10
              ? Offset.zero
              : v.distance > 1
              ? v / v.distance
              : v;
    }

    void release() {
      r.stick = Offset.zero;
      if (r.online && r.armed && !r.auto) r.send();
    }

    return Center(
      child: RawGestureDetector(
        gestures: {
          if (r.armed)
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                  EagerGestureRecognizer.new,
                  (_) {},
                ),
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) {
            if (pointer == null && r.armed) {
              pointer = e.pointer;
              move(e.localPosition);
            }
          },
          onPointerMove: (e) {
            if (pointer == e.pointer) move(e.localPosition);
          },
          onPointerUp: (e) {
            if (pointer == e.pointer) {
              pointer = null;
              release();
            }
          },
          onPointerCancel: (e) {
            if (pointer == e.pointer) {
              pointer = null;
              release();
            }
          },
          child: Container(
            width: 158,
            height: 158,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xff0a131d),
              border: Border.all(color: Colors.white24),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                for (int i = 0; i < 4; i++)
                  RotatedBox(
                    quarterTurns: i,
                    child: const Align(
                      alignment: Alignment.topCenter,
                      child: Icon(
                        Icons.keyboard_arrow_up,
                        color: Colors.white38,
                      ),
                    ),
                  ),
                Transform.translate(
                  offset: r.stick * 54,
                  child: CircleAvatar(
                    radius: 25,
                    backgroundColor: r.armed ? mint : Colors.blueGrey,
                    child: const Icon(
                      Icons.gamepad_outlined,
                      color: Colors.black,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> drive() => [
    SegmentedButton<bool>(
      segments: const [
        ButtonSegment(
          value: false,
          label: Text('Manuale'),
          icon: Icon(Icons.gamepad_outlined),
        ),
        ButtonSegment(
          value: true,
          label: Text('Autonoma RL'),
          icon: Icon(Icons.route),
        ),
      ],
      selected: {r.auto},
      onSelectionChanged:
          r.ready
              ? (v) {
                if (v.first) {
                  r.stop();
                  setState(() => r.auto = true);
                } else {
                  r.stop();
                }
              }
              : null,
    ),
    const SizedBox(height: 10),
    card([
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          label('RADAR  /  150 CM'),
          Text(
            r.ready ? '● LIVE' : '○ OFFLINE',
            style: TextStyle(
              color: r.ready ? mint : Colors.white54,
              fontSize: 12,
            ),
          ),
        ],
      ),
      AnimatedBuilder(
        animation: pulse,
        builder: (_, __) => Scope(r.d, phase: r.ready ? pulse.value : 0),
      ),
    ]),
    if (!r.armed)
      FilledButton.icon(
        onPressed:
            r.ready && (!r.auto || !r.d.contains(0))
                ? () => r.arm(r.auto)
                : null,
        icon: const Icon(Icons.power_settings_new),
        label: Text(r.auto ? 'Avvia guida autonoma' : 'Abilita joystick'),
      ),
    if (r.auto && r.armed)
      Center(
        child: Text(
          ['↑ Avanti', '↰ Sinistra', '↱ Destra'][r.action],
          style: const TextStyle(fontSize: 24, color: mint),
        ),
      ),
    if (!r.auto) pad(),
    const SizedBox(height: 12),
    card([
      setting('VELOCITÀ', r.speed, (v) => setState(() => r.speed = v)),
      if (r.auto)
        setting(
          'ESPLORAZIONE',
          r.epsilon,
          (v) => setState(() => r.epsilon = v),
        ),
      if (r.auto) const Text('0% • usa la memoria    100% • sperimenta'),
    ]),
  ];
  List<Widget> replay() {
    final e = r.events;
    if (e.isEmpty) {
      return [
        card([
          const Text(
            'Nessuna manovra registrata. Prova Ghost e avvia la guida autonoma.',
          ),
        ]),
      ];
    }
    final item = e[selected.clamp(0, e.length - 1)];
    final score = e.fold<int>(0, (n, a) => n + (a['reward'] as int));
    return [
      card([
        label('REPLAY  /  ${e.length} EVENTI  •  Σ $score'),
        Scope(List<int>.from(item['d'])),
        Center(child: Text(item['name'])),
      ]),
      for (int i = 0; i < e.length; i++)
        ListTile(
          selected: i == selected,
          leading: Icon(Icons.timeline, color: e[i]['reward'] < 0 ? red : mint),
          title: Text(e[i]['name']),
          subtitle: Text(
            "${e[i]['time'].substring(0, 19).replaceAll('T', ' ')} · ${e[i]['auto'] ? 'RL' : 'Manuale'}",
          ),
          trailing: Text("${e[i]['reward']}"),
          onTap: () => setState(() => selected = i),
        ),
    ];
  }

  List<Widget> lab() => [
    card([
      label('DIAGNOSTICA  /  HC-SR04'),
      for (int i = 0; i < 3; i++)
        ListTile(
          title: Text(['SX • 41/42', 'FR • 47/48', 'DX • 36/37'][i]),
          trailing: Text(
            r.d[i] == 0 ? 'Nessun eco' : '${r.d[i]} cm',
            style: TextStyle(color: tone(r.d[i])),
          ),
        ),
    ]),
    const Text('Sollevare le ruote prima del test. Impulso al 25% per 400 ms.'),
    for (int i in [1, 3, 0, 2])
      card([
        label(
          'M${i + 1}  /  ${['POST SX', 'ANT SX', 'POST DX', 'ANT DX'][i]}  •  ${r.trim[i]}%',
        ),
        Slider(
          min: -25,
          max: 25,
          divisions: 50,
          value: r.trim[i].toDouble(),
          onChanged: (v) => setState(() => r.trim[i] = v.round()),
          onChangeEnd: (_) => r.save(),
        ),
        Row(
          children: [
            Switch(
              value: r.invert & (1 << i) != 0,
              onChanged:
                  (_) => setState(() {
                    r.invert ^= 1 << i;
                    r.save();
                  }),
            ),
            const Text('Inverti'),
            const Spacer(),
            OutlinedButton(
              onPressed:
                  r.online && r.ready && r.motor == 0
                      ? () => r.test(i + 1)
                      : null,
              child: const Text('Test'),
            ),
          ],
        ),
      ]),
  ];
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: r,
    builder:
        (_, __) => Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 12, 4),
                  child: Row(
                    children: [
                      const Icon(Icons.radar, color: mint, size: 30),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'AUTO CAR',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed:
                            r.busy || r.online
                                ? null
                                : () {
                                  selected = 0;
                                  r.toggle();
                                },
                        child: Text(r.ghost ? 'Esci Ghost' : 'Ghost'),
                      ),
                      IconButton.filledTonal(
                        tooltip:
                            r.online ? 'Disconnetti' : 'Connetti / riprova',
                        onPressed: r.busy || r.ghost ? null : r.connect,
                        icon: Icon(
                          r.online
                              ? Icons.bluetooth_connected
                              : Icons.bluetooth_searching,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 6,
                  ),
                  child: Wrap(
                    spacing: 16,
                    children: [
                      Text(
                        r.status,
                        style: TextStyle(color: r.ready ? mint : ice),
                      ),
                      Text('${r.rssi == 0 ? '—' : r.rssi} dBm'),
                      Text('BAT ${r.battery == 255 ? '—' : '${r.battery}%'}'),
                      Text(
                        r.armed ? 'ATTIVO' : 'FERMO',
                        style: TextStyle(
                          color: r.armed ? mint : Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    key: ValueKey(page),
                    padding: const EdgeInsets.all(14),
                    children: switch (page) {
                      0 => drive(),
                      1 => replay(),
                      2 => lab(),
                      _ => [
                        label(
                          'PACKET MONITOR  /  ACK #${r.ack}  •  ${r.delay < 0 ? '—' : r.delay} ms',
                        ),
                        const SizedBox(height: 12),
                        for (final line in r.log)
                          Text(
                            line,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              height: 1.7,
                              color: line.startsWith('TX') ? ice : mint,
                            ),
                          ),
                      ],
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: red,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: r.stop,
                      icon: const Icon(Icons.stop_circle_outlined),
                      label: const Text(
                        'STOP  /  EMERGENZA',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            height: 66,
            selectedIndex: page,
            onDestinationSelected: (i) {
              r.stop();
              setState(() => page = i);
            },
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.explore_outlined),
                label: 'Guida',
              ),
              NavigationDestination(icon: Icon(Icons.history), label: 'Replay'),
              NavigationDestination(icon: Icon(Icons.tune), label: 'Assetto'),
              NavigationDestination(
                icon: Icon(Icons.terminal),
                label: 'Console',
              ),
            ],
          ),
        ),
  );
}
