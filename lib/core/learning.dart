import 'dart:math';

typedef Frame = List<int>;

class Pilot {
  final q = List.filled(81, 0);
  final random = Random();
  int state(Frame d) => d.fold(
    0,
    (s, v) =>
        s * 3 +
        (v < 22
            ? 0
            : v < 55
            ? 1
            : 2),
  );
  int best(int s) =>
      [0, 1, 2].reduce((a, b) => q[s * 3 + a] >= q[s * 3 + b] ? a : b);
  int choose(Frame d, double epsilon) {
    final s = state(d);
    final a = random.nextDouble() < epsilon ? random.nextInt(3) : best(s);
    if (a == 0 && d[1] < 30 || a == 1 && d[0] < 20 || a == 2 && d[2] < 20) {
      return d[0] > d[2] ? 1 : 2;
    }
    return a;
  }

  int learn(int s, int a, int reward, Frame next) {
    final i = s * 3 + a, n = state(next);
    q[i] = (0.7 * q[i] + 0.3 * (reward + 0.8 * q[n * 3 + best(n)]))
        .round()
        .clamp(-100, 100);
    return q[i];
  }
}

class Ghost {
  double x = 100, y = 140, heading = -pi / 2;
  bool impact = false;
  bool wall(double a, double b) =>
      a <= 0 ||
      b <= 0 ||
      a >= 200 ||
      b >= 200 ||
      pow(a - 100, 2) + pow(b - 65, 2) <= 400 ||
      pow(a - 42, 2) + pow(b - 120, 2) <= 225;
  Frame step(int turn, int speed) {
    heading += turn * .0025;
    final a = x + cos(heading) * speed * .065,
        b = y + sin(heading) * speed * .065;
    impact = wall(a, b);
    if (!impact) {
      x = a;
      y = b;
    }
    return List.generate(3, (i) {
      final angle = heading + (i - 1) * pi / 2;
      for (int r = 1; r < 250; r++) {
        if (wall(x + r * cos(angle), y + r * sin(angle))) return r;
      }
      return 250;
    });
  }
}
