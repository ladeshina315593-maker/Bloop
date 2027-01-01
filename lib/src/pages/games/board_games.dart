import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../posts/posts.dart' show LiveName;
import '../profile/user_profile_screen.dart' show LivePhoto;

// Ayò Ọlọ́pọ́n, Draughts and Naija Ludo.
// In every game, player 0 made the room and player 1 joined.

CollectionReference<Map<String, dynamic>> get _games =>
    FirebaseFirestore.instance.collection('games');

String get _me => FirebaseAuth.instance.currentUser!.uid;

const _titles = {
  'ayo': 'Ayò Ọlọ́pọ́n',
  'draughts': 'Draughts',
  'ludo': 'Naija Ludo',
};

Map<String, dynamic> _setUp(String type) {
  if (type == 'ayo') {
    return {
      'pits': List.filled(12, 4),
      'score': [0, 0],
      'last': -1,
    };
  }
  if (type == 'draughts') {
    return {
      'board': List.generate(100, (i) {
        final row = i ~/ 10, column = i % 10;
        if ((row + column).isEven) return '';
        if (row < 4) return 'b';
        if (row > 5) return 'w';
        return '';
      }),
      'chain': -1, // a piece that must keep jumping
      'quiet': 0, // king moves with nothing captured
    };
  }
  return {
    'tokens': List.filled(8, -1), // 0-3 player 0, 4-7 player 1
    'dice': <int>[],
    'again': false,
    'note': '',
  };
}

Future<String> createBoardGame(String type, String opponent) async {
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
    'state': _setUp(type),
    'updatedAt': FieldValue.serverTimestamp(),
  });
  return game.id;
}

List<int> _ints(Object? list) =>
    [for (final n in list as List) (n as num).toInt()];

// ---------------- AYO RULES ----------------

bool _ownPit(int pit, int player) => pit ~/ 6 == player;

// Sows from one pit. Gives back the new pits and how many seeds were won.
(List<int>, int) _sow(List<int> pits, int from, int player) {
  final next = [...pits];
  var seeds = next[from];
  next[from] = 0;

  var at = from;
  while (seeds > 0) {
    at = (at + 1) % 12;
    if (at == from) continue; // never drop back into the starting hole
    next[at]++;
    seeds--;
  }

  final after = [...next];
  var won = 0;
  while (!_ownPit(at, player) && (after[at] == 2 || after[at] == 3)) {
    won += after[at];
    after[at] = 0;
    at = (at + 11) % 12;
  }

  // Taking every seed from your friend is not allowed: nothing is captured
  var left = 0;
  for (var i = 0; i < 12; i++) {
    if (!_ownPit(i, player)) left += after[i];
  }
  if (left == 0) return (next, 0);
  return (after, won);
}

bool _hasSeeds(List<int> pits, int player) =>
    List.generate(6, (i) => pits[player * 6 + i]).any((n) => n > 0);

List<int> _ayoMoves(List<int> pits, int player) {
  final all = [
    for (var i = player * 6; i < player * 6 + 6; i++)
      if (pits[i] > 0) i,
  ];
  if (_hasSeeds(pits, 1 - player)) return all;

  // The friend is empty: only moves that give them seeds
  return [
    for (final i in all)
      if (_hasSeeds(_sow(pits, i, player).$1, 1 - player)) i,
  ];
}

// ---------------- DRAUGHTS RULES ----------------

bool _mine(String piece, int player) =>
    piece.toLowerCase() == (player == 0 ? 'w' : 'b');

bool _isKing(String piece) => piece == 'W' || piece == 'B';

const _ways = [(-1, -1), (-1, 1), (1, -1), (1, 1)];

bool _inside(int r, int c) => r >= 0 && r < 10 && c >= 0 && c < 10;

// Squares a piece can jump to, with the square of the captured piece
Map<int, int> _jumps(List<String> board, int from, int player) {
  final result = <int, int>{};
  final king = _isKing(board[from]);

  for (final (dr, dc) in _ways) {
    var r = from ~/ 10 + dr, c = from % 10 + dc;
    while (king && _inside(r, c) && board[r * 10 + c].isEmpty) {
      r += dr;
      c += dc;
    }
    if (!_inside(r, c)) continue;
    final over = r * 10 + c;
    if (board[over].isEmpty || _mine(board[over], player)) continue;

    r += dr;
    c += dc;
    while (_inside(r, c) && board[r * 10 + c].isEmpty) {
      result[r * 10 + c] = over;
      if (!king) break;
      r += dr;
      c += dc;
    }
  }
  return result;
}

// Ordinary moves with no capture
List<int> _steps(List<String> board, int from, int player) {
  final result = <int>[];
  final king = _isKing(board[from]);
  final forward = player == 0 ? -1 : 1;

  for (final (dr, dc) in _ways) {
    if (!king && dr != forward) continue;
    var r = from ~/ 10 + dr, c = from % 10 + dc;
    while (_inside(r, c) && board[r * 10 + c].isEmpty) {
      result.add(r * 10 + c);
      if (!king) break;
      r += dr;
      c += dc;
    }
  }
  return result;
}

bool _mustJump(List<String> board, int player) => List.generate(100, (i) => i)
    .any((i) =>
        _mine(board[i], player) && _jumps(board, i, player).isNotEmpty);

bool _canMove(List<String> board, int player) => List.generate(100, (i) => i)
    .any((i) =>
        _mine(board[i], player) &&
        (_jumps(board, i, player).isNotEmpty ||
            _steps(board, i, player).isNotEmpty));

// ---------------- LUDO RULES ----------------

// The 52 boxes round the board as (column, row) on a 15 x 15 grid
const _track = [
  (1, 6), (2, 6), (3, 6), (4, 6), (5, 6), (6, 5), (6, 4), (6, 3), (6, 2),
  (6, 1), (6, 0), (7, 0), (8, 0), (8, 1), (8, 2), (8, 3), (8, 4), (8, 5),
  (9, 6), (10, 6), (11, 6), (12, 6), (13, 6), (14, 6), (14, 7), (14, 8),
  (13, 8), (12, 8), (11, 8), (10, 8), (9, 8), (8, 9), (8, 10), (8, 11),
  (8, 12), (8, 13), (8, 14), (7, 14), (6, 14), (6, 13), (6, 12), (6, 11),
  (6, 10), (6, 9), (5, 8), (4, 8), (3, 8), (2, 8), (1, 8), (0, 8), (0, 7),
  (0, 6), //
];

// Progress: -1 in the house, 0-50 round the board, 51-55 home lane, 56 done
int _box(int token, int progress) => ((token < 4 ? 0 : 26) + progress) % 52;

bool _canUse(List<int> tokens, int token, int die) {
  final at = tokens[token];
  if (at == -1) return die == 6;
  return at + die <= 56;
}

bool _anyUse(List<int> tokens, int player, List<int> dice) => dice.any((die) =>
    List.generate(4, (i) => player * 4 + i)
        .any((token) => _canUse(tokens, token, die)));

List<int> _moveToken(List<int> tokens, int token, int die) {
  final next = [...tokens];
  next[token] = next[token] == -1 ? 0 : next[token] + die;

  final at = next[token];
  if (at > 50) return next;
  final box = _box(token, at);
  if (box == 0 || box == 26) return next; // safe starting boxes

  for (var other = 0; other < 8; other++) {
    if (other ~/ 4 == token ~/ 4) continue;
    if (next[other] >= 0 &&
        next[other] <= 50 &&
        _box(other, next[other]) == box) {
      next[other] = -1;
    }
  }
  return next;
}

// ---------------- SCREEN ----------------

class BoardGameScreen extends StatefulWidget {
  final String gameId;

  const BoardGameScreen({super.key, required this.gameId});

  @override
  State<BoardGameScreen> createState() => _BoardGameScreenState();
}

class _BoardGameScreenState extends State<BoardGameScreen> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _stream =
      _games.doc(widget.gameId).snapshots();

  int _picked = -1; // chosen draughts piece
  int _die = 0; // chosen ludo die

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

  // Saves one turn. winner: null while playing, '' for a draw
  void _turn(
    Map<String, dynamic> data,
    Map<String, dynamic> state, {
    required String next,
    String? winner,
  }) {
    setState(() {
      _picked = -1;
      _die = 0;
    });
    _update({
      'state': state,
      'turn': next,
      'shot': (data['shot'] as num).toInt() + 1,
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

  // ----- Ayo -----

  void _playAyo(Map<String, dynamic> data, int pit) {
    final state = data['state'] as Map;
    final players = List<String>.from(data['players'] as List);
    final side = players.indexOf(_me);
    final pits = _ints(state['pits']);
    if (!_ayoMoves(pits, side).contains(pit)) return;

    final (after, won) = _sow(pits, pit, side);
    final score = _ints(state['score']);
    score[side] += won;

    var over = score[side] > 24 || (score[0] == 24 && score[1] == 24);
    // No move left, or the game is going round for ever
    final stuck = _ayoMoves(after, 1 - side).isEmpty ||
        (data['shot'] as num) >= 200;
    if (!over && stuck) {
      for (var i = 0; i < 12; i++) {
        score[i ~/ 6] += after[i];
        after[i] = 0;
      }
      over = true;
    }

    String? winner;
    if (over) {
      winner = score[0] == score[1]
          ? ''
          : players[score[0] > score[1] ? 0 : 1];
    }

    _turn(
      data,
      {'pits': after, 'score': score, 'last': pit},
      next: players[1 - side],
      winner: winner,
    );
  }

  Widget _ayo(Map<String, dynamic> data, int side, bool myTurn) {
    final state = data['state'] as Map;
    final pits = _ints(state['pits']);
    final score = _ints(state['score']);
    final last = (state['last'] as num).toInt();
    final allowed = myTurn ? _ayoMoves(pits, side) : const <int>[];

    Widget hole(int pit) {
      final can = allowed.contains(pit);
      return Expanded(
        child: AspectRatio(
          aspectRatio: 1,
          child: GestureDetector(
            onTap: can ? () => _playAyo(data, pit) : null,
            child: Container(
              margin: const EdgeInsets.all(3),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF5D3A1A),
                border: Border.all(
                  color: can
                      ? Colors.amber
                      : pit == last
                          ? Colors.white
                          : Colors.transparent,
                  width: 2.5,
                ),
              ),
              child: Text(
                '${pits[pit]}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final mine = side * 6, theirs = (1 - side) * 6;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('Friend has taken ${score[1 - side]} seeds'),
        const SizedBox(height: 12),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 8),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFFA9713C),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            children: [
              // The friend's row runs the other way, like a real board
              Row(children: [for (var i = 5; i >= 0; i--) hole(theirs + i)]),
              const SizedBox(height: 10),
              Row(children: [for (var i = 0; i < 6; i++) hole(mine + i)]),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'You have taken ${score[side]} seeds',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  // ----- Draughts -----

  void _tapSquare(Map<String, dynamic> data, int square) {
    final state = data['state'] as Map;
    final players = List<String>.from(data['players'] as List);
    final side = players.indexOf(_me);
    final board = List<String>.from(state['board'] as List);
    final chain = (state['chain'] as num).toInt();
    final from = chain >= 0 ? chain : _picked;

    if (_mine(board[square], side)) {
      if (chain < 0) setState(() => _picked = square);
      return;
    }
    if (from < 0) return;

    final jumping = _mustJump(board, side);
    final jumps = _jumps(board, from, side);
    final legal = jumping
        ? jumps.containsKey(square)
        : _steps(board, from, side).contains(square);
    if (!legal) return;

    final wasKing = _isKing(board[from]);
    board[square] = board[from];
    board[from] = '';

    var quiet = (state['quiet'] as num).toInt();
    quiet = wasKing && !jumping ? quiet + 1 : 0;

    if (jumping) {
      board[jumps[square]!] = '';
      // Keep jumping while there is another capture
      if (_jumps(board, square, side).isNotEmpty) {
        _turn(
          data,
          {'board': board, 'chain': square, 'quiet': 0},
          next: _me,
        );
        return;
      }
    }

    if (square ~/ 10 == (side == 0 ? 0 : 9)) {
      board[square] = board[square].toUpperCase();
    }

    String? winner;
    if (!_canMove(board, 1 - side)) {
      winner = _me;
    } else if (quiet >= 50) {
      winner = '';
    }

    _turn(
      data,
      {'board': board, 'chain': -1, 'quiet': quiet},
      next: players[1 - side],
      winner: winner,
    );
  }

  Widget _draughts(Map<String, dynamic> data, int side, bool myTurn) {
    final state = data['state'] as Map;
    final board = List<String>.from(state['board'] as List);
    final chain = (state['chain'] as num).toInt();
    final from = !myTurn ? -1 : (chain >= 0 ? chain : _picked);

    var targets = <int>[];
    if (from >= 0 && _mine(board[from], side)) {
      targets = _mustJump(board, side)
          ? _jumps(board, from, side).keys.toList()
          : _steps(board, from, side);
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: AspectRatio(
          aspectRatio: 1,
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 10,
            ),
            itemCount: 100,
            itemBuilder: (context, shown) {
              // Each player sees their own pieces at the bottom
              final i = side == 0 ? shown : 99 - shown;
              final piece = board[i];
              final dark = (i ~/ 10 + i % 10).isOdd;

              return GestureDetector(
                onTap: myTurn ? () => _tapSquare(data, i) : null,
                child: Container(
                  color: targets.contains(i)
                      ? Colors.green
                      : i == from
                          ? Colors.amber
                          : dark
                              ? const Color(0xFF777777)
                              : const Color(0xFFEDEDED),
                  padding: const EdgeInsets.all(3),
                  child: piece.isEmpty
                      ? null
                      : Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _mine(piece, 0)
                                ? Colors.white
                                : Colors.black,
                            border: Border.all(color: Colors.black54),
                          ),
                          alignment: Alignment.center,
                          child: _isKing(piece)
                              ? const Icon(
                                  Icons.star_rounded,
                                  color: Colors.amber,
                                  size: 20,
                                )
                              : null,
                        ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  // ----- Ludo -----

  void _roll(Map<String, dynamic> data, int side) {
    final state = data['state'] as Map;
    final players = List<String>.from(data['players'] as List);
    final tokens = _ints(state['tokens']);
    final random = Random.secure();
    final dice = [random.nextInt(6) + 1, random.nextInt(6) + 1];
    final doubleSix = dice[0] == 6 && dice[1] == 6;
    final usable = _anyUse(tokens, side, dice);

    _turn(
      data,
      {
        'tokens': tokens,
        'dice': usable ? dice : <int>[],
        'again': doubleSix,
        'note': usable ? '' : 'Rolled ${dice[0]} and ${dice[1]}: no move',
      },
      next: usable || doubleSix ? _me : players[1 - side],
    );
  }

  void _tapToken(Map<String, dynamic> data, int side, int token) {
    final state = data['state'] as Map;
    final players = List<String>.from(data['players'] as List);
    var tokens = _ints(state['tokens']);
    final dice = _ints(state['dice']);
    if (dice.isEmpty) return;

    var die = dice.contains(_die) ? _die : dice.first;
    // If the chosen die cannot move this seed, try the other one
    if (!_canUse(tokens, token, die)) {
      die = dice.firstWhere(
        (d) => _canUse(tokens, token, d),
        orElse: () => 0,
      );
      if (die == 0) return;
    }

    tokens = _moveToken(tokens, token, die);
    dice.remove(die);

    final won = List.generate(4, (i) => side * 4 + i)
        .every((t) => tokens[t] == 56);
    if (dice.isNotEmpty && !_anyUse(tokens, side, dice)) dice.clear();

    final again = state['again'] == true;
    _turn(
      data,
      {'tokens': tokens, 'dice': dice, 'again': again, 'note': ''},
      next: dice.isNotEmpty || again ? _me : players[1 - side],
      winner: won ? _me : null,
    );
  }

  Widget _ludo(Map<String, dynamic> data, int side, bool myTurn) {
    final state = data['state'] as Map;
    final tokens = _ints(state['tokens']);
    final dice = _ints(state['dice']);
    final note = state['note'] as String? ?? '';

    return Column(
      children: [
        Text('You are ${side == 0 ? 'red' : 'yellow'}'),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: LayoutBuilder(
                builder: (context, box) {
                  final cell = box.maxWidth / 15;
                  return GestureDetector(
                    onTapUp: !myTurn || dice.isEmpty
                        ? null
                        : (d) {
                            // The nearest of my seeds to the touch
                            int? best;
                            var nearest = cell * 1.3;
                            for (var t = side * 4; t < side * 4 + 4; t++) {
                              final far =
                                  (_LudoPainter.spot(tokens, t) * cell -
                                          d.localPosition)
                                      .distance;
                              final usable =
                                  dice.any((n) => _canUse(tokens, t, n));
                              if (usable && far < nearest) {
                                nearest = far;
                                best = t;
                              }
                            }
                            if (best != null) _tapToken(data, side, best);
                          },
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _LudoPainter(tokens),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        if (note.isNotEmpty) Text(note),
        const SizedBox(height: 6),
        if (myTurn && dice.isEmpty)
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.black),
            onPressed: () => _roll(data, side),
            child: const Text('Roll dice'),
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final die in dice)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: ChoiceChip(
                    label: Text('$die', style: const TextStyle(fontSize: 22)),
                    selected: die == (dice.contains(_die) ? _die : dice.first),
                    onSelected: myTurn
                        ? (_) => setState(() => _die = die)
                        : null,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  // ----- screen -----

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        final data = snapshot.data?.data();
        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: Colors.white,
            foregroundColor: Colors.black,
            elevation: 0,
            title: Text(_titles[data?['type']] ?? 'Game'),
          ),
          body: snapshot.hasError
              ? const Center(child: Text('Could not open this game'))
              : data == null
                  ? const Center(
                      child: CircularProgressIndicator(color: Colors.black),
                    )
                  : SafeArea(child: _game(data)),
        );
      },
    );
  }

  Widget _game(Map<String, dynamic> data) {
    final players = List<String>.from(data['players'] as List);
    final side = players[0] == _me ? 0 : 1;
    final opponent = players[1 - side];
    final status = data['status'] as String;
    final playing = status == 'playing';
    final myTurn = playing && data['turn'] == _me;

    String message;
    if (status == 'waiting') {
      message =
          side == 0 ? 'Waiting for your friend to join…' : 'You are invited';
    } else if (status == 'cancelled') {
      message = 'This game was cancelled';
    } else if (playing) {
      message = myTurn ? 'Your turn' : "Friend's turn";
    } else {
      final winner = data['winner'] as String? ?? '';
      message = winner.isEmpty
          ? 'Draw'
          : winner == _me
              ? 'You won 🎉'
              : 'You lost';
    }

    final board = switch (data['type']) {
      'ayo' => _ayo(data, side, myTurn),
      'draughts' => _draughts(data, side, myTurn),
      _ => _ludo(data, side, myTurn),
    };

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
        ),
        Expanded(child: board),
        Padding(
          padding: const EdgeInsets.all(10),
          child: Text(
            message,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        if (status == 'waiting' && side == 1)
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.black),
            onPressed: () => _update({'status': 'playing'}),
            child: const Text('Join game'),
          ),
        if (status == 'waiting')
          TextButton(
            onPressed: () => _update({'status': 'cancelled'}),
            child: Text(side == 0 ? 'Cancel room' : 'Decline'),
          ),
        if (playing)
          TextButton(
            onPressed: () => _resign(opponent),
            child: const Text('Resign', style: TextStyle(color: Colors.red)),
          ),
        const SizedBox(height: 6),
      ],
    );
  }
}

// ---------------- LUDO DRAWING ----------------

class _LudoPainter extends CustomPainter {
  final List<int> tokens;

  _LudoPainter(this.tokens);

  static const _red = Color(0xFFD32F2F);
  static const _yellow = Color(0xFFF9A825);

  // Where a seed sits, measured in boxes
  static Offset spot(List<int> tokens, int token) {
    final at = tokens[token];
    final first = token < 4;
    final n = token % 4;

    if (at == -1) {
      final house = first ? const Offset(1.9, 1.9) : const Offset(10.1, 10.1);
      return house + Offset((n % 2) * 2.2 + 0.0, (n ~/ 2) * 2.2 + 0.0);
    }
    if (at == 56) {
      return Offset(first ? 6.6 : 8.4, 6.6 + n * 0.6);
    }
    // Seeds on the same box are pushed a little apart
    final nudge = Offset((n - 1.5) * 0.14, (n - 1.5) * 0.1);
    if (at > 50) {
      final column = first ? at - 50 : 14 - (at - 50);
      return Offset(column + 0.5, 7.5) + nudge;
    }
    final (c, r) = _track[_box(token, at)];
    return Offset(c + 0.5, r + 0.5) + nudge;
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 15);
    final fill = Paint()..color = Colors.white;
    final line = Paint()
      ..color = Colors.black26
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.04;
    canvas.drawRect(const Rect.fromLTWH(0, 0, 15, 15), fill);

    // The four houses
    for (final (x, y, color) in const [
      (0.0, 0.0, _red),
      (9.0, 0.0, Color(0xFF9E9E9E)),
      (9.0, 9.0, _yellow),
      (0.0, 9.0, Color(0xFF9E9E9E)),
    ]) {
      fill.color = color;
      canvas.drawRect(Rect.fromLTWH(x, y, 6, 6), fill);
      fill.color = Colors.white;
      canvas.drawRect(Rect.fromLTWH(x + 0.8, y + 0.8, 4.4, 4.4), fill);
    }

    void square(int c, int r, Color color) {
      final rect = Rect.fromLTWH(c + 0.0, r + 0.0, 1, 1);
      fill.color = color;
      canvas.drawRect(rect, fill);
      canvas.drawRect(rect, line);
    }

    for (var i = 0; i < 52; i++) {
      final (c, r) = _track[i];
      square(
        c,
        r,
        i == 0
            ? _red
            : i == 26
                ? _yellow
                : Colors.white,
      );
    }
    for (var i = 1; i <= 5; i++) {
      square(i, 7, _red);
      square(14 - i, 7, _yellow);
    }

    fill.color = Colors.black87;
    canvas.drawRect(const Rect.fromLTWH(6, 6, 3, 3), fill);

    for (var t = 0; t < 8; t++) {
      final at = spot(tokens, t);
      fill.color = Colors.black;
      canvas.drawCircle(at, 0.42, fill);
      fill.color = t < 4 ? _red : _yellow;
      canvas.drawCircle(at, 0.34, fill);
    }
  }

  @override
  bool shouldRepaint(_LudoPainter old) => true;
}
