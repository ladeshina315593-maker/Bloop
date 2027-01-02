import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../posts/posts.dart' show LiveName;

// Four in a Row, Penalty Shootout, Darts and Mini Golf

CollectionReference<Map<String, dynamic>> get _games =>
    FirebaseFirestore.instance.collection('games');

String get _me => FirebaseAuth.instance.currentUser!.uid;

const double _w = 100, _h = 150; // picture size, scaled to the phone
const double _step = 1 / 120;

const _titles = {
  'four': 'Four in a Row',
  'penalty': 'Penalty Shootout',
  'darts': 'Darts',
  'golf': 'Mini Golf',
};

Map<String, dynamic> _fresh(String type) => switch (type) {
      'four' => {'board': List.filled(42, 0), 'last': -1},
      'penalty' => {'pending': -1, 'kicks': <String>[]},
      'darts' => {'darts': <String>[]},
      _ => {
          'hole': 0,
          'x': _holes[0].tee.dx,
          'y': _holes[0].tee.dy,
          'strokes': 0,
          'totals': [0, 0],
          'last': '',
        },
    };

Future<String> createArcadeGame(String type, String opponent) async {
  final game = _games.doc();
  await game.set({
    'type': type,
    'players': [_me, opponent],
    'status': 'waiting',
    'moves': <String>[],
    'winner': '',
    'reason': '',
    'turn': _me,
    'shot': 0,
    'state': _fresh(type),
    'updatedAt': FieldValue.serverTimestamp(),
  });
  return game.id;
}

// ---------------- FOUR IN A ROW ----------------

// The 4 winning places, or an empty list
List<int> _four(List<int> board) {
  for (var r = 0; r < 6; r++) {
    for (var c = 0; c < 7; c++) {
      final who = board[r * 7 + c];
      if (who == 0) continue;
      for (final (dr, dc) in const [(0, 1), (1, 0), (1, 1), (1, -1)]) {
        final line = <int>[];
        for (var i = 0; i < 4; i++) {
          final y = r + dr * i, x = c + dc * i;
          if (y > 5 || x < 0 || x > 6 || board[y * 7 + x] != who) break;
          line.add(y * 7 + x);
        }
        if (line.length == 4) return line;
      }
    }
  }
  return const [];
}

// ---------------- PENALTIES ----------------

// A kick is saved as "spot,dive". Spots 0-2 are high, 3-5 are low.
bool _isGoal(String kick) {
  final parts = kick.split(',');
  return int.parse(parts[0]) % 3 != int.parse(parts[1]);
}

int _goals(List<String> kicks, int player) {
  var sum = 0;
  for (var i = player; i < kicks.length; i += 2) {
    if (_isGoal(kicks[i])) sum++;
  }
  return sum;
}

// 0 or 1 when someone has won, otherwise null
int? _shootoutWinner(List<String> kicks) {
  final a = _goals(kicks, 0), b = _goals(kicks, 1);
  final na = (kicks.length + 1) ~/ 2, nb = kicks.length ~/ 2;
  if (na <= 5) {
    if (a > b + 5 - nb) return 0;
    if (b > a + 5 - na) return 1;
  }
  if (na >= 5 && na == nb && a != b) return a > b ? 0 : 1; // sudden death
  return null;
}

// ---------------- DARTS ----------------

const _numbers = [
  20, 1, 18, 4, 13, 6, 10, 15, 2, 17, 3, 19, 7, 16, 8, 11, 14, 9, 12, 5, //
];
const Offset _bull = Offset(50, 68);
const double _boardSize = 38; // out to the edge of the double ring
const int _dartsEach = 12; // 4 turns of 3

Offset _point(String dart) {
  final parts = dart.split(',');
  return Offset(double.parse(parts[0]), double.parse(parts[1]));
}

int _dartScore(Offset at) {
  final gap = at - _bull;
  final far = gap.distance / _boardSize;
  if (far <= 0.05) return 50;
  if (far <= 0.11) return 25;
  if (far > 1) return 0;
  var angle = atan2(gap.dx, -gap.dy); // 0 is straight up
  if (angle < 0) angle += 2 * pi;
  final number = _numbers[((angle + pi / 20) ~/ (pi / 10)) % 20];
  if (far >= 0.58 && far <= 0.66) return number * 3;
  if (far >= 0.92) return number * 2;
  return number;
}

int _dartTotal(List<String> darts, int player) {
  var sum = 0;
  for (var i = 0; i < darts.length; i++) {
    if ((i ~/ 3) % 2 == player) sum += _dartScore(_point(darts[i]));
  }
  return sum;
}

// ---------------- MINI GOLF ----------------

const Rect _course = Rect.fromLTRB(8, 18, 92, 144);
const double _ballSize = 2.2, _cupSize = 3.6;

class _Hole {
  final Offset tee, cup;
  final List<Rect> walls;

  const _Hole(this.tee, this.cup, this.walls);
}

const _holes = [
  _Hole(Offset(50, 128), Offset(50, 38), []),
  _Hole(Offset(50, 128), Offset(50, 36), [Rect.fromLTRB(30, 78, 70, 85)]),
  _Hole(Offset(24, 128), Offset(76, 36), [
    Rect.fromLTRB(8, 96, 62, 102),
    Rect.fromLTRB(38, 58, 92, 64),
  ]),
  _Hole(Offset(50, 130), Offset(50, 34), [
    Rect.fromLTRB(22, 92, 44, 100),
    Rect.fromLTRB(56, 92, 78, 100),
    Rect.fromLTRB(43, 58, 57, 66),
  ]),
  _Hole(Offset(76, 130), Offset(24, 34), [
    Rect.fromLTRB(46, 72, 54, 144),
    Rect.fromLTRB(24, 52, 76, 58),
  ]),
];

class _Putt {
  Offset at, speed;
  final _Hole hole;
  bool sunk = false;
  double time = 0;

  _Putt(this.hole, this.at, this.speed);

  bool get done => sunk || time > 8 || speed.distance < 3;

  void _bounce(Offset out) {
    final into = speed.dx * out.dx + speed.dy * out.dy;
    if (into < 0) speed -= out * (into * 1.8);
  }

  void step() {
    time += _step;
    at += speed * _step;
    final now = speed.distance;
    if (now > 0) {
      speed = speed / now * max(0.0, now - (now * 0.9 + 16) * _step);
    }

    if (at.dx < _course.left + _ballSize) {
      at = Offset(_course.left + _ballSize, at.dy);
      _bounce(const Offset(1, 0));
    }
    if (at.dx > _course.right - _ballSize) {
      at = Offset(_course.right - _ballSize, at.dy);
      _bounce(const Offset(-1, 0));
    }
    if (at.dy < _course.top + _ballSize) {
      at = Offset(at.dx, _course.top + _ballSize);
      _bounce(const Offset(0, 1));
    }
    if (at.dy > _course.bottom - _ballSize) {
      at = Offset(at.dx, _course.bottom - _ballSize);
      _bounce(const Offset(0, -1));
    }

    for (final wall in hole.walls) {
      final near = Offset(
        at.dx.clamp(wall.left, wall.right).toDouble(),
        at.dy.clamp(wall.top, wall.bottom).toDouble(),
      );
      final gap = at - near;
      final far = gap.distance;
      if (far >= _ballSize || far == 0) continue;
      final out = gap / far;
      at = near + out * _ballSize;
      _bounce(out);
    }

    if ((at - hole.cup).distance < _cupSize && speed.distance < 75) {
      sunk = true;
      at = hole.cup;
    }
  }
}

// ---------------- SCREEN ----------------

class ArcadeGameScreen extends StatefulWidget {
  final String gameId;

  const ArcadeGameScreen({super.key, required this.gameId});

  @override
  State<ArcadeGameScreen> createState() => _ArcadeGameScreenState();
}

class _ArcadeGameScreenState extends State<ArcadeGameScreen>
    with SingleTickerProviderStateMixin {
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;
  late final Ticker _ticker;

  Map<String, dynamic>? _data;
  bool _failed = false;
  bool _sending = false;
  int _seen = -1; // turns already shown

  Duration _last = Duration.zero;
  double _clock = 0;
  double _anim = 9; // seconds since the last move
  double _owed = 0;
  _Putt? _putt;

  Offset? _finger, _start; // while aiming

  String get _type => _data!['type'] as String;
  Map<String, dynamic> get _state =>
      Map<String, dynamic>.from(_data!['state'] as Map);

  bool get _busy =>
      _putt != null ||
      (_type == 'four' && _anim < 0.45) ||
      (_type == 'darts' && _anim < 0.35) ||
      (_type == 'penalty' && _anim < 1.6);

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
      final before = _data;
      _data = data;
      _sending = false;
      final shot = (data['shot'] as num).toInt();
      if (before != null && shot == _seen + 1) _show(before);
      _seen = shot;
    });
  }

  // Starts the animation for the newest move
  void _show(Map<String, dynamic> before) {
    if (_type == 'penalty') {
      final old = (before['state'] as Map)['kicks'] as List;
      if ((_state['kicks'] as List).length == old.length) return;
    }
    _anim = 0;
    if (_type == 'golf') {
      final last = (_state['last'] as String).split(',');
      if (last.length != 5) return;
      _putt = _Putt(
        _holes[int.parse(last[0])],
        Offset(double.parse(last[1]), double.parse(last[2])),
        Offset(double.parse(last[3]), double.parse(last[4])),
      );
      _owed = 0;
    }
  }

  void _tick(Duration elapsed) {
    final passed = min((elapsed - _last).inMicroseconds / 1e6, 0.05);
    _last = elapsed;
    if (_data == null) return;

    final aiming = _finger != null && _type == 'darts';
    if (_anim > 2 && _putt == null && !aiming) return;

    setState(() {
      _clock = elapsed.inMicroseconds / 1e6;
      _anim += passed;
      final putt = _putt;
      if (putt != null) {
        _owed += passed;
        while (_owed >= _step && !putt.done) {
          putt.step();
          _owed -= _step;
        }
        if (putt.done) _putt = null;
      }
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
      _sending = false;
      messenger.showSnackBar(SnackBar(content: Text('Game: $e')));
    }
  }

  // Saves one turn. winner is null while the game goes on, '' for a draw
  void _turn(Map<String, dynamic> state, String next, [String? winner]) {
    _sending = true;
    _update({
      'state': state,
      'turn': next,
      'shot': (_data!['shot'] as num).toInt() + 1,
      'status': winner == null ? 'playing' : 'over',
      'winner': winner ?? '',
      'reason': winner == null ? '' : 'finished',
    });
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

  // ----- playing -----

  void _tap(Offset at, List<String> players, int side) {
    final state = _state;
    final other = players[1 - side];

    if (_type == 'four') {
      final column = ((at.dx - 5.5) / 12.7).floor();
      if (column < 0 || column > 6) return;
      final board = List<int>.from(state['board'] as List);
      var row = 5;
      while (row >= 0 && board[row * 7 + column] != 0) {
        row--;
      }
      if (row < 0) return;
      board[row * 7 + column] = side + 1;
      final winner = _four(board).isNotEmpty
          ? _me
          : board.every((c) => c != 0)
              ? ''
              : null;
      _turn({'board': board, 'last': row * 7 + column}, other, winner);
      return;
    }

    if (_type != 'penalty') return;
    const goal = Rect.fromLTRB(12, 42, 88, 88);
    if (!goal.inflate(4).contains(at)) return;
    final column = ((at.dx - 12) ~/ (76 / 3)).clamp(0, 2).toInt();
    final pending = (state['pending'] as num).toInt();
    final kicks = List<String>.from(state['kicks'] as List);
    if (pending < 0) {
      // I am shooting: the keeper guesses next
      final spot = column + (at.dy > 65 ? 3 : 0);
      _turn({'pending': spot, 'kicks': kicks}, other);
    } else {
      // I am the keeper
      kicks.add('$pending,$column');
      final won = _shootoutWinner(kicks);
      // The next shooter is the next kick's player
      _turn(
        {'pending': -1, 'kicks': kicks},
        players[kicks.length % 2],
        won == null ? null : players[won],
      );
    }
  }

  // Darts: the sight sits above the finger and keeps moving
  Offset _sight() =>
      _finger! -
      const Offset(0, 30) +
      Offset(
        sin(_clock * 2.6) * 2.4 + sin(_clock * 6.1),
        cos(_clock * 3.4) * 2.2 + cos(_clock * 5.3),
      );

  // Golf: pull back and let go
  Offset _pull() {
    var pull = _start! - _finger!;
    if (pull.distance > 40) pull = pull / pull.distance * 40;
    return pull * 4;
  }

  void _release(List<String> players, int side) {
    if (_finger == null) return;
    final state = _state;

    if (_type == 'darts') {
      final hit = _sight();
      final darts = List<String>.from(state['darts'] as List)
        ..add('${hit.dx.toStringAsFixed(1)},${hit.dy.toStringAsFixed(1)}');
      final next = players[(darts.length ~/ 3) % 2];
      String? winner;
      if (darts.length >= _dartsEach * 2) {
        final a = _dartTotal(darts, 0), b = _dartTotal(darts, 1);
        winner = a == b ? '' : players[a > b ? 0 : 1];
      }
      setState(() => _finger = null);
      _turn({'darts': darts}, next, winner);
      return;
    }

    final speed = Offset(
      (_pull().dx * 10).roundToDouble() / 10,
      (_pull().dy * 10).roundToDouble() / 10,
    );
    setState(() => _finger = null);
    if (speed.distance < 8) return;

    var hole = (state['hole'] as num).toInt();
    var x = (state['x'] as num).toDouble(), y = (state['y'] as num).toDouble();
    var strokes = (state['strokes'] as num).toInt() + 1;
    final totals = List<int>.from(state['totals'] as List);
    final last = '$hole,$x,$y,${speed.dx},${speed.dy}';
    final putt = _Putt(_holes[hole], Offset(x, y), speed);
    while (!putt.done) {
      putt.step();
    }

    var next = _me;
    String? winner;
    if (putt.sunk || strokes >= 6) {
      totals[side] += putt.sunk ? strokes : 7;
      strokes = 0;
      next = players[1 - side];
      if (side == 1) hole++;
      if (hole >= _holes.length) {
        hole = _holes.length - 1;
        winner = totals[0] == totals[1]
            ? ''
            : players[totals[0] < totals[1] ? 0 : 1];
      }
      x = _holes[hole].tee.dx;
      y = _holes[hole].tee.dy;
    } else {
      x = putt.at.dx;
      y = putt.at.dy;
    }
    _turn(
      {
        'hole': hole,
        'x': x,
        'y': y,
        'strokes': strokes,
        'totals': totals,
        'last': last,
      },
      next,
      winner,
    );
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
        title: Text(data == null ? 'Game' : _titles[_type] ?? 'Game'),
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
    final side = host ? 0 : 1;
    final opponent = players[1 - side];
    final status = data['status'] as String;
    final playing = status == 'playing';
    final myTurn = playing && !_busy && !_sending && data['turn'] == _me;
    final aims = _type == 'darts' || _type == 'golf';

    String message;
    if (status == 'waiting') {
      message = host ? 'Waiting for your friend to join…' : 'You are invited';
    } else if (status == 'cancelled') {
      message = 'This game was cancelled';
    } else if (_busy) {
      message = '…';
    } else if (!playing) {
      final winner = data['winner'] as String? ?? '';
      message = winner.isEmpty
          ? 'Draw'
          : winner == _me
              ? 'You won 🎉'
              : 'You lost';
    } else if (!myTurn) {
      message = "Friend's turn";
    } else {
      message = switch (_type) {
        'four' => 'Your turn: tap a column',
        'penalty' => (_state['pending'] as num) < 0
            ? 'SHOOT! Tap a spot in the goal'
            : 'SAVE IT! Tap where you will dive',
        'darts' => 'Your turn: hold, aim and let go',
        _ => 'Your turn: pull back and let go',
      };
    }

    return Column(
      children: [
        LiveName(
          uid: opponent,
          fallback: 'Friend',
          builder: (name) => Text(
            'vs $name',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: _w / _h,
              child: LayoutBuilder(
                builder: (context, box) {
                  final scale = box.maxWidth / _w;
                  return GestureDetector(
                    onTapUp: myTurn && !aims
                        ? (d) => _tap(d.localPosition / scale, players, side)
                        : null,
                    onPanDown: myTurn && aims
                        ? (d) => setState(() {
                              _start = d.localPosition / scale;
                              _finger = _start;
                            })
                        : null,
                    onPanUpdate: myTurn && aims
                        ? (d) => setState(
                              () => _finger = d.localPosition / scale,
                            )
                        : null,
                    onPanEnd: myTurn && aims
                        ? (_) => _release(players, side)
                        : null,
                    onPanCancel:
                        aims ? () => setState(() => _finger = null) : null,
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _painter(side, myTurn),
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

  CustomPainter _painter(int side, bool myTurn) {
    final state = _state;
    final aiming = myTurn && _finger != null;
    switch (_type) {
      case 'four':
        return _FourPainter(
          board: List<int>.from(state['board'] as List),
          last: (state['last'] as num).toInt(),
          drop: min(1.0, _anim / 0.4),
          side: side,
        );
      case 'penalty':
        return _PenaltyPainter(
          kicks: List<String>.from(state['kicks'] as List),
          anim: _anim,
          side: side,
        );
      case 'darts':
        return _DartsPainter(
          darts: List<String>.from(state['darts'] as List),
          side: side,
          sight: aiming ? _sight() : null,
          fly: min(1.0, _anim / 0.3),
        );
      default:
        final putt = _putt;
        final hole = (state['hole'] as num).toInt();
        return _GolfPainter(
          hole: putt?.hole ?? _holes[hole],
          number: putt == null ? hole + 1 : _holes.indexOf(putt.hole) + 1,
          ball: putt?.at ??
              Offset(
                (state['x'] as num).toDouble(),
                (state['y'] as num).toDouble(),
              ),
          pull: aiming ? _pull() : null,
          totals: List<int>.from(state['totals'] as List),
          strokes: (state['strokes'] as num).toInt(),
          side: side,
        );
    }
  }
}

// ---------------- DRAWING ----------------

Paint _fill(Color color) => Paint()..color = color;

Paint _line(Color color, double width) => Paint()
  ..color = color
  ..strokeWidth = width
  ..style = PaintingStyle.stroke
  ..strokeCap = StrokeCap.round;

void _text(
  Canvas canvas,
  String text,
  Offset centre,
  double size, [
  Color color = Colors.white,
]) {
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

// A shiny round thing: disc or ball
void _orb(Canvas canvas, Offset at, double r, Color light, Color dark) {
  canvas.drawCircle(
    at,
    r,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.4),
        radius: 0.95,
        colors: [light, dark],
      ).createShader(Rect.fromCircle(center: at, radius: r)),
  );
}

void _sky(Canvas canvas, Rect area, Color top, Color bottom) {
  canvas.drawRect(
    area,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, bottom],
      ).createShader(area),
  );
}

void _scores(Canvas canvas, String mine, String middle, String theirs) {
  canvas.drawRRect(
    RRect.fromLTRBR(10, 2, 90, 16, const Radius.circular(7)),
    _fill(const Color(0xDD1C1C1E)),
  );
  _text(canvas, 'YOU', const Offset(22, 6), 3, Colors.white60);
  _text(canvas, mine, const Offset(22, 11.5), 6);
  _text(canvas, middle, const Offset(50, 9), 4, const Color(0xFFFFD54F));
  _text(canvas, 'FRIEND', const Offset(78, 6), 3, Colors.white60);
  _text(canvas, theirs, const Offset(78, 11.5), 6);
}

void _setUp(Canvas canvas, Size size) {
  canvas.scale(size.width / _w);
  canvas.clipRect(const Rect.fromLTWH(0, 0, _w, _h));
}

class _FourPainter extends CustomPainter {
  final List<int> board;
  final int last, side;
  final double drop;

  _FourPainter({
    required this.board,
    required this.last,
    required this.drop,
    required this.side,
  });

  static const _light = [Color(0xFFFF7B7B), Color(0xFFFFF08A)];
  static const _dark = [Color(0xFFC62828), Color(0xFFF2A900)];

  Offset _centre(int i) =>
      Offset(11.85 + (i % 7) * 12.7, 48 + (i ~/ 7) * 13.0);

  @override
  void paint(Canvas canvas, Size size) {
    _setUp(canvas, size);
    _sky(canvas, const Rect.fromLTWH(0, 0, _w, _h), const Color(0xFF232526),
        const Color(0xFF414345));

    // Who is who
    for (var p = 0; p < 2; p++) {
      final x = p == 0 ? 28.0 : 72.0;
      _orb(canvas, Offset(x, 14), 7, _light[p], _dark[p]);
      _text(canvas, p == side ? 'YOU' : 'FRIEND', Offset(x, 27), 4);
    }

    // The stand and the board
    for (final x in [6.0, 88.0]) {
      canvas.drawRRect(
        RRect.fromLTRBR(x, 112, x + 6, 134, const Radius.circular(3)),
        _fill(const Color(0xFF0D3B8C)),
      );
    }
    final frame = RRect.fromLTRBR(3, 39, 97, 122, const Radius.circular(6));
    canvas.drawRRect(frame.shift(const Offset(0, 2)), _fill(Colors.black45));
    canvas.drawRRect(
      frame,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF2E7BEF), Color(0xFF1249A8)],
        ).createShader(frame.outerRect),
    );

    final win = _four(board);
    for (var i = 0; i < 42; i++) {
      canvas.drawCircle(_centre(i), 5.6, _fill(const Color(0xFF0A2A66)));
      canvas.drawCircle(_centre(i), 5.1, _fill(const Color(0xFF1B1D22)));
    }
    for (var i = 0; i < 42; i++) {
      final who = board[i];
      if (who == 0) continue;
      var at = _centre(i);
      if (i == last && drop < 1) {
        at = Offset(at.dx, 34 + (at.dy - 34) * drop * drop);
      }
      _orb(canvas, at, 5.1, _light[who - 1], _dark[who - 1]);
      canvas.drawCircle(at, 3.4, _line(Colors.white24, 0.6));
      if (win.contains(i) && drop >= 1) {
        canvas.drawCircle(at, 5.4, _line(Colors.white, 1.2));
      }
    }
  }

  @override
  bool shouldRepaint(_FourPainter old) => true;
}

class _PenaltyPainter extends CustomPainter {
  final List<String> kicks;
  final double anim;
  final int side;

  _PenaltyPainter({
    required this.kicks,
    required this.anim,
    required this.side,
  });

  void _keeper(Canvas canvas, Offset at, double lean) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(lean);
    const shirt = Color(0xFFFFC107), skin = Color(0xFF8D5524);
    const shorts = Color(0xFF212121);
    // legs, body, arms, head
    canvas.drawLine(const Offset(-2.5, 5), const Offset(-4.5, 17),
        _line(shorts, 3.6));
    canvas.drawLine(
        const Offset(2.5, 5), const Offset(4.5, 17), _line(shorts, 3.6));
    for (final s in [-1.0, 1.0]) {
      canvas.drawLine(
          Offset(s * 4, -6), Offset(s * 13, -11), _line(shirt, 3.2));
      canvas.drawCircle(Offset(s * 14, -11.6), 2.4, _fill(Colors.white));
    }
    canvas.drawRRect(
      RRect.fromLTRBR(-5.5, -9, 5.5, 7, const Radius.circular(4)),
      _fill(shirt),
    );
    canvas.drawCircle(const Offset(0, -13.5), 4, _fill(skin));
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(0, -14), radius: 4.2),
      pi,
      pi,
      true,
      _fill(const Color(0xFF111111)),
    );
    canvas.restore();
  }

  void _ball(Canvas canvas, Offset at, double r) {
    _orb(canvas, at, r, Colors.white, const Color(0xFF9E9E9E));
    final patch = _fill(const Color(0xFF212121));
    canvas.drawCircle(at, r * 0.3, patch);
    for (var i = 0; i < 5; i++) {
      final a = i * 2 * pi / 5 - pi / 2;
      canvas.drawCircle(
          at + Offset(cos(a), sin(a)) * (r * 0.75), r * 0.16, patch);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    _setUp(canvas, size);
    _sky(canvas, const Rect.fromLTWH(0, 0, _w, 40), const Color(0xFF0B1026),
        const Color(0xFF24345C));

    // Crowd and floodlights
    canvas.drawRect(const Rect.fromLTWH(0, 24, _w, 44),
        _fill(const Color(0xFF1D2233)));
    const shirts = [
      Color(0xFF2E7D32),
      Color(0xFFFFFFFF),
      Color(0xFFD32F2F),
      Color(0xFF1565C0),
      Color(0xFFFFB300),
    ];
    for (var row = 0; row < 8; row++) {
      for (var i = 0; i < 26; i++) {
        canvas.drawCircle(
          Offset(i * 4.0 + (row.isOdd ? 2 : 0), 28.0 + row * 5),
          1.5,
          _fill(shirts[(i * 7 + row * 3) % 5]),
        );
      }
    }
    for (final x in [6.0, 94.0]) {
      canvas.drawCircle(Offset(x, 21), 6, _fill(Colors.white24));
      canvas.drawCircle(Offset(x, 21), 2.5, _fill(Colors.white));
    }

    // Grass in stripes
    const ground = 88.0;
    for (var i = 0; i < 6; i++) {
      canvas.drawRect(
        Rect.fromLTWH(0, ground - 20 + i * 14.0, _w, 14),
        _fill(i.isEven ? const Color(0xFF2E9E4A) : const Color(0xFF27893F)),
      );
    }
    canvas.drawLine(const Offset(0, ground), const Offset(_w, ground),
        _line(Colors.white, 0.8));
    canvas.drawCircle(const Offset(50, 128), 1.6, _fill(Colors.white));

    // Net and posts
    const goal = Rect.fromLTRB(12, 42, 88, ground);
    canvas.drawRect(goal, _fill(const Color(0x66000000)));
    final net = _line(Colors.white38, 0.3);
    for (var x = goal.left; x <= goal.right; x += 4) {
      canvas.drawLine(Offset(x, goal.top), Offset(x, goal.bottom), net);
    }
    for (var y = goal.top; y <= goal.bottom; y += 4) {
      canvas.drawLine(Offset(goal.left, y), Offset(goal.right, y), net);
    }
    final post = _line(Colors.white, 2);
    canvas.drawLine(goal.topLeft, goal.topRight, post);
    canvas.drawLine(goal.topLeft, goal.bottomLeft, post);
    canvas.drawLine(goal.topRight, goal.bottomRight, post);

    // The kick being shown
    var keeper = const Offset(50, 70);
    var lean = 0.0;
    var ball = const Offset(50, 128);
    var ballSize = 5.0;
    String? words;
    if (anim < 2 && kicks.isNotEmpty) {
      final parts = kicks.last.split(',');
      final spot = int.parse(parts[0]), dive = int.parse(parts[1]);
      final t = min(1.0, anim / 0.6);
      final target =
          Offset(12 + 76 / 6 + (spot % 3) * 76 / 3, spot < 3 ? 52 : 78);
      final jump = Offset(50.0 + (dive - 1) * 24, dive == 1 ? 68 : 66);
      keeper = Offset.lerp(keeper, jump, t)!;
      lean = (dive - 1) * 0.9 * t;
      final goes = _isGoal(kicks.last);
      final end = goes ? target : Offset(jump.dx, target.dy);
      ball = Offset.lerp(const Offset(50, 128), end, t)!;
      ballSize = 5 - 2 * t;
      if (anim > 0.65) words = goes ? 'GOAL!' : 'SAVED!';
    }
    _keeper(canvas, keeper, lean);
    _ball(canvas, ball, ballSize);

    // Dots for each player's kicks
    for (var p = 0; p < 2; p++) {
      final mine = p == side;
      final y = mine ? 138.0 : 146.0;
      _text(canvas, mine ? 'YOU' : 'FRIEND', Offset(14, y), 3.6);
      final taken = <bool>[
        for (var i = p; i < kicks.length; i += 2) _isGoal(kicks[i]),
      ];
      final from = max(0, taken.length - 5);
      for (var i = 0; i < 5; i++) {
        final at = Offset(30 + i * 7.0, y);
        canvas.drawCircle(at, 2.6, _fill(Colors.black38));
        if (from + i < taken.length) {
          canvas.drawCircle(
            at,
            2.2,
            _fill(taken[from + i] ? const Color(0xFF76FF03) : Colors.red),
          );
        }
      }
    }

    _scores(canvas, '${_goals(kicks, side)}', 'PENALTIES',
        '${_goals(kicks, 1 - side)}');
    if (words != null) {
      _text(canvas, words, const Offset(50, 106), 14,
          words == 'GOAL!' ? const Color(0xFFFFEB3B) : Colors.white);
    }
  }

  @override
  bool shouldRepaint(_PenaltyPainter old) => true;
}

class _DartsPainter extends CustomPainter {
  final List<String> darts;
  final int side;
  final Offset? sight;
  final double fly;

  _DartsPainter({
    required this.darts,
    required this.side,
    required this.sight,
    required this.fly,
  });

  // One ring slice of the board
  void _slice(Canvas canvas, int i, double from, double to, Color color) {
    final start = -pi / 2 - pi / 20 + i * pi / 10;
    final outer =
        Rect.fromCircle(center: _bull, radius: _boardSize * to);
    final inner =
        Rect.fromCircle(center: _bull, radius: _boardSize * from);
    canvas.drawPath(
      Path()
        ..arcTo(outer, start, pi / 10, true)
        ..arcTo(inner, start + pi / 10, -pi / 10, false)
        ..close(),
      _fill(color),
    );
  }

  void _dart(Canvas canvas, Offset tip, Color flight, double size) {
    final end = tip + Offset(5, 7) * size;
    canvas.drawLine(tip, end, _line(const Color(0xFFCFD8DC), 0.7 * size));
    canvas.drawLine(
      tip + Offset(1.5, 2.1) * size,
      tip + Offset(3.2, 4.5) * size,
      _line(const Color(0xFF78909C), 1.8 * size),
    );
    canvas.drawPath(
      Path()
        ..moveTo(end.dx, end.dy)
        ..relativeLineTo(3.6 * size, 1 * size)
        ..relativeLineTo(-1.6 * size, 4 * size)
        ..relativeLineTo(-2.8 * size, -1.6 * size)
        ..close(),
      _fill(flight),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    _setUp(canvas, size);

    // Wooden wall
    for (var i = 0; i < 10; i++) {
      canvas.drawRect(
        Rect.fromLTWH(i * 10.0, 0, 10, _h),
        _fill(i.isEven ? const Color(0xFF4E342E) : const Color(0xFF46302A)),
      );
      canvas.drawLine(Offset(i * 10.0, 0), Offset(i * 10.0, _h),
          _line(const Color(0xFF2E1F1A), 0.4));
    }

    canvas.drawCircle(
        _bull + const Offset(1.5, 2.5), 47, _fill(Colors.black38));
    canvas.drawCircle(_bull, 47, _fill(const Color(0xFF111111)));

    const red = Color(0xFFD32F2F), green = Color(0xFF1B8A4B);
    const black = Color(0xFF1A1A1A), cream = Color(0xFFF1E4C3);
    for (var i = 0; i < 20; i++) {
      final dark = i.isEven;
      final plain = dark ? black : cream;
      final ring = dark ? red : green;
      _slice(canvas, i, 0.11, 0.58, plain);
      _slice(canvas, i, 0.58, 0.66, ring);
      _slice(canvas, i, 0.66, 0.92, plain);
      _slice(canvas, i, 0.92, 1, ring);
      final a = i * pi / 10;
      _text(canvas, '${_numbers[i]}',
          _bull + Offset(sin(a), -cos(a)) * 42.5, 4.6);
    }
    canvas.drawCircle(_bull, _boardSize * 0.11, _fill(green));
    canvas.drawCircle(_bull, _boardSize * 0.05, _fill(red));
    final wire = _line(Colors.white54, 0.25);
    for (final r in [0.05, 0.11, 0.58, 0.66, 0.92, 1.0]) {
      canvas.drawCircle(_bull, _boardSize * r, wire);
    }

    // Darts of the turn on show
    final from = darts.isEmpty ? 0 : ((darts.length - 1) ~/ 3) * 3;
    var turn = 0;
    final player = darts.isEmpty ? 0 : ((darts.length - 1) ~/ 3) % 2;
    for (var i = from; i < darts.length; i++) {
      var at = _point(darts[i]);
      turn += _dartScore(at);
      var scale = 1.0;
      if (i == darts.length - 1 && fly < 1) {
        at = Offset.lerp(const Offset(50, 150), at, fly)!;
        scale = 3 - 2 * fly;
      }
      _dart(canvas, at,
          player == side ? const Color(0xFF29B6F6) : const Color(0xFFFF7043),
          scale);
    }

    final mineDone = <int>[
      for (var i = 0; i < darts.length; i++)
        if ((i ~/ 3) % 2 == side) i,
    ].length;
    _scores(canvas, '${_dartTotal(darts, side)}',
        '${max(0, _dartsEach - mineDone)} LEFT',
        '${_dartTotal(darts, 1 - side)}');

    if (darts.isNotEmpty && fly >= 1) {
      _text(
        canvas,
        '${player == side ? 'You' : 'Friend'}: '
        '${_dartScore(_point(darts.last))}   •   turn $turn',
        const Offset(50, 125),
        5,
      );
    }

    final aim = sight;
    if (aim != null) {
      final ring = _line(const Color(0xFF00E5FF), 0.7);
      canvas.drawCircle(aim, 3.5, ring);
      canvas.drawCircle(aim, 0.6, _fill(const Color(0xFF00E5FF)));
    }
  }

  @override
  bool shouldRepaint(_DartsPainter old) => true;
}

class _GolfPainter extends CustomPainter {
  final _Hole hole;
  final int number, strokes, side;
  final Offset ball;
  final Offset? pull;
  final List<int> totals;

  _GolfPainter({
    required this.hole,
    required this.number,
    required this.ball,
    required this.pull,
    required this.totals,
    required this.strokes,
    required this.side,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _setUp(canvas, size);
    canvas.drawRect(const Rect.fromLTWH(0, 0, _w, _h),
        _fill(const Color(0xFF1F5130)));

    // Bushes round the course
    for (var i = 0; i < 20; i++) {
      for (final x in [2.5, 97.5]) {
        canvas.drawCircle(
            Offset(x, 20 + i * 7.0), 3 + (i % 3).toDouble(),
            _fill(const Color(0xFF2E7D32)));
      }
    }

    // Wooden border and striped green
    canvas.drawRRect(
      RRect.fromRectAndRadius(_course.inflate(3), const Radius.circular(5)),
      _fill(const Color(0xFF9C6B3F)),
    );
    canvas.save();
    canvas.clipRect(_course);
    for (var i = 0; i < 13; i++) {
      canvas.drawRect(
        Rect.fromLTWH(_course.left, _course.top + i * 10.0, _course.width, 10),
        _fill(i.isEven ? const Color(0xFF57B947) : const Color(0xFF4DAA3E)),
      );
    }
    canvas.restore();

    // Tee, cup and flag
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: hole.tee, width: 14, height: 7),
        const Radius.circular(2),
      ),
      _fill(const Color(0x33000000)),
    );
    canvas.drawCircle(hole.cup, _cupSize + 0.6, _fill(Colors.white70));
    canvas.drawCircle(hole.cup, _cupSize, _fill(const Color(0xFF111111)));
    if ((ball - hole.cup).distance > 12) {
      canvas.drawLine(hole.cup, hole.cup - const Offset(0, 16),
          _line(Colors.white, 0.8));
      canvas.drawPath(
        Path()
          ..moveTo(hole.cup.dx, hole.cup.dy - 16)
          ..lineTo(hole.cup.dx + 9, hole.cup.dy - 13)
          ..lineTo(hole.cup.dx, hole.cup.dy - 10)
          ..close(),
        _fill(const Color(0xFFE53935)),
      );
    }

    for (final wall in hole.walls) {
      final block = RRect.fromRectAndRadius(wall, const Radius.circular(2));
      canvas.drawRRect(
          block.shift(const Offset(1, 2)), _fill(Colors.black26));
      canvas.drawRRect(block, _fill(const Color(0xFFB97F4B)));
      canvas.drawRRect(block, _line(const Color(0xFF6D4524), 0.7));
    }

    // Aiming line
    final aim = pull;
    if (aim != null && aim.distance > 8) {
      final reach = aim / 4;
      for (var i = 1; i <= 7; i++) {
        canvas.drawCircle(
            ball + reach * (i / 7), 1.3 - i * 0.1, _fill(Colors.white));
      }
      canvas.drawLine(ball, ball - reach * 0.6,
          _line(const Color(0xFFCFD8DC), 1.4));
    }

    canvas.drawCircle(
        ball + const Offset(0.8, 1.2), _ballSize, _fill(Colors.black38));
    _orb(canvas, ball, _ballSize, Colors.white, const Color(0xFFB0BEC5));

    _scores(canvas, '${totals[side]}', 'HOLE $number/5',
        '${totals[1 - side]}');
    _text(canvas, 'Strokes this hole: $strokes   •   fewest wins',
        const Offset(50, 148), 3.4, Colors.white70);
  }

  @override
  bool shouldRepaint(_GolfPainter old) => true;
}
