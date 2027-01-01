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
const double _w = 100, _h = 140; // court size, scaled to the phone
const double _step = 1 / 120;
const Offset _target = Offset(50, 55);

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

// Where the player stands in each round
double _startX(int round) => const [30.0, 18.0, 42.0, 10.0, 25.0][round % 5];

int _points(String shot) => int.tryParse(shot.split(',')[0]) ?? 0;

Offset _values(String shot) {
  final parts = shot.split(',');
  return Offset(double.parse(parts[1]), double.parse(parts[2]));
}

// ---------------- BASKETBALL MOVEMENT ----------------

class _Flight {
  static const rimY = 55.0, frontRim = 74.0, backRim = 89.0, radius = 4.0;

  Offset at;
  Offset speed;
  double time = 0;
  bool scored = false;

  _Flight(double x, this.speed) : at = Offset(x, 115);

  bool get done => time > 5 || at.dy > _h + radius;

  void step() {
    time += _step;
    final before = at;
    speed += const Offset(0, 160) * _step;
    at += speed * _step;

    // Backboard
    if (at.dx > 91 - radius &&
        before.dx <= 91 - radius &&
        at.dy > 28 &&
        at.dy < 62) {
      at = Offset(91 - radius, at.dy);
      speed = Offset(-speed.dx * 0.55, speed.dy);
    }

    // The two edges of the rim
    for (final rim in const [Offset(frontRim, rimY), Offset(backRim, rimY)]) {
      final gap = at - rim;
      final far = gap.distance;
      if (far >= radius + 0.8 || far == 0) continue;
      final out = gap / far;
      at = rim + out * (radius + 0.8);
      final into = speed.dx * out.dx + speed.dy * out.dy;
      if (into < 0) speed -= out * (into * 1.6);
    }

    // Through the hoop from above
    if (before.dy < rimY &&
        at.dy >= rimY &&
        at.dx > frontRim &&
        at.dx < backRim) {
      scored = true;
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
      _flight = _Flight(_startX(round), _values(shot));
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
      const Offset(0, 22) +
      Offset(sin(_clock * 2.3) * 3.2, cos(_clock * 3.1) * 2.6);

  // Pull back and let go, like a sling
  Offset _throw() {
    var pull = _pullStart! - _finger!;
    if (pull.distance > 40) pull = pull / pull.distance * 40;
    return pull * 6;
  }

  void _release() {
    final finger = _finger;
    if (finger == null) return;
    final moves = _moves;
    final round = moves.length ~/ 2;

    String shot;
    if (_basket) {
      final speed = Offset(
        _throw().dx.roundToDouble(),
        _throw().dy.roundToDouble(),
      );
      if (speed.distance < 40) {
        setState(() => _finger = null); // too weak, not a shot
        return;
      }
      final test = _Flight(_startX(round), speed);
      while (!test.done) {
        test.step();
      }
      final worth = _startX(round) < 20 ? 3 : 2;
      shot = '${test.scored ? worth : 0},${speed.dx},${speed.dy}';
    } else {
      final hit = _sight() + _wind(widget.gameId, round);
      final x = (hit.dx * 10).roundToDouble() / 10;
      final y = (hit.dy * 10).roundToDouble() / 10;
      final far = (Offset(x, y) - _target).distance;
      shot = '${far >= 30 ? 0 : 10 - far ~/ 3},$x,$y';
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
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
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
              ? 'Your turn: pull back and let go'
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
          subtitle: Text(
            'You ${_total(counted, mySide)}  -  '
            '${_total(counted, 1 - mySide)} Friend   •   '
            'Round ${round + 1}/5',
          ),
        ),
        if (!_basket && playing)
          Text(
            'Wind: ${_windText(_wind(widget.gameId, round))}',
            style: const TextStyle(fontWeight: FontWeight.bold),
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
                              _startX(round),
                              _flight?.at,
                              myTurn && _finger != null ? _throw() : null,
                            )
                          : _RangePainter(
                              moves: counted,
                              mySide: mySide,
                              sight: myTurn && _finger != null
                                  ? _sight()
                                  : null,
                              arrow: _arrowTo,
                              progress: min(1.0, _arrowTime / 0.45),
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
          TextButton(
            onPressed: () => _resign(opponent),
            child: const Text('Resign', style: TextStyle(color: Colors.red)),
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  String _windText(Offset wind) {
    final across = wind.dx == 0
        ? ''
        : '${wind.dx > 0 ? '→' : '←'} ${wind.dx.abs().toInt()}';
    final upDown = wind.dy == 0
        ? ''
        : '${wind.dy > 0 ? '↓' : '↑'} ${wind.dy.abs().toInt()}';
    final text = '$across   $upDown'.trim();
    return text.isEmpty ? 'calm' : text;
  }
}

// ---------------- DRAWING ----------------

class _RangePainter extends CustomPainter {
  final List<String> moves;
  final int mySide;
  final Offset? sight;
  final Offset? arrow;
  final double progress;

  _RangePainter({
    required this.moves,
    required this.mySide,
    required this.sight,
    required this.arrow,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _w);
    final paint = Paint()..color = const Color(0xFF1E1E1E);
    canvas.drawRect(const Rect.fromLTWH(0, 0, _w, _h), paint);

    const rings = [
      Color(0xFFF5F5F5),
      Color(0xFF222222),
      Color(0xFF1E88E5),
      Color(0xFFE53935),
      Color(0xFFFDD835),
    ];
    for (var i = 0; i < rings.length; i++) {
      paint.color = rings[i];
      canvas.drawCircle(_target, 30 - i * 6.0, paint);
    }

    // Arrows already in the board: green is you, purple is your friend
    for (var i = 0; i < moves.length; i++) {
      final at = _values(moves[i]);
      paint.color = Colors.black;
      canvas.drawCircle(at, 1.9, paint);
      paint.color =
          i % 2 == mySide ? Colors.greenAccent : Colors.purpleAccent;
      canvas.drawCircle(at, 1.3, paint);
    }

    final flying = arrow;
    if (flying != null) {
      final from = const Offset(50, _h);
      final tip = Offset.lerp(from, flying, progress)!;
      final tail = Offset.lerp(from, flying, max(0.0, progress - 0.25))!;
      paint
        ..color = const Color(0xFFD7A86E)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(tail, tip, paint);
    }

    final aim = sight;
    if (aim != null) {
      final line = Paint()
        ..color = Colors.greenAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8;
      canvas.drawCircle(aim, 4, line);
      canvas.drawLine(aim - const Offset(7, 0), aim + const Offset(7, 0), line);
      canvas.drawLine(aim - const Offset(0, 7), aim + const Offset(0, 7), line);
    }
  }

  @override
  bool shouldRepaint(_RangePainter old) => true;
}

class _CourtPainter extends CustomPainter {
  final double startX;
  final Offset? ball;
  final Offset? aim; // throwing speed while pulling back

  _CourtPainter(this.startX, this.ball, this.aim);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / _w);
    final paint = Paint()..color = const Color(0xFF1E1E1E);
    canvas.drawRect(const Rect.fromLTWH(0, 0, _w, _h), paint);
    paint.color = const Color(0xFF7A5230);
    canvas.drawRect(const Rect.fromLTWH(0, 122, _w, 18), paint);

    // Pole, backboard, net and rim
    paint.color = Colors.grey;
    canvas.drawRect(const Rect.fromLTWH(93, 45, 2.5, 77), paint);
    paint.color = Colors.white;
    canvas.drawRect(const Rect.fromLTWH(91, 28, 2, 34), paint);

    final net = Paint()
      ..color = Colors.white54
      ..strokeWidth = 0.5;
    for (var i = 0; i <= 4; i++) {
      final top = Offset(74 + i * 3.75, 55);
      canvas.drawLine(top, Offset(77 + i * 2.25, 69), net);
    }
    paint.color = const Color(0xFFEF6C00);
    canvas.drawRect(const Rect.fromLTWH(73.5, 54.2, 17.5, 1.6), paint);

    // Dots that show the start of the path
    final speed = aim;
    if (speed != null) {
      final path = _Flight(startX, speed);
      paint.color = Colors.white70;
      for (var i = 1; i <= 36; i++) {
        path.step();
        if (i % 6 == 0) canvas.drawCircle(path.at, 0.9, paint);
      }
    }

    final at = ball ?? Offset(startX, 115);
    paint.color = const Color(0xFFE8731A);
    canvas.drawCircle(at, _Flight.radius, paint);
    final seam = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.4;
    canvas.drawCircle(at, _Flight.radius, seam);
    canvas.drawLine(at - const Offset(4, 0), at + const Offset(4, 0), seam);
    canvas.drawLine(at - const Offset(0, 4), at + const Offset(0, 4), seam);
  }

  @override
  bool shouldRepaint(_CourtPainter old) => true;
}
