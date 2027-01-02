import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../posts/posts.dart' show LiveName;
import '../profile/user_profile_screen.dart' show LivePhoto;

// Archery and Basketball: 5 shots each, taking turns.

CollectionReference<Map<String, dynamic>> get _games =>
    FirebaseFirestore.instance.collection('games');

String get _me => FirebaseAuth.instance.currentUser!.uid;

const int _shots = 10; // 5 each
const double _w = 100, _h = 160; // picture size, scaled to the phone
const double _step = 1 / 120;
const Offset _target = Offset(50, 72);
const double _ring = 15; // size of the archery target

Future<String> createTargetGame(String type, String opponent) async {
  final game = _games.doc();
  await game.set({
    'type': type, // 'archery' or 'basketball'
    'players': [_me, opponent],
    'status': 'waiting',
    'moves': <String>[], // each shot is "points,a,b"
    'winner': '',
    'reason': '',
    'updatedAt': FieldValue.serverTimestamp(),
  });
  return game.id;
}

// The wind is the same for both players in the same round
Offset _wind(String gameId, int round) {
  final seed = gameId.codeUnits.fold(0, (a, b) => a + b) + round * 97;
  return Offset((seed % 19) - 9.0, ((seed ~/ 7) % 9) - 4.0);
}

// Where the player stands in each round (0 is the middle)
double _startX(int round) => const [0.0, -10.0, 10.0, -14.0, 14.0][round % 5];

int _points(String shot) => int.tryParse(shot.split(',')[0]) ?? 0;

Offset _values(String shot) {
  final parts = shot.split(',');
  return Offset(double.parse(parts[1]), double.parse(parts[2]));
}

// ---------------- BASKETBALL MOVEMENT ----------------

// x is left/right, h is height, z is how far away from you
Offset _project(double x, double h, double z) {
  final s = 160 / (z + 60);
  return Offset(50 + x * s, 70 - (h - 40) * s);
}

class _Flight {
  static const rimH = 58.0, rimZ = 100.0, rimSize = 11.0, radius = 4.5;
  static const boardZ = 113.0;

  double x, h = 14.5, z = 0;
  late double vx, vh, vz;
  double time = 0;
  bool scored = false;

  // aim is the sideways direction of the swipe, drag is how long it was
  _Flight(this.x, double aim, double drag) {
    final power = 1 + (drag - 55) * 0.009;
    final toHoop = -x * 0.031; // the swipe that points at the hoop
    vx = (toHoop + (aim - toHoop) * 2) * 32 / 1.3;
    vh = 176.5 * power;
    vz = 100 * power / 1.3;
  }

  bool get done => time > 2.8 || (h <= 5 && vh < 0);

  void step() {
    time += _step;
    final beforeH = h, beforeZ = z;
    vh -= 220 * _step;
    x += vx * _step;
    h += vh * _step;
    z += vz * _step;

    // Backboard
    if (z > boardZ - radius &&
        beforeZ <= boardZ - radius &&
        x.abs() < 24 &&
        h > 52 &&
        h < 86) {
      z = boardZ - radius;
      vz = -vz * 0.45;
    }

    // The rim
    final flat = sqrt(x * x + (z - rimZ) * (z - rimZ));
    if (flat > 0) {
      final rx = x / flat * rimSize, rz = rimZ + (z - rimZ) / flat * rimSize;
      final dx = x - rx, dh = h - rimH, dz = z - rz;
      final far = sqrt(dx * dx + dh * dh + dz * dz);
      if (far < radius + 0.6 && far > 0) {
        final ox = dx / far, oh = dh / far, oz = dz / far;
        x = rx + ox * (radius + 0.6);
        h = rimH + oh * (radius + 0.6);
        z = rz + oz * (radius + 0.6);
        final into = vx * ox + vh * oh + vz * oz;
        if (into < 0) {
          vx -= ox * into * 1.55;
          vh -= oh * into * 1.55;
          vz -= oz * into * 1.55;
        }
      }
    }

    // Through the hoop from above
    final inside = sqrt(x * x + (z - rimZ) * (z - rimZ)) < rimSize - 1.5;
    if (!scored && beforeH >= rimH && h < rimH && inside) {
      scored = true;
      vx *= 0.15; // the net catches it
      vz *= 0.15;
      vh *= 0.5;
    }
  }
}

// ---------------- SCREEN ----------------

class TargetGameScreen extends StatefulWidget {
  final String gameId;

  const TargetGameScreen({super.key, required this.gameId});

  @override
  State<TargetGameScreen> createState() => _TargetGameScreenState();
}

class _TargetGameScreenState extends State<TargetGameScreen>
    with SingleTickerProviderStateMixin {
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;
  late final Ticker _ticker;

  Map<String, dynamic>? _data;
  bool _failed = false;
  int _seen = -1; // shots already shown

  Duration _now = Duration.zero;
  Duration _last = Duration.zero;
  double _clock = 0; // for the shaking aim
  double _owed = 0;

  _Flight? _flight; // basketball in the air
  Offset? _arrowTo; // arrow in the air
  double _arrowTime = 0;

  Offset? _finger; // while aiming
  Offset? _pullStart;

  bool get _basket => _data?['type'] == 'basketball';
  bool get _busy => _flight != null || _arrowTo != null;

  List<String> get _moves =>
      List<String>.from(_data?['moves'] as List? ?? const []);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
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
    setState(() {
      _data = data;
      final moves = _moves;
      // Show the friend's new shot
      if (_seen != -1 && moves.length == _seen + 1) {
        _animate(moves.last, (moves.length - 1) ~/ 2);
      }
      _seen = moves.length;
    });
  }

  void _animate(String shot, int round) {
    if (_basket) {
      final v = _values(shot);
      _flight = _Flight(_startX(round), v.dx, v.dy);
      _owed = 0;
    } else {
      _arrowTo = _values(shot);
      _arrowTime = 0;
    }
  }

  void _tick(Duration elapsed) {
    final passed = min((elapsed - _last).inMicroseconds / 1e6, 0.05);
    _last = elapsed;
    _now = elapsed;

    // Only redraw when something is moving
    if (!_busy && (_finger == null || _basket)) return;

    setState(() {
      _clock = _now.inMicroseconds / 1e6;

      final flight = _flight;
      if (flight != null) {
        _owed += passed;
        while (_owed >= _step && !flight.done) {
          flight.step();
          _owed -= _step;
        }
        if (flight.done) _flight = null;
      }

      if (_arrowTo != null) {
        _arrowTime += passed;
        if (_arrowTime > 0.6) _arrowTo = null;
      }
    });
  }

  // ----- aiming and shooting -----

  // The archery sight sits above the finger and never stays still
  Offset _sight() =>
      _finger! -
      const Offset(0, 34) +
      Offset(sin(_clock * 2.3) * 3.2, cos(_clock * 3.1) * 2.6);

  // Swipe up: how long is the power, how tilted is the direction
  Offset _swipe() {
    final pull = _pullStart! - _finger!;
    final drag = min(90.0, max(0.0, pull.dy));
    final aim = pull.dy <= 0 ? 0.0 : (-pull.dx / pull.dy).clamp(-2.0, 2.0);
    return Offset(aim.toDouble(), drag);
  }

  // The finger can be low down while the sight stays near the target
  void _release() {
    final finger = _finger;
    if (finger == null) return;
    final moves = _moves;
    final round = moves.length ~/ 2;

    String shot;
    if (_basket) {
      final swipe = _swipe();
      final aim = (swipe.dx * 1000).roundToDouble() / 1000;
      final drag = (swipe.dy * 10).roundToDouble() / 10;
      if (drag < 20) {
        setState(() => _finger = null); // too weak, not a shot
        return;
      }
      final test = _Flight(_startX(round), aim, drag);
      while (!test.done) {
        test.step();
      }
      final worth = _startX(round).abs() >= 14 ? 3 : 2;
      shot = '${test.scored ? worth : 0},$aim,$drag';
    } else {
      final hit = _sight() + _wind(widget.gameId, round) * 0.5;
      final x = (hit.dx * 10).roundToDouble() / 10;
      final y = (hit.dy * 10).roundToDouble() / 10;
      final far = (Offset(x, y) - _target).distance;
      shot = '${far >= _ring ? 0 : 10 - far ~/ (_ring / 10)},$x,$y';
    }
    _send(shot, round);
  }

  void _send(String shot, int round) {
    final before = _data!;
    final players = List<String>.from(before['players'] as List);
    final moves = [..._moves, shot];
    final over = moves.length >= _shots;

    var winner = '';
    if (over) {
      final first = _total(moves, 0), second = _total(moves, 1);
      if (first != second) winner = players[first > second ? 0 : 1];
    }

    final update = <String, dynamic>{
      'moves': moves,
      'status': over ? 'over' : 'playing',
      'winner': winner,
      'reason': over ? 'score' : '',
      'updatedAt': FieldValue.serverTimestamp(),
    };

    setState(() {
      _finger = null;
      _seen = moves.length;
      _data = {...before, ...update};
      _animate(shot, round);
    });

    _games.doc(widget.gameId).update(update).catchError((Object e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Game: $e')));
      setState(() {
        _data = before;
        _seen = moves.length - 1;
        _flight = null;
        _arrowTo = null;
      });
    });
  }

  int _total(List<String> moves, int player) {
    var sum = 0;
    for (var i = player; i < moves.length; i += 2) {
      sum += _points(moves[i]);
    }
    return sum;
  }

  Future<void> _update(Map<String, dynamic> data) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _games.doc(widget.gameId).update({
        ...data,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Game: $e')));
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

  // ----- screen -----

  @override
  Widget build(BuildContext context) {
    final data = _data;

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          data == null
              ? 'Game'
              : _basket
                  ? 'Basketball'
                  : 'Archery',
        ),
      ),
      body: _failed
          ? const Center(
              child: Text(
                'Could not open this game',
                style: TextStyle(color: Colors.white),
              ),
            )
          : data == null
              ? const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                )
              : SafeArea(child: _game(data)),
    );
  }

  Widget _game(Map<String, dynamic> data) {
    final players = List<String>.from(data['players'] as List);
    final host = players[0] == _me;
    final mySide = host ? 0 : 1;
    final opponent = players[1 - mySide];
    final status = data['status'] as String;
    final moves = _moves;
    final playing = status == 'playing';
    final myTurn = playing && !_busy && players[moves.length % 2] == _me;

    // The shot being watched or the next one
    final round = _busy
        ? max(0, moves.length - 1) ~/ 2
        : min(moves.length, _shots - 1) ~/ 2;

    String message;
    if (_busy) {
      message = '…';
    } else if (status == 'waiting') {
      message = host ? 'Waiting for your friend to join…' : 'You are invited';
    } else if (status == 'cancelled') {
      message = 'This game was cancelled';
    } else if (playing) {
      message = !myTurn
          ? "Friend's turn"
          : _basket
              ? 'Your turn: swipe up to shoot'
              : 'Your turn: hold, aim and let go';
      if (moves.isNotEmpty) {
        message = '$message\nLast shot: ${_points(moves.last)} points';
      }
    } else {
      final winner = data['winner'] as String? ?? '';
      message = winner.isEmpty
          ? 'Draw'
          : winner == _me
              ? 'You won 🎉'
              : 'You lost';
    }

    // While a shot is flying, do not show its points yet
    final counted =
        _busy && moves.isNotEmpty ? moves.sublist(0, moves.length - 1) : moves;

    return Column(
      children: [
        LiveName(
          uid: opponent,
          fallback: 'Friend',
          builder: (name) => Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'vs $name   •   Round ${round + 1}/5',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: _w / _h,
              child: LayoutBuilder(
                builder: (context, box) {
                  final scale = box.maxWidth / _w;
                  return GestureDetector(
                    onPanDown: myTurn
                        ? (d) => setState(() {
                              _finger = d.localPosition / scale;
                              _pullStart = _finger;
                            })
                        : null,
                    onPanUpdate: myTurn
                        ? (d) => setState(
                              () => _finger = d.localPosition / scale,
                            )
                        : null,
                    onPanEnd: myTurn ? (_) => _release() : null,
                    onPanCancel: () => setState(() => _finger = null),
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _basket
                          ? _CourtPainter(
                              startX: _startX(round),
                              flight: _flight,
                              swipe: myTurn && _finger != null
                                  ? _swipe()
                                  : null,
                              mine: _total(counted, mySide),
                              theirs: _total(counted, 1 - mySide),
                              round: round,
                            )
                          : _RangePainter(
                              moves: counted,
                              mySide: mySide,
                              sight: myTurn && _finger != null
                                  ? _sight()
                                  : null,
                              arrow: _arrowTo,
                              progress: min(1.0, _arrowTime / 0.45),
                              wind: _wind(widget.gameId, round),
                              mine: _total(counted, mySide),
                              theirs: _total(counted, 1 - mySide),
                            ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(10),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (status == 'waiting' && !host)
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
            ),
            onPressed: () => _update({'status': 'playing'}),
            child: const Text('Join game'),
          ),
        if (status == 'waiting')
          TextButton(
            onPressed: () => _update({'status': 'cancelled'}),
            child: Text(host ? 'Cancel room' : 'Decline'),
          ),
        if (playing)
          TextButton(
            onPressed: () => _resign(opponent),
            child: const Text('Resign', style: TextStyle(color: Colors.red)),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

// ---------------- DRAWING ----------------

void _text(
  Canvas canvas,
  String text,
  Offset centre,
  double size,
  Color color,
) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        color: color,
        fontSize: size,
        fontWeight: FontWeight.w900,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, centre - Offset(painter.width, painter.height) / 2);
}

Paint _fill(Color color) => Paint()..color = color;

Paint _line(Color color, double width) => Paint()
  ..color = color
  ..strokeWidth = width
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round;

class _RangePainter extends CustomPainter {
  final List<String> moves;
  final int mySide;
  final Offset? sight;
  final Offset? arrow;
  final double progress;
  final Offset wind;
  final int mine, theirs;

  _RangePainter({
    required this.moves,
    required this.mySide,
    required this.sight,
    required this.arrow,
    required this.progress,
    required this.wind,
    required this.mine,
    required this.theirs,
  });

  void _tree(Canvas canvas, Offset foot, double s) {
    const leaf = Color(0xFF35B548), light = Color(0xFF7ED348);
    canvas.drawRect(
      Rect.fromLTWH(foot.dx - 2 * s, foot.dy - 16 * s, 4 * s, 16 * s),
      _fill(const Color(0xFFA85A40)),
    );
    for (final r in [
      Rect.fromLTWH(foot.dx - 13 * s, foot.dy - 31 * s, 24 * s, 17 * s),
      Rect.fromLTWH(foot.dx - 18 * s, foot.dy - 20 * s, 14 * s, 9 * s),
      Rect.fromLTWH(foot.dx + 4 * s, foot.dy - 23 * s, 13 * s, 9 * s),
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(2.5 * s)),
        _fill(leaf),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(foot.dx - 2 * s, foot.dy - 28 * s, 9 * s, 5 * s),
        Radius.circular(1.5 * s),
      ),
      _fill(light),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _w);
    canvas.clipRect(const Rect.fromLTWH(0, 0, _w, _h));

    // Sky and mountains
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, _w, _h),
      _fill(const Color(0xFFD6F8FB)),
    );
    for (final m in const [
      [6.0, 22.0, 34.0],
      [44.0, 44.0, 26.0],
      [96.0, 36.0, 30.0],
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(m[0] - m[2], 92)
          ..lineTo(m[0], m[1])
          ..lineTo(m[0] + m[2], 92)
          ..close(),
        _fill(const Color(0xFFA5E4EC)),
      );
    }

    // Trees, bushes and grass
    _tree(canvas, const Offset(20, 90), 1.25);
    _tree(canvas, const Offset(88, 90), 0.9);
    _tree(canvas, const Offset(68, 90), 0.6);
    _tree(canvas, const Offset(34, 90), 0.45);
    for (var x = 0.0; x <= 100; x += 7) {
      canvas.drawCircle(
        Offset(x, 91),
        4 + (x ~/ 7 % 3) * 1.2,
        _fill(const Color(0xFF3DAA3D)),
      );
    }
    canvas.drawRect(
      const Rect.fromLTWH(0, 91, _w, _h - 91),
      _fill(const Color(0xFFBDE6A0)),
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 91, _w, 5),
      _fill(const Color(0xFF7BC943)),
    );
    for (final x in [-55.0, 5.0, 95.0, 155.0]) {
      canvas.drawLine(
        const Offset(50, 91),
        Offset(x, _h),
        _line(Colors.white, 0.7),
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(49.6, 96)
        ..lineTo(50.4, 96)
        ..lineTo(53, _h)
        ..lineTo(47, _h)
        ..close(),
      _fill(Colors.white),
    );
    for (var x = 1.0; x < 100; x += 10) {
      canvas.drawRect(Rect.fromLTWH(x, 103, 6, 1.4), _fill(Colors.white));
    }

    // Stand and target
    const wood = Color(0xFF8A4B30);
    canvas.drawRect(const Rect.fromLTWH(36, 86, 3, 10), _fill(wood));
    canvas.drawRect(const Rect.fromLTWH(61, 86, 3, 10), _fill(wood));
    final board = RRect.fromRectAndRadius(
      Rect.fromCircle(center: _target, radius: _ring + 2.5),
      const Radius.circular(2.5),
    );
    canvas.drawRRect(board, _fill(const Color(0xFFA85A40)));
    canvas.drawRRect(board, _line(const Color(0xFF4E2A1B), 0.8));
    const rings = [
      Color(0xFFF5F5F5),
      Color(0xFF2B2B2B),
      Color(0xFF29B6F6),
      Color(0xFFEF5350),
      Color(0xFFFFD54F),
    ];
    for (var i = 0; i < rings.length; i++) {
      canvas.drawCircle(_target, _ring - i * _ring / 5, _fill(rings[i]));
    }

    // Arrows in the board: green is you, purple is your friend
    for (var i = 0; i < moves.length; i++) {
      if (_points(moves[i]) == 0) continue;
      final at = _values(moves[i]);
      final end = at + const Offset(2.5, 2.5);
      canvas.drawLine(at, end, _line(const Color(0xFF3E2723), 0.7));
      canvas.drawCircle(at, 0.7, _fill(Colors.black));
      canvas.drawCircle(
        end,
        1.3,
        _fill(i % 2 == mySide ? Colors.green : Colors.purple),
      );
    }

    // Wind
    canvas.drawRRect(
      RRect.fromLTRBR(36, 35, 66, 49, const Radius.circular(7)),
      _fill(const Color(0xCC5F6368)),
    );
    canvas.drawCircle(
      const Offset(43, 42),
      5.5,
      _line(const Color(0xFFFF8A80), 1.2),
    );
    if (wind.distance > 0) {
      canvas.save();
      canvas.translate(43, 42);
      canvas.rotate(wind.direction);
      for (final x in [-2.0, 1.2]) {
        canvas.drawPath(
          Path()
            ..moveTo(x - 0.8, -2.2)
            ..lineTo(x + 1.4, 0)
            ..lineTo(x - 0.8, 2.2),
          _line(const Color(0xFFFF8A80), 1),
        );
      }
      canvas.restore();
    }
    _text(canvas, 'Wind', const Offset(57, 39.5), 4, Colors.white);
    _text(
      canvas,
      wind.distance.toStringAsFixed(1),
      const Offset(57, 44.8),
      4.6,
      Colors.white,
    );

    // Score
    canvas.drawRRect(
      RRect.fromLTRBR(27, 4, 73, 20, const Radius.circular(3)),
      _fill(const Color(0xFF5D5560)),
    );
    const red = Color(0xFFFF6F61), blue = Color(0xFF29C5F6);
    _text(canvas, 'YOU', const Offset(35, 8.5), 3.6, red);
    _text(canvas, '$mine', const Offset(35, 15), 6, red);
    _text(canvas, 'VS', const Offset(50, 13), 5.5, Colors.white);
    _text(canvas, 'FRIEND', const Offset(64, 8.5), 3.6, blue);
    _text(canvas, '$theirs', const Offset(64, 15), 6, blue);

    // Arrow flying to the target
    final flying = arrow;
    if (flying != null) {
      const from = Offset(72, 112);
      final tip = Offset.lerp(from, flying, progress)!;
      final tail = Offset.lerp(from, flying, max(0.0, progress - 0.22))!;
      canvas.drawLine(tail, tip, _line(const Color(0xFF6D4C41), 1.4));
      canvas.drawCircle(tail, 1.6, _fill(const Color(0xFFFF5A52)));
    }

    // Bow in your hand; the string pulls back while you aim
    final drawn = sight != null;
    final limbs = Path()
      ..moveTo(93, 14)
      ..cubicTo(78, 42, 74, 70, 78, 100)
      ..lineTo(78, 124)
      ..cubicTo(76, 140, 82, 154, 95, 168);
    canvas.drawPath(limbs, _line(const Color(0xFF3A1F1A), 7));
    canvas.drawPath(limbs, _line(const Color(0xFFFF5F57), 5));
    canvas.drawLine(
      const Offset(78, 101),
      const Offset(78, 123),
      _line(const Color(0xFFA85A40), 5.4),
    );
    for (final y in [101.0, 123.0]) {
      canvas.drawLine(
        Offset(74.5, y),
        Offset(81.5, y),
        _line(const Color(0xFFFF8A80), 3),
      );
    }
    final nock = Offset(drawn ? 99 : 94, drawn ? 122 : 112);
    final string = _line(Colors.white, 0.7);
    canvas.drawLine(const Offset(93, 14), nock, string);
    canvas.drawLine(nock, const Offset(95, 168), string);
    if (flying == null) {
      final aim = sight ?? _target;
      final way = (aim - nock) / (aim - nock).distance;
      final tip = nock + way * (drawn ? 36 : 40);
      canvas.drawLine(nock, tip, _line(const Color(0xFF6D4C41), 1.8));
      canvas.drawCircle(tip, 1.4, _fill(const Color(0xFF455A64)));
      canvas.drawCircle(nock, 1.8, _fill(const Color(0xFFFF5A52)));
    }

    final aim = sight;
    if (aim != null) {
      final ring = _line(const Color(0xFF1B5E20), 0.7);
      canvas.drawCircle(aim, 4, ring);
      canvas.drawLine(aim - const Offset(6, 0), aim - const Offset(2, 0), ring);
      canvas.drawLine(aim + const Offset(2, 0), aim + const Offset(6, 0), ring);
      canvas.drawLine(aim - const Offset(0, 6), aim - const Offset(0, 2), ring);
      canvas.drawLine(aim + const Offset(0, 2), aim + const Offset(0, 6), ring);
    }
  }

  @override
  bool shouldRepaint(_RangePainter old) => true;
}

class _CourtPainter extends CustomPainter {
  final double startX;
  final _Flight? flight;
  final Offset? swipe; // (direction, length) while swiping
  final int mine, theirs, round;

  _CourtPainter({
    required this.startX,
    required this.flight,
    required this.swipe,
    required this.mine,
    required this.theirs,
    required this.round,
  });

  void _wall(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, _w, 105),
      _fill(const Color(0xFF5A2419)),
    );
    const bricks = [
      Color(0xFFA6432B),
      Color(0xFF97391F),
      Color(0xFFB04E33),
      Color(0xFF8C3522),
    ];
    var row = 0;
    for (var y = 0.0; y < 105; y += 3.8, row++) {
      var column = 0;
      for (var x = row.isOdd ? -4.5 : 0.0; x < 100; x += 9, column++) {
        canvas.drawRect(
          Rect.fromLTWH(x + 0.3, y + 0.3, 8.4, 3.2),
          _fill(bricks[(row * 5 + column * 3) % 4]),
        );
      }
    }
  }

  void _floor(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(0, 105, _w, _h - 105),
      _fill(const Color(0xFFD4493B)),
    );
    canvas.drawRect(
      const Rect.fromLTWH(0, 105, _w, 2),
      _fill(const Color(0xFFB7352A)),
    );
    final white = _line(Colors.white70, 0.8);
    canvas.drawLine(const Offset(14, 110), const Offset(-22, _h), white);
    canvas.drawLine(const Offset(86, 110), const Offset(122, _h), white);
    canvas.drawLine(const Offset(14, 110), const Offset(86, 110), white);
    canvas.drawOval(const Rect.fromLTRB(40, 107.5, 60, 112.5), white);
    for (var x = 4.0; x < 96; x += 14) {
      canvas.drawLine(
        Offset(x, 127 - sin(x / 100 * pi) * 7),
        Offset(x + 8, 127 - sin((x + 8) / 100 * pi) * 7),
        _line(const Color(0xFF6B1F1A), 0.9),
      );
    }
    canvas.drawArc(
      const Rect.fromLTRB(-8, 122, 108, 158),
      0,
      pi,
      false,
      _line(const Color(0xFF6B1F1A), 1),
    );
  }

  void _board(Canvas canvas) {
    // Pole
    canvas.drawRect(
      const Rect.fromLTWH(48.5, 55, 3, 53),
      _fill(const Color(0xFFECEFF1)),
    );
    canvas.drawRect(
      const Rect.fromLTWH(50.5, 55, 1, 53),
      _fill(const Color(0xFFB0BEC5)),
    );
    // Backboard
    final shape = Path()
      ..moveTo(28, 34)
      ..quadraticBezierTo(29, 28, 38, 27)
      ..lineTo(44, 27)
      ..lineTo(46, 29)
      ..lineTo(54, 29)
      ..lineTo(56, 27)
      ..lineTo(62, 27)
      ..quadraticBezierTo(71, 28, 72, 34)
      ..lineTo(72, 53)
      ..lineTo(63, 59)
      ..lineTo(37, 59)
      ..lineTo(28, 53)
      ..close();
    canvas.drawShadow(shape, Colors.black, 2, false);
    canvas.drawPath(shape, _fill(const Color(0xFFFAFAFA)));
    canvas.save();
    canvas.translate(50, 43);
    canvas.scale(0.93);
    canvas.translate(-50, -43);
    canvas.drawPath(shape, _line(const Color(0xFFB71C1C), 0.8));
    canvas.restore();
    canvas.drawRect(
      const Rect.fromLTRB(43, 36, 57, 50),
      _line(const Color(0xFFB71C1C), 1.2),
    );
  }

  static const _rim = Rect.fromLTRB(39, 48.5, 61, 55.5);

  void _backRim(Canvas canvas) {
    canvas.drawRect(
      const Rect.fromLTWH(46, 55, 8, 2.5),
      _fill(const Color(0xFFB71C1C)),
    );
    canvas.drawArc(_rim, pi, pi, false, _line(const Color(0xFFB71C1C), 1.3));
  }

  void _frontRim(Canvas canvas) {
    final net = _line(Colors.white, 0.45);
    for (var i = 0; i <= 6; i++) {
      final a = pi - i * pi / 6;
      final top = Offset(50 + cos(a) * 11, 52 + sin(a) * 3.5);
      for (final turn in [-1, 1]) {
        final j = (i + turn * 2).clamp(0, 6);
        final low = Offset(43.5 + j * 13 / 6, 68.0 + (j == 0 || j == 6 ? 0 : 1));
        canvas.drawLine(top, low, net);
      }
    }
    canvas.drawArc(_rim, 0, pi, false, _line(const Color(0xFFD32F2F), 1.6));
  }

  void _ball(Canvas canvas, Offset at, double r, double spin) {
    final circle = Rect.fromCircle(center: at, radius: r);
    canvas.drawCircle(
      at,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.4),
          radius: 0.95,
          colors: [Color(0xFFFFA040), Color(0xFFE46F14), Color(0xFF9C4307)],
          stops: [0, 0.55, 1],
        ).createShader(circle),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(circle));
    canvas.translate(at.dx, at.dy);
    canvas.rotate(spin);
    final seam = _line(const Color(0xFF1B0E05), r * 0.08);
    canvas.drawLine(Offset(0, -r), Offset(0, r), seam);
    canvas.drawLine(Offset(-r, 0), Offset(r, 0), seam);
    canvas.drawOval(Rect.fromLTRB(-r * 2, -r, -r * 0.5, r), seam);
    canvas.drawOval(Rect.fromLTRB(r * 0.5, -r, r * 2, r), seam);
    canvas.restore();
    canvas.drawCircle(at, r, _line(const Color(0xFF1B0E05), r * 0.06));
  }

  void _scoreboard(Canvas canvas) {
    canvas.drawRRect(
      RRect.fromLTRBR(15, 3, 85, 22, const Radius.circular(2.5)),
      _fill(const Color(0xFF111111)),
    );
    canvas.drawRRect(
      RRect.fromLTRBR(17, 5, 83, 20, const Radius.circular(1.5)),
      _line(Colors.white, 0.6),
    );
    const red = Color(0xFFFF2D20);
    _text(canvas, 'YOU', const Offset(27, 8.5), 3.4, Colors.white);
    _text(canvas, '$mine', const Offset(27, 15), 7.5, red);
    _text(canvas, 'ROUND', const Offset(50, 8.5), 3, Colors.white);
    _text(
      canvas,
      '${round + 1}/5',
      const Offset(50, 15),
      7,
      const Color(0xFFFFD600),
    );
    _text(canvas, 'FRIEND', const Offset(72, 8.5), 3.4, Colors.white);
    _text(canvas, '$theirs', const Offset(72, 15), 7.5, red);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _w);
    canvas.clipRect(const Rect.fromLTWH(0, 0, _w, _h));
    _wall(canvas);
    _floor(canvas);
    _board(canvas);
    _scoreboard(canvas);
    _backRim(canvas);

    final shot = flight;
    final x = shot?.x ?? startX;
    final h = shot?.h ?? 14.5;
    final z = shot?.z ?? 0.0;
    final at = _project(x, h, z);
    final r = 5 * 160 / (z + 60);
    final spin = (shot?.time ?? 0) * -7;
    // Near the hoop and low enough, the ball goes behind the net
    final behind = z > 92 && (h < 60 || z > 104);

    // Shadow on the floor
    final ground = _project(x, 0, z);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(ground.dx, min(ground.dy, 152.0)),
        width: r * 1.8,
        height: r * 0.5,
      ),
      _fill(Colors.black26),
    );

    if (behind) _ball(canvas, at, r, spin);
    _frontRim(canvas);
    if (!behind) _ball(canvas, at, r, spin);

    // Dots showing the start of the path, and the power bar
    final pull = swipe;
    if (pull != null && pull.dy > 0) {
      final path = _Flight(startX, pull.dx, pull.dy);
      for (var i = 1; i <= 21; i++) {
        path.step();
        if (i % 7 == 0) {
          canvas.drawCircle(
            _project(path.x, path.h, path.z),
            1,
            _fill(Colors.white),
          );
        }
      }
      canvas.drawRRect(
        RRect.fromLTRBR(4, 112, 8, 152, const Radius.circular(2)),
        _fill(Colors.black54),
      );
      canvas.drawRRect(
        RRect.fromLTRBR(
          4,
          152 - pull.dy / 90 * 40,
          8,
          152,
          const Radius.circular(2),
        ),
        _fill(const Color(0xFFFFD600)),
      );
    }
  }

  @override
  bool shouldRepaint(_CourtPainter old) => true;
}
