import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../posts/posts.dart' show LiveName;
import '../profile/user_profile_screen.dart' show LivePhoto;
import 'arcade_games.dart';
import 'board_games.dart';
import 'chess_screen.dart';
import 'how_to_play.dart';
import 'target_games.dart';
import 'turn_games.dart';

CollectionReference<Map<String, dynamic>> get _games =>
    FirebaseFirestore.instance.collection('games');

String get _me => FirebaseAuth.instance.currentUser!.uid;

// Table size in "table units". The phone scales it to fit.
const double _w = 100, _h = 200, _r = 2.6, _rail = 6, _step = 1 / 240;

const List<Offset> _pockets = [
  Offset(0, 0),
  Offset(_w, 0),
  Offset(0, _h / 2),
  Offset(_w, _h / 2),
  Offset(0, _h),
  Offset(_w, _h),
];

class _Ball {
  double x, y;
  double vx = 0, vy = 0;
  bool potted;

  _Ball(this.x, this.y, [this.potted = false]);

  Offset get at => Offset(x, y);
}

// Saved as 32 numbers: x and y of each ball. -1 means potted.
List<_Ball> _read(List<dynamic> saved) => [
      for (var i = 0; i < 16; i++)
        _Ball(
          (saved[i * 2] as num).toDouble(),
          (saved[i * 2 + 1] as num).toDouble(),
          (saved[i * 2] as num) < 0,
        ),
    ];

double _short(double v) => (v * 100).roundToDouble() / 100;

List<double> _save(List<_Ball> balls) => [
      for (final ball in balls) ...[
        ball.potted ? -1 : _short(ball.x),
        ball.potted ? -1 : _short(ball.y),
      ],
    ];

// Ball 0 is white, 1-7 solids, 8 black, 9-15 stripes
List<double> _rack() {
  final balls = List.generate(16, (_) => _Ball(0, 0));
  balls[0]
    ..x = _w / 2
    ..y = _h * 0.75;

  const order = [1, 9, 2, 10, 8, 3, 11, 4, 12, 5, 13, 6, 14, 7, 15];
  var next = 0;
  for (var row = 0; row < 5; row++) {
    for (var i = 0; i <= row; i++) {
      balls[order[next]]
        ..x = _w / 2 + (i - row / 2) * (_r * 2 + 0.05)
        ..y = _h * 0.28 - row * _r * 1.75;
      next++;
    }
  }
  return _save(balls);
}

// Makes a new room. The person who creates it breaks first.
Future<String> createPoolGame(String opponent) async {
  final game = _games.doc();
  await game.set({
    'type': 'pool',
    'players': [_me, opponent],
    'status': 'waiting',
    'moves': <String>[],
    'winner': '',
    'reason': '',
    'turn': _me,
    'shot': 0,
    'balls': _rack(),
    'solids': '',
    'foul': false,
    'updatedAt': FieldValue.serverTimestamp(),
  });
  return game.id;
}

// ---------------- BALL MOVEMENT ----------------

class _Sim {
  final List<_Ball> balls;
  final List<int> potted = []; // in the order they went in
  int? firstHit; // first ball the white one touched

  _Sim(this.balls);

  void strike(double angle, double power) {
    final speed = 60 + power * 360;
    balls[0]
      ..vx = cos(angle) * speed
      ..vy = sin(angle) * speed;
  }

  bool get moving => balls.any((b) => !b.potted && (b.vx != 0 || b.vy != 0));

  void step() {
    for (var i = 0; i < 16; i++) {
      final ball = balls[i];
      if (ball.potted) continue;

      final speed = sqrt(ball.vx * ball.vx + ball.vy * ball.vy);
      if (speed == 0) continue;
      ball.x += ball.vx * _step;
      ball.y += ball.vy * _step;

      // The cloth slows the ball down
      final slower = speed - (28 + speed * 0.55) * _step;
      final keep = slower < 2 ? 0.0 : slower / speed;
      ball.vx *= keep;
      ball.vy *= keep;

      var nearPocket = false;
      var fell = false;
      for (final pocket in _pockets) {
        final far = (ball.at - pocket).distance;
        if (far < 5.4) fell = true;
        if (far < 7.4) nearPocket = true;
      }
      if (nearPocket &&
          (ball.x < 0 || ball.x > _w || ball.y < 0 || ball.y > _h)) {
        fell = true;
      }
      if (fell) {
        ball
          ..potted = true
          ..vx = 0
          ..vy = 0;
        potted.add(i);
        continue;
      }

      // Cushions
      if (!nearPocket) {
        if (ball.x < _r && ball.vx < 0 || ball.x > _w - _r && ball.vx > 0) {
          ball.vx *= -0.78;
          ball.x = ball.x < _r ? _r : _w - _r;
        }
        if (ball.y < _r && ball.vy < 0 || ball.y > _h - _r && ball.vy > 0) {
          ball.vy *= -0.78;
          ball.y = ball.y < _r ? _r : _h - _r;
        }
      }
    }

    // Balls hitting each other
    for (var i = 0; i < 16; i++) {
      for (var j = i + 1; j < 16; j++) {
        final a = balls[i], b = balls[j];
        if (a.potted || b.potted) continue;

        final dx = b.x - a.x, dy = b.y - a.y;
        final gap = sqrt(dx * dx + dy * dy);
        if (gap >= _r * 2 || gap == 0) continue;

        if (i == 0) firstHit ??= j;

        final nx = dx / gap, ny = dy / gap;
        final push = (_r * 2 - gap) / 2;
        a.x -= nx * push;
        a.y -= ny * push;
        b.x += nx * push;
        b.y += ny * push;

        final closing = (a.vx - b.vx) * nx + (a.vy - b.vy) * ny;
        if (closing <= 0) continue;
        final hit = closing * 0.98;
        a.vx -= hit * nx;
        a.vy -= hit * ny;
        b.vx += hit * nx;
        b.vy += hit * ny;
      }
    }
  }

  void finish() {
    for (var i = 0; i < 240 * 30 && moving; i++) {
      step();
    }
  }
}

bool _isSolid(int n) => n >= 1 && n <= 7;
bool _isStripe(int n) => n >= 9;

// Puts the white or black ball back on an empty spot
void _respot(List<_Ball> balls, int n, double y) {
  var x = _w / 2;
  var spot = y;
  bool taken() => balls.indexed.any((other) =>
      other.$1 != n &&
      !other.$2.potted &&
      (other.$2.at - Offset(x, spot)).distance < _r * 2);
  while (taken() && spot < _h - _r) {
    spot += 1;
  }
  balls[n]
    ..potted = false
    ..x = x
    ..y = spot;
}

// ---------------- SCREEN ----------------

class PoolScreen extends StatefulWidget {
  final String gameId;

  const PoolScreen({super.key, required this.gameId});

  @override
  State<PoolScreen> createState() => _PoolScreenState();
}

class _PoolScreenState extends State<PoolScreen>
    with SingleTickerProviderStateMixin {
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;
  late final Ticker _ticker;

  Map<String, dynamic>? _data;
  List<_Ball> _balls = [];
  _Sim? _sim; // set while balls are rolling
  Duration _last = Duration.zero;
  double _owed = 0;
  int _shown = -1;

  double _angle = -pi / 2;
  double _power = 0.6;
  bool _holding = false; // moving the white ball
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _sub = _games.doc(widget.gameId).snapshots().listen(
      _incoming,
      onError: (_) {
        if (mounted) setState(() => _failed = true);
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  void _incoming(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data();
    if (data == null || !mounted) return;
    final shot = (data['shot'] as num?)?.toInt() ?? 0;

    setState(() {
      _data = data;
      if (_shown == -1) {
        _balls = _read(data['balls'] as List);
      } else if (shot != _shown) {
        final last = data['last'] as Map<String, dynamic>?;
        if (shot == _shown + 1 && last != null) {
          // Show the friend's shot rolling
          _balls[0]
            ..potted = false
            ..x = (last['x'] as num).toDouble()
            ..y = (last['y'] as num).toDouble();
          _roll((last['angle'] as num).toDouble(),
              (last['power'] as num).toDouble());
        } else {
          _stop();
          _balls = _read(data['balls'] as List);
        }
      }
      _shown = shot;
    });
  }

  void _roll(double angle, double power) {
    _stop();
    _sim = _Sim(_balls)..strike(angle, power);
    _last = Duration.zero;
    _owed = 0;
    _ticker.start();
  }

  void _stop() {
    _ticker.stop();
    _sim = null;
  }

  void _tick(Duration now) {
    final sim = _sim;
    if (sim == null) return;
    _owed += min((now - _last).inMicroseconds / 1e6, 0.05);
    _last = now;

    setState(() {
      while (_owed >= _step && sim.moving) {
        sim.step();
        _owed -= _step;
      }
      if (!sim.moving) {
        _stop();
        // Use the saved positions so both phones match exactly
        _balls = _read(_data!['balls'] as List);
      }
    });
  }

  // ----- playing a shot -----

  void _shoot() {
    final data = _data!;
    final players = List<String>.from(data['players'] as List);
    final other = players[0] == _me ? players[1] : players[0];
    final shot = (data['shot'] as num).toInt();
    var solids = data['solids'] as String? ?? '';

    final start = {
      'angle': _angle,
      'power': _power,
      'x': _short(_balls[0].x),
      'y': _short(_balls[0].y),
    };

    // Work out the result first, then animate it
    final copy = _read(_save(_balls));
    final sim = _Sim(copy)..strike(_angle, _power);
    sim.finish();

    final open = solids.isEmpty;
    final mineIsSolid = solids == _me;
    bool mine(int n) => mineIsSolid ? _isSolid(n) : _isStripe(n);
    final cleared = !open &&
        !List.generate(16, (n) => n).any((n) => mine(n) && !_balls[n].potted);

    final hit = sim.firstHit;
    final foul = sim.potted.contains(0) ||
        hit == null ||
        (open ? hit == 8 : (cleared ? hit != 8 : !mine(hit)));

    var status = 'playing';
    var winner = '';
    var reason = '';
    var keepTurn = false;

    if (sim.potted.contains(8)) {
      if (shot == 0) {
        _respot(copy, 8, _h * 0.28);
      } else {
        status = 'over';
        winner = cleared && !foul ? _me : other;
        reason = cleared && !foul ? 'black ball' : 'black ball too early';
      }
    }

    final others = sim.potted.where((n) => n != 0 && n != 8).toList();
    if (!foul && others.isNotEmpty) {
      if (open) {
        solids = _isSolid(others.first) ? _me : other;
        keepTurn = true;
      } else {
        keepTurn = others.any(mine);
      }
    }

    if (copy[0].potted) _respot(copy, 0, _h * 0.75);

    final update = <String, dynamic>{
      'balls': _save(copy),
      'last': start,
      'shot': shot + 1,
      'turn': keepTurn ? _me : other,
      'solids': solids,
      'foul': foul,
      'status': status,
      'winner': winner,
      'reason': reason,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    setState(() {
      _shown = shot + 1;
      _data = {...data, ...update};
      _balls = _read(_save(_balls)); // same numbers as the other phone
      _roll(_angle, _power);
    });

    _games.doc(widget.gameId).update(update).catchError((Object e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('8 Pool: $e')));
      setState(() {
        _stop();
        _data = data;
        _balls = _read(data['balls'] as List);
        _shown = shot;
      });
    });
  }

  Future<void> _update(Map<String, dynamic> data) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _games.doc(widget.gameId).update({
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('8 Pool: $e')));
    }
  }

  Future<void> _resign(String opponent) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Resign this game?'),
        content: const Text('It will count as a loss.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Resign'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await _update({
      'status': 'over',
      'winner': opponent,
      'reason': 'resigned',
    });
  }

  // ----- touching the table -----

  void _touch(Offset spot, bool starting, bool ballInHand) {
    final cue = _balls[0];
    if (starting) {
      _holding = ballInHand && (spot - cue.at).distance < _r * 3;
    }

    setState(() {
      if (_holding) {
        final to = Offset(
          spot.dx.clamp(_r, _w - _r),
          spot.dy.clamp(_r, _h - _r),
        );
        final free = !_balls.skip(1).any(
              (b) => !b.potted && (b.at - to).distance < _r * 2,
            );
        final clear = _pockets.every((p) => (p - to).distance > 9);
        if (free && clear) {
          cue
            ..x = to.dx
            ..y = to.dy;
        }
      } else {
        _angle = atan2(spot.dy - cue.y, spot.dx - cue.x);
      }
    });
  }

  Widget _table(bool canShoot, bool ballInHand) {
    return AspectRatio(
      aspectRatio: (_w + _rail * 2) / (_h + _rail * 2),
      child: LayoutBuilder(
        builder: (context, box) {
          final scale = box.maxWidth / (_w + _rail * 2);
          Offset spot(Offset finger) =>
              finger / scale - const Offset(_rail, _rail);

          return GestureDetector(
            onTapDown: canShoot
                ? (d) => _touch(spot(d.localPosition), true, ballInHand)
                : null,
            onPanStart: canShoot
                ? (d) => _touch(spot(d.localPosition), true, ballInHand)
                : null,
            onPanUpdate: canShoot
                ? (d) => _touch(spot(d.localPosition), false, ballInHand)
                : null,
            child: CustomPaint(
              size: Size.infinite,
              painter: _TablePainter(_balls, canShoot ? _angle : null),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        title: const Text('8 Pool'),
      ),
      body: _failed
          ? const Center(child: Text('Could not open this game'))
          : data == null
              ? const Center(
                  child: CircularProgressIndicator(color: Colors.black),
                )
              : SafeArea(child: _game(data)),
    );
  }

  Widget _game(Map<String, dynamic> data) {
    final players = List<String>.from(data['players'] as List);
    final host = players[0] == _me;
    final opponent = host ? players[1] : players[0];
    final status = data['status'] as String;
    final rolling = _sim != null;
    final playing = status == 'playing';
    final myTurn = playing && !rolling && data['turn'] == _me;
    final ballInHand = myTurn && data['foul'] == true;
    final solids = data['solids'] as String? ?? '';

    String message;
    if (rolling) {
      message = 'Balls rolling…';
    } else if (status == 'waiting') {
      message = host ? 'Waiting for your friend to join…' : 'You are invited';
    } else if (status == 'cancelled') {
      message = 'This game was cancelled';
    } else if (playing) {
      message = myTurn ? 'Your turn' : "Friend's turn";
      if (ballInHand) message = 'Foul! Drag the white ball anywhere';
    } else {
      final why = data['reason'] as String? ?? '';
      message = data['winner'] == _me ? 'You won 🎉 ($why)' : 'You lost ($why)';
    }

    final group = solids.isEmpty
        ? 'Table is open'
        : solids == _me
            ? 'You: solids (1-7)'
            : 'You: stripes (9-15)';

    return Column(
      children: [
        ListTile(
          dense: true,
          leading: LivePhoto(uid: opponent),
          title: LiveName(
            uid: opponent,
            fallback: 'Friend',
            builder: (name) => Text(
              name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          subtitle: Text(group),
          trailing: playing
              ? TextButton(
                  onPressed: rolling ? null : () => _resign(opponent),
                  child: const Text(
                    'Resign',
                    style: TextStyle(color: Colors.red),
                  ),
                )
              : null,
        ),
        Expanded(child: Center(child: _table(myTurn, ballInHand))),
        Padding(
          padding: const EdgeInsets.all(6),
          child: Text(
            message,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        if (status == 'waiting' && !host)
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.black),
            onPressed: () => _update({'status': 'playing'}),
            child: const Text('Join game'),
          ),
        if (status == 'waiting')
          TextButton(
            onPressed: () => _update({'status': 'cancelled'}),
            child: Text(host ? 'Cancel room' : 'Decline'),
          ),
        if (playing)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Row(
              children: [
                const Text('Power'),
                Expanded(
                  child: Slider(
                    value: _power,
                    min: 0.05,
                    activeColor: Colors.black,
                    onChanged:
                        myTurn ? (v) => setState(() => _power = v) : null,
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.black),
                  onPressed: myTurn ? _shoot : null,
                  child: const Text('Shoot'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ---------------- DRAWING ----------------

class _TablePainter extends CustomPainter {
  final List<_Ball> balls;
  final double? aim;

  _TablePainter(this.balls, this.aim);

  static const _colors = [
    Color(0xFFF2C200),
    Color(0xFF1550C8),
    Color(0xFFD52B1E),
    Color(0xFF6A1B9A),
    Color(0xFFEF6C00),
    Color(0xFF1B7F3B),
    Color(0xFF7B1F2B),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / (_w + _rail * 2);
    canvas.scale(scale);

    final paint = Paint()..color = const Color(0xFF151515);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, _w + _rail * 2, _h + _rail * 2),
        const Radius.circular(9),
      ),
      paint,
    );

    canvas.translate(_rail, _rail);
    paint.color = const Color(0xFF1F7A54);
    canvas.drawRect(const Rect.fromLTWH(0, 0, _w, _h), paint);

    paint.color = Colors.black;
    for (final pocket in _pockets) {
      canvas.drawCircle(pocket, 5.4, paint);
    }

    if (aim != null && !balls[0].potted) _drawAim(canvas, aim!);

    for (var n = 0; n < balls.length; n++) {
      if (!balls[n].potted) _drawBall(canvas, n, balls[n].at);
    }
  }

  void _drawAim(Canvas canvas, double angle) {
    final from = balls[0].at;
    final way = Offset(cos(angle), sin(angle));

    // Stop the line at the first ball or cushion
    var end = from;
    for (var d = 1.0; d < 230; d += 1) {
      end = from + way * d;
      final wall = end.dx < _r ||
          end.dx > _w - _r ||
          end.dy < _r ||
          end.dy > _h - _r;
      final ball = balls.skip(1).any(
            (b) => !b.potted && (b.at - end).distance < _r * 2,
          );
      if (wall || ball) break;
    }

    final line = Paint()
      ..color = Colors.white70
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    canvas.drawLine(from, end, line);
    canvas.drawCircle(end, _r, line);

    // Cue stick
    final stick = Paint()
      ..color = const Color(0xFFD7A86E)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(from - way * (_r + 2), from - way * (_r + 40), stick);
  }

  void _drawBall(Canvas canvas, int n, Offset at) {
    final paint = Paint();
    final circle = Rect.fromCircle(center: at, radius: _r);

    if (n == 0 || _isStripe(n)) {
      paint.color = Colors.white;
    } else {
      paint.color = n == 8 ? Colors.black : _colors[n - 1];
    }
    canvas.drawCircle(at, _r, paint);

    if (_isStripe(n)) {
      canvas.save();
      canvas.clipPath(Path()..addOval(circle));
      paint.color = _colors[n - 9];
      canvas.drawRect(
        Rect.fromCenter(center: at, width: _r * 2, height: _r * 1.15),
        paint,
      );
      canvas.restore();
    }

    if (n == 0) return;
    paint.color = Colors.white;
    canvas.drawCircle(at, _r * 0.5, paint);

    final label = TextPainter(
      text: TextSpan(
        text: '$n',
        style: const TextStyle(
          color: Colors.black,
          fontSize: 2,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    label.paint(canvas, at - Offset(label.width / 2, label.height / 2));
  }

  @override
  bool shouldRepaint(_TablePainter old) => true;
}

// ---------------- OPEN ANY GAME FROM AN INVITE ----------------

class GameScreen extends StatelessWidget {
  final String gameId;

  const GameScreen({super.key, required this.gameId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: _games.doc(gameId).get(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        if (data == null) {
          return Scaffold(
            backgroundColor: Colors.white,
            appBar: AppBar(backgroundColor: Colors.white),
            body: Center(
              child: snapshot.hasError
                  ? const Text('Could not open this game')
                  : const CircularProgressIndicator(color: Colors.black),
            ),
          );
        }
        final Widget game = switch (data['type']) {
          'pool' => PoolScreen(gameId: gameId),
          'archery' || 'basketball' => TargetGameScreen(gameId: gameId),
          'tictactoe' || 'whot' || 'crazy8' => TurnGameScreen(gameId: gameId),
          'ludo' || 'ayo' || 'draughts' => BoardGameScreen(gameId: gameId),
          'four' || 'penalty' || 'darts' || 'golf' =>
            ArcadeGameScreen(gameId: gameId),
          _ => ChessScreen(gameId: gameId),
        };

        // A "How to play" button on top of every game
        return Stack(
          children: [
            game,
            Positioned(
              top: MediaQuery.of(context).padding.top + 4,
              right: 4,
              child: Material(
                color: Colors.transparent,
                child: IconButton(
                  icon: Icon(
                    Icons.help_outline,
                    // white on the dark game screens
                    color: const [
                      'archery',
                      'basketball',
                      'four',
                      'penalty',
                      'darts',
                      'golf',
                    ].contains(data['type'])
                        ? Colors.white
                        : Colors.black,
                  ),
                  onPressed: () =>
                      showHowToPlay(context, data['type'] as String),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
