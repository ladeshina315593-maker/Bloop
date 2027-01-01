import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../posts/posts.dart' show LiveName;
import '../profile/user_profile_screen.dart' show LivePhoto;

// Tic Tac Toe, Whot and Crazy Eights

CollectionReference<Map<String, dynamic>> get _games =>
    FirebaseFirestore.instance.collection('games');

String get _me => FirebaseAuth.instance.currentUser!.uid;

const _titles = {
  'tictactoe': 'Tic Tac Toe',
  'whot': 'Whot',
  'crazy8': 'Crazy Eights',
};

// A card is saved as "shape:number", for example "circle:5" or "♥:8"
String _shape(String card) => card.split(':')[0];
String _value(String card) => card.split(':')[1];

const _whotShapes = ['circle', 'triangle', 'cross', 'square', 'star'];
const _suits = ['♠', '♥', '♦', '♣'];
const _marks = {
  'circle': '●',
  'triangle': '▲',
  'cross': '✚',
  'square': '■',
  'star': '★',
  'whot': 'W',
};

String _mark(String shape) => _marks[shape] ?? shape;

List<String> _whotDeck() {
  const numbers = {
    'circle': [1, 2, 3, 4, 5, 7, 8, 10, 11, 12, 13, 14],
    'triangle': [1, 2, 3, 4, 5, 7, 8, 10, 11, 12, 13, 14],
    'cross': [1, 2, 3, 5, 7, 10, 11, 13, 14],
    'square': [1, 2, 3, 5, 7, 10, 11, 13, 14],
    'star': [1, 2, 3, 4, 5, 7, 8],
  };
  return [
    for (final entry in numbers.entries)
      for (final n in entry.value) '${entry.key}:$n',
    for (var i = 0; i < 5; i++) 'whot:20',
  ];
}

List<String> _eightsDeck() => [
      for (final suit in _suits)
        for (final rank in const [
          'A', '2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', //
        ])
          '$suit:$rank',
    ];

Map<String, dynamic> _deal(String type, String first, String second) {
  if (type == 'tictactoe') {
    return {'board': List.filled(9, '')};
  }

  final whot = type == 'whot';
  final deck = (whot ? _whotDeck() : _eightsDeck())..shuffle(Random.secure());
  List<String> take(int n) => List.generate(n, (_) => deck.removeLast());

  final size = whot ? 5 : 7;
  final hands = {first: take(size), second: take(size)};

  // The first card on the table should not be a special one
  final special = whot ? const ['1', '2', '5', '8', '14', '20'] : const ['8'];
  final start = deck.lastWhere((card) => !special.contains(_value(card)));
  deck.remove(start);

  return {
    'deck': deck,
    'pile': [start],
    'hands': hands,
    'call': '', // shape chosen after a Whot or an 8
    'note': '',
  };
}

Future<String> createTurnGame(String type, String opponent) async {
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
    'state': _deal(type, _me, opponent),
    'updatedAt': FieldValue.serverTimestamp(),
  });
  return game.id;
}

class TurnGameScreen extends StatefulWidget {
  final String gameId;

  const TurnGameScreen({super.key, required this.gameId});

  @override
  State<TurnGameScreen> createState() => _TurnGameScreenState();
}

class _TurnGameScreenState extends State<TurnGameScreen> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _stream =
      _games.doc(widget.gameId).snapshots();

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

  // Saves one turn
  void _turn(
    Map<String, dynamic> data,
    Map<String, dynamic> state, {
    required String next,
    String? winner, // null while the game goes on, '' for a draw
  }) {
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

  // ----- tic tac toe -----

  void _mark9(Map<String, dynamic> data, int cell, String opponent) {
    final board = List<String>.from((data['state'] as Map)['board'] as List);
    if (board[cell].isNotEmpty) return;
    final players = List<String>.from(data['players'] as List);
    final sign = players[0] == _me ? 'X' : 'O';
    board[cell] = sign;

    const lines = [
      [0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], //
      [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6],
    ];
    final won = lines.any((line) => line.every((i) => board[i] == sign));

    _turn(
      data,
      {'board': board},
      next: opponent,
      winner: won
          ? _me
          : board.every((c) => c.isNotEmpty)
              ? ''
              : null,
    );
  }

  Widget _grid(Map<String, dynamic> data, bool myTurn, String opponent) {
    final board = List<String>.from((data['state'] as Map)['board'] as List);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: AspectRatio(
          aspectRatio: 1,
          child: GridView.count(
            crossAxisCount: 3,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < 9; i++)
                GestureDetector(
                  onTap: myTurn ? () => _mark9(data, i, opponent) : null,
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F1F1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      board[i],
                      style: TextStyle(
                        fontSize: 54,
                        fontWeight: FontWeight.w900,
                        color: board[i] == 'X' ? Colors.black : Colors.grey,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ----- card games -----

  // A fresh copy of the cards that we can change
  Map<String, dynamic> _copy(Map<String, dynamic> data) {
    final state = data['state'] as Map;
    final hands = state['hands'] as Map;
    return {
      'deck': List<String>.from(state['deck'] as List),
      'pile': List<String>.from(state['pile'] as List),
      'hands': {
        for (final uid in hands.keys)
          uid as String: List<String>.from(hands[uid] as List),
      },
      'call': state['call'] as String? ?? '',
      'note': state['note'] as String? ?? '',
    };
  }

  void _draw(Map<String, dynamic> state, String who, int count) {
    final deck = state['deck'] as List<String>;
    final pile = state['pile'] as List<String>;
    final hand = (state['hands'] as Map<String, List<String>>)[who]!;

    for (var i = 0; i < count; i++) {
      if (deck.isEmpty) {
        // Shuffle the played cards back, but keep the top one
        if (pile.length < 2) return;
        final top = pile.removeLast();
        deck.addAll(pile..shuffle());
        pile
          ..clear()
          ..add(top);
      }
      hand.add(deck.removeLast());
    }
  }

  bool _fits(String type, Map<String, dynamic> state, String card) {
    final top = (state['pile'] as List).last as String;
    final call = state['call'] as String;
    final wild = type == 'whot' ? _shape(card) == 'whot' : _value(card) == '8';
    if (wild) return true;
    if (call.isNotEmpty) return _shape(card) == call;
    return _shape(card) == _shape(top) || _value(card) == _value(top);
  }

  Future<String?> _askShape(String type) {
    final choices = type == 'whot' ? _whotShapes : _suits;
    return showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Which shape next?'),
        children: [
          for (final shape in choices)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialog, shape),
              child: Text(
                type == 'whot' ? '${_mark(shape)}  $shape' : shape,
                style: const TextStyle(fontSize: 20),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _play(
    Map<String, dynamic> data,
    String card,
    String opponent,
  ) async {
    final type = data['type'] as String;
    final state = _copy(data);
    if (!_fits(type, state, card)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('That card does not match')),
        );
      return;
    }

    final whot = type == 'whot';
    final value = _value(card);
    var call = '';
    if (whot ? _shape(card) == 'whot' : value == '8') {
      final chosen = await _askShape(type);
      if (chosen == null || !mounted) return;
      call = chosen;
    }

    final hand = (state['hands'] as Map<String, List<String>>)[_me]!;
    hand.remove(card);
    (state['pile'] as List<String>).add(card);
    state['call'] = call;

    var again = false;
    var note = '';
    if (whot) {
      switch (value) {
        case '1':
          again = true;
          note = 'Hold on';
        case '2':
          _draw(state, opponent, 2);
          again = true;
          note = 'Pick two';
        case '5':
          _draw(state, opponent, 3);
          again = true;
          note = 'Pick three';
        case '8':
          again = true;
          note = 'Suspension';
        case '14':
          _draw(state, opponent, 1);
          again = true;
          note = 'General market';
      }
    }
    state['note'] = note;

    _turn(
      data,
      state,
      next: again ? _me : opponent,
      winner: hand.isEmpty ? _me : null,
    );
  }

  void _market(Map<String, dynamic> data, String opponent) {
    final state = _copy(data);
    _draw(state, _me, 1);
    state['note'] = '';
    _turn(data, state, next: opponent);
  }

  Widget _card(String card, {VoidCallback? onTap}) {
    final shape = _shape(card);
    final red = shape == '♥' || shape == '♦';
    final color = _whotShapes.contains(shape) || shape == 'whot'
        ? const Color(0xFF8B1E2D)
        : red
            ? Colors.red
            : Colors.black;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 58,
        height: 84,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFCCCCCC)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _value(card),
              style: TextStyle(
                color: color,
                fontSize: 20,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(_mark(shape), style: TextStyle(color: color, fontSize: 24)),
          ],
        ),
      ),
    );
  }

  Widget _cards(
    Map<String, dynamic> data,
    bool started,
    bool myTurn,
    String opponent,
  ) {
    final state = _copy(data);
    final hands = state['hands'] as Map<String, List<String>>;
    final mine = hands[_me]!;
    final call = state['call'] as String;
    final note = state['note'] as String;

    if (!started) {
      return const Center(child: Text('Cards are shuffled and ready'));
    }

    return Column(
      children: [
        Text('Friend has ${hands[opponent]!.length} cards'),
        const Spacer(),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _card((state['pile'] as List<String>).last),
            const SizedBox(width: 18),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.black),
              onPressed: myTurn ? () => _market(data, opponent) : null,
              child: Text(data['type'] == 'whot' ? 'Market' : 'Draw'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (call.isNotEmpty)
          Text(
            'Play: ${_mark(call)}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        if (note.isNotEmpty) Text(note),
        const Spacer(),
        SizedBox(
          height: 190,
          child: SingleChildScrollView(
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final card in mine)
                  _card(
                    card,
                    onTap: myTurn ? () => _play(data, card, opponent) : null,
                  ),
              ],
            ),
          ),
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
    final host = players[0] == _me;
    final opponent = host ? players[1] : players[0];
    final status = data['status'] as String;
    final playing = status == 'playing';
    final myTurn = playing && data['turn'] == _me;

    String message;
    if (status == 'waiting') {
      message = host ? 'Waiting for your friend to join…' : 'You are invited';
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

    return Column(
      children: [
        ListTile(
          leading: LivePhoto(uid: opponent),
          title: LiveName(
            uid: opponent,
            fallback: 'Friend',
            builder: (name) => Text(
              name,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          subtitle: data['type'] == 'tictactoe'
              ? Text('You are ${host ? 'X' : 'O'}')
              : null,
        ),
        Expanded(
          child: data['type'] == 'tictactoe'
              ? _grid(data, myTurn, opponent)
              : _cards(data, status != 'waiting', myTurn, opponent),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            message,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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
}
