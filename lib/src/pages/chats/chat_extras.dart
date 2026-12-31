import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show Supabase, FileOptions;

import '../../models/profile_model.dart';
import '../profile/user_profile_screen.dart';
import 'real_chat.dart';

FirebaseFirestore get _db => FirebaseFirestore.instance;

Widget chatAvatar(
  String? url, {
  double radius = 20,
  IconData icon = Icons.person,
}) {
  final has = url != null && url.isNotEmpty;
  return CircleAvatar(
    radius: radius,
    backgroundColor: const Color(0xFFEEEEEE),
    backgroundImage: has ? NetworkImage(url) : null,
    child: has ? null : Icon(icon, color: Colors.black54, size: radius),
  );
}

// ---------------- NAMES, PICTURES AND ONLINE STATUS ----------------

class People extends ChangeNotifier {
  final Map<String, ProfileModel> _profiles = {};
  final Map<String, Map<String, dynamic>> _presence = {};
  final List<StreamSubscription<dynamic>> _subs = [];
  final Set<String> _watched = {};

  void _watch(String uid) {
    if (!_watched.add(uid)) return;

    _subs.add(_db.collection('users').doc(uid).snapshots().listen((s) {
      final data = s.data();
      if (data == null) return;
      _profiles[uid] = ProfileModel.fromMap(data);
      notifyListeners();
    }, onError: (_) {}));

    _subs.add(_db.collection('presence').doc(uid).snapshots().listen((s) {
      _presence[uid] = s.data() ?? {};
      notifyListeners();
    }, onError: (_) {}));
  }

  ProfileModel? of(String uid) {
    _watch(uid);
    return _profiles[uid];
  }

  bool isOnline(String uid) {
    _watch(uid);
    final data = _presence[uid];
    final seen = data?['lastSeen'];
    if (data?['online'] != true || seen is! Timestamp) return false;
    return DateTime.now().difference(seen.toDate()).inSeconds < 150;
  }

  String status(String uid) {
    if (isOnline(uid)) return 'online';
    final seen = _presence[uid]?['lastSeen'];
    if (seen is! Timestamp) return '';
    final gap = DateTime.now().difference(seen.toDate());
    if (gap.inMinutes < 2) return 'active just now';
    if (gap.inHours < 1) return 'active ${gap.inMinutes}m ago';
    if (gap.inDays < 1) return 'active ${gap.inHours}h ago';
    return 'active ${gap.inDays}d ago';
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    super.dispose();
  }
}

// Tells others when I am using the app
class PresenceKeeper with WidgetsBindingObserver {
  Timer? _timer;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _resume();
  }

  void stop() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
  }

  void _resume() {
    _timer?.cancel();
    _write(true);
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _write(true));
  }

  Future<void> _write(bool online) async {
    try {
      await _db.collection('presence').doc(ChatService.me).set({
        'online': online,
        'lastSeen': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _resume();
    } else if (state == AppLifecycleState.paused) {
      _timer?.cancel();
      _write(false);
    }
  }
}

// ---------------- STICKERS ----------------

class StickerChoice {
  final String? url;
  final String? emoji;

  const StickerChoice({this.url, this.emoji});
}

CollectionReference<Map<String, dynamic>> get _favorites =>
    _db.collection('users').doc(ChatService.me).collection('stickers');

Future<void> addFavorite(String url) async {
  // One entry per picture
  final id = Uri.parse(url).pathSegments.last;
  await _favorites.doc(id).set({
    'url': url,
    'createdAt': FieldValue.serverTimestamp(),
  });
}

// Turns a picture into a small square sticker with round corners
Future<void> _makeSticker(String path) async {
  const size = 320.0;

  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  final image = (await codec.getNextFrame()).image;

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const box = Rect.fromLTWH(0, 0, size, size);
  canvas.clipRRect(
    RRect.fromRectAndRadius(box, const Radius.circular(48)),
  );

  final side = math.min(image.width, image.height).toDouble();
  final source = Rect.fromCenter(
    center: Offset(image.width / 2, image.height / 2),
    width: side,
    height: side,
  );
  canvas.drawImageRect(
    image,
    source,
    box,
    Paint()..filterQuality = FilterQuality.high,
  );

  final result = await recorder.endRecording().toImage(320, 320);
  final data = await result.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) throw StateError('Could not make sticker');

  final file =
      '${ChatService.me}/sticker_${DateTime.now().millisecondsSinceEpoch}.png';
  final bucket = Supabase.instance.client.storage.from('avatars');
  await bucket.uploadBinary(
    file,
    data.buffer.asUint8List(),
    fileOptions: const FileOptions(contentType: 'image/png'),
  );
  await addFavorite(bucket.getPublicUrl(file));
}

// WAYV's own stickers: one picture holding 12, 4 across and 3 down
const _wayvCount = 12;

Future<List<Uint8List>> _cutStickers() async {
  final file = await rootBundle.load('assets/images/wayv_stickers.png');
  final codec = await ui.instantiateImageCodec(
    file.buffer.asUint8List(file.offsetInBytes, file.lengthInBytes),
  );
  final sheet = (await codec.getNextFrame()).image;
  final cut = <Uint8List>[];

  for (var i = 0; i < _wayvCount; i++) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      sheet,
      Rect.fromLTWH((i % 4) * 320.0, (i ~/ 4) * 320.0, 320, 320),
      const Rect.fromLTWH(0, 0, 320, 320),
      Paint(),
    );
    final image = await recorder.endRecording().toImage(320, 320);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('Could not load stickers');
    cut.add(data.buffer.asUint8List());
  }
  return cut;
}

// Gives a built-in sticker a link. It is uploaded only the first time.
Future<String> _wayvStickerUrl(int number, Uint8List bytes) async {
  final path = '${ChatService.me}/sticker_wayv_$number.png';
  final bucket = Supabase.instance.client.storage.from('avatars');
  try {
    await bucket.uploadBinary(
      path,
      bytes,
      fileOptions: const FileOptions(contentType: 'image/png'),
    );
  } catch (e) {
    final text = e.toString().toLowerCase();
    // Already there from last time, which is fine
    if (!text.contains('exists') && !text.contains('409')) rethrow;
  }
  return bucket.getPublicUrl(path);
}

class StickerSheet extends StatefulWidget {
  const StickerSheet({super.key});

  @override
  State<StickerSheet> createState() => _StickerSheetState();
}

class _StickerSheetState extends State<StickerSheet> {
  static const _emojis = [
    '😂', '😍', '😭', '🥳', '😎', '🤝', '🙏', '👏', '💯', '🔥', '🐐', '❤️',
  ];

  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream =
      _favorites.orderBy('createdAt', descending: true).snapshots();
  bool _making = false;
  late final Future<List<Uint8List>> _wayv = _cutStickers();

  Future<void> _pick() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1080,
    );
    if (picked == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _making = true);
    try {
      await _makeSticker(picked.path);
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not make sticker: $e')),
      );
    }
    if (mounted) setState(() => _making = false);
  }

  // Tap sends it, holding saves it to favorites
  Future<void> _useWayv(
    int number,
    Uint8List bytes, {
    required bool send,
  }) async {
    if (_making) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _making = true);
    try {
      final url = await _wayvStickerUrl(number, bytes);
      if (send) {
        if (mounted) navigator.pop(StickerChoice(url: url));
        return;
      }
      await addFavorite(url);
      messenger.showSnackBar(
        const SnackBar(content: Text('Added to favorites')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Sticker problem: $e')),
      );
    }
    if (mounted) setState(() => _making = false);
  }

  Future<void> _remove(DocumentReference<Map<String, dynamic>> sticker) async {
    final yes = await ChatService.confirm(
      context,
      'Remove from favorites?',
      'Remove',
    );
    if (yes) await sticker.delete();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: 470,
        child: Column(
          children: [
            SizedBox(
              height: 62,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: [
                  for (final emoji in _emojis)
                    GestureDetector(
                      onTap: () => Navigator.pop(
                        context,
                        StickerChoice(emoji: emoji),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child:
                            Text(emoji, style: const TextStyle(fontSize: 34)),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            const Padding(
              padding: EdgeInsets.fromLTRB(10, 8, 10, 4),
              child: Text(
                'WAYV stickers (hold to save)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            SizedBox(
              height: 92,
              child: FutureBuilder<List<Uint8List>>(
                future: _wayv,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Center(child: Text('Stickers not found'));
                  }
                  final stickers = snapshot.data ?? [];

                  return ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    itemCount: stickers.length,
                    itemBuilder: (context, i) => GestureDetector(
                      onTap: () => _useWayv(i, stickers[i], send: true),
                      onLongPress: () =>
                          _useWayv(i, stickers[i], send: false),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Image.memory(stickers[i], width: 84, height: 84),
                      ),
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1),
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                'Favorites (hold to remove)',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            if (_making) const LinearProgressIndicator(color: Colors.black),
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _stream,
                builder: (context, snapshot) {
                  final docs = snapshot.data?.docs ?? [];

                  return GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                    ),
                    itemCount: docs.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return InkWell(
                          onTap: _making ? null : _pick,
                          child: Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF2F2F2),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.add_photo_alternate_outlined),
                                Text('Gallery', style: TextStyle(fontSize: 11)),
                              ],
                            ),
                          ),
                        );
                      }

                      final doc = docs[index - 1];
                      final url = doc.data()['url'] as String? ?? '';

                      return GestureDetector(
                        onTap: () =>
                            Navigator.pop(context, StickerChoice(url: url)),
                        onLongPress: () => _remove(doc.reference),
                        child: Image.network(
                          url,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.broken_image_outlined),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------- FIND PEOPLE ----------------

// Tap a person to chat, or tick several people for a group
class PeoplePicker extends StatefulWidget {
  final bool many;
  final Set<String> exclude;

  const PeoplePicker({super.key, this.many = false, this.exclude = const {}});

  @override
  State<PeoplePicker> createState() => _PeoplePickerState();
}

class _PeoplePickerState extends State<PeoplePicker> {
  final _box = TextEditingController();
  List<ProfileModel> _people = [];
  final Set<String> _picked = {};
  bool _loading = true;
  String _query = '';
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _wait?.cancel();
    _box.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    _query = query;
    try {
      final result = await _db
          .collection('users')
          .orderBy('username')
          .startAt([query])
          .endAt(['$query\uf8ff'])
          .limit(20)
          .get();

      if (!mounted || _query != query) return;
      setState(() {
        _people = result.docs
            .where((d) =>
                d.id != ChatService.me && !widget.exclude.contains(d.id))
            .map((d) => ProfileModel.fromMap(d.data()))
            .toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        title: Text(widget.many ? 'Add people' : 'New chat'),
        actions: [
          if (widget.many)
            TextButton(
              onPressed: _picked.isEmpty
                  ? null
                  : () => Navigator.pop(context, _picked.toList()),
              child: Text('Done (${_picked.length})'),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _box,
                decoration: InputDecoration(
                  hintText: 'Search by username',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _box.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _wait?.cancel();
                            setState(_box.clear);
                            _search('');
                          },
                        ),
                ),
                onChanged: (value) {
                  setState(() {});
                  _wait?.cancel();
                  _wait = Timer(const Duration(milliseconds: 400), () {
                    _search(value.trim().toLowerCase().replaceFirst('@', ''));
                  });
                },
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: Colors.black),
                    )
                  : _people.isEmpty
                      ? const Center(child: Text('No one found'))
                      : ListView.builder(
                          itemCount: _people.length,
                          itemBuilder: (context, index) {
                            final person = _people[index];
                            return ListTile(
                              leading:
                                  chatAvatar(person.profilePictureUrl),
                              title: Text(person.fullName),
                              subtitle: Text('@${person.username}'),
                              trailing: widget.many
                                  ? Icon(
                                      _picked.contains(person.uid)
                                          ? Icons.check_circle
                                          : Icons.circle_outlined,
                                    )
                                  : null,
                              onTap: () {
                                if (widget.many) {
                                  setState(() {
                                    if (!_picked.remove(person.uid)) {
                                      _picked.add(person.uid);
                                    }
                                  });
                                  return;
                                }
                                Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => RealChatScreen(
                                      otherUid: person.uid,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------- GROUPS ----------------

class NewGroupScreen extends StatefulWidget {
  const NewGroupScreen({super.key});

  @override
  State<NewGroupScreen> createState() => _NewGroupScreenState();
}

class _NewGroupScreenState extends State<NewGroupScreen> {
  final _name = TextEditingController();
  List<String> _members = [];
  File? _photo;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
      maxWidth: 512,
    );
    if (picked != null && mounted) {
      setState(() => _photo = File(picked.path));
    }
  }

  Future<void> _pickPeople() async {
    final result = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(builder: (_) => const PeoplePicker(many: true)),
    );
    if (result != null && mounted) setState(() => _members = result);
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    if (name.isEmpty || _members.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Add a name and at least one person')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final url = _photo == null
          ? ''
          : await ChatService.upload(_photo!, 'group');
      final id = 'group-${ChatService.chats.doc().id}';
      final everyone = [ChatService.me, ..._members];

      await ChatService.chats.doc(id).set({
        'isGroup': true,
        'name': name,
        'photoUrl': url,
        'createdBy': ChatService.me,
        'admins': [ChatService.me],
        'members': everyone,
        'lastMessage': 'Group created',
        'updatedAt': FieldValue.serverTimestamp(),
        'unread': {for (final uid in everyone) uid: 0},
      });

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => RealChatScreen(groupId: id)),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not create group: $e')),
      );
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        title: const Text('New group'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: GestureDetector(
                onTap: _pickPhoto,
                child: CircleAvatar(
                  radius: 48,
                  backgroundColor: const Color(0xFFEEEEEE),
                  backgroundImage: _photo == null ? null : FileImage(_photo!),
                  child: _photo == null
                      ? const Icon(Icons.add_a_photo_outlined,
                          color: Colors.black)
                      : null,
                ),
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _name,
              maxLength: 40,
              decoration: const InputDecoration(hintText: 'Group name'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _pickPeople,
              icon: const Icon(Icons.person_add_alt),
              label: Text(
                _members.isEmpty
                    ? 'Add people'
                    : '${_members.length} people added',
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _saving ? null : _create,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(_saving ? 'Creating...' : 'Create group'),
            ),
          ],
        ),
      ),
    );
  }
}

class GroupInfoScreen extends StatefulWidget {
  final String groupId;

  const GroupInfoScreen({super.key, required this.groupId});

  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends State<GroupInfoScreen> {
  final _people = People();
  bool _uploading = false;
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _stream =
      ChatService.chats.doc(widget.groupId).snapshots();

  @override
  void initState() {
    super.initState();
    _people.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _people.dispose();
    super.dispose();
  }

  Future<void> _change(Map<String, dynamic> data) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ChatService.chats.doc(widget.groupId).update(data);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not do that: $e')));
    }
  }

  Future<void> _add(List<String> current) async {
    final result = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(
        builder: (_) => PeoplePicker(many: true, exclude: current.toSet()),
      ),
    );
    if (result == null || !mounted) return;
    await _change({'members': FieldValue.arrayUnion(result)});
  }

  List<String> _adminsOf(Map<String, dynamic> data) =>
      List<String>.from(data['admins'] as List? ?? [data['createdBy']]);

  Future<void> _changeIcon() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
      maxWidth: 512,
    );
    if (picked == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _uploading = true);
    try {
      final url = await ChatService.upload(File(picked.path), 'group');
      await _change({'photoUrl': url});
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not change icon: $e')),
      );
    }
    if (mounted) setState(() => _uploading = false);
  }

  Future<void> _rename(String current) async {
    final controller = TextEditingController(text: current);
    final name = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Group name'),
        content: TextField(
          controller: controller,
          maxLength: 40,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || !mounted) return;
    await _change({'name': name});
  }

  void _viewProfile(String uid) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => UserProfileScreen(uid: uid)),
    );
  }

  // What an admin can do with a member
  void _memberOptions(String uid, bool isAdmin) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('View profile'),
              onTap: () {
                Navigator.pop(sheet);
                _viewProfile(uid);
              },
            ),
            ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: Text(isAdmin ? 'Remove as admin' : 'Make admin'),
              onTap: () {
                Navigator.pop(sheet);
                _change({
                  'admins': isAdmin
                      ? FieldValue.arrayRemove([uid])
                      : FieldValue.arrayUnion([uid]),
                });
              },
            ),
            ListTile(
              leading: const Icon(Icons.remove_circle_outline,
                  color: Colors.red),
              title: const Text(
                'Remove from group',
                style: TextStyle(color: Colors.red),
              ),
              onTap: () {
                Navigator.pop(sheet);
                _change({
                  'members': FieldValue.arrayRemove([uid]),
                  'admins': FieldValue.arrayRemove([uid]),
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _leave(List<String> members, List<String> admins) async {
    final yes = await ChatService.confirm(context, 'Leave group?', 'Leave');
    if (!yes || !mounted) return;
    final navigator = Navigator.of(context);

    // Never leave a group with no admin
    final others = members.where((uid) => uid != ChatService.me).toList();
    if (admins.length == 1 &&
        admins.first == ChatService.me &&
        others.isNotEmpty) {
      await _change({
        'admins': FieldValue.arrayUnion([others.first]),
      });
    }

    // Tell the group first, while I am still a member
    try {
      final user = await _db.collection('users').doc(ChatService.me).get();
      final name = user.data()?['fullName'] as String? ?? 'Someone';
      await ChatService.send(
        widget.groupId,
        members: members,
        isGroup: true,
        text: '$name left the group',
        system: true,
      );
    } catch (_) {}

    await _change({
      'members': FieldValue.arrayRemove([ChatService.me]),
      'admins': FieldValue.arrayRemove([ChatService.me]),
    });
    navigator.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        title: const Text('Group info'),
      ),
      body: SafeArea(
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _stream,
          builder: (context, snapshot) {
            final data = snapshot.data?.data();
            if (data == null) {
              return const Center(
                child: CircularProgressIndicator(color: Colors.black),
              );
            }

            final members = List<String>.from(data['members'] as List);
            final admins = _adminsOf(data);
            final admin = admins.contains(ChatService.me);
            final creator = data['createdBy'];
            final name = data['name'] as String? ?? 'Group';

            return ListView(
              children: [
                const SizedBox(height: 20),
                Center(
                  child: GestureDetector(
                    onTap: admin && !_uploading ? _changeIcon : null,
                    child: Stack(
                      children: [
                        chatAvatar(
                          data['photoUrl'] as String?,
                          radius: 50,
                          icon: Icons.groups,
                        ),
                        if (admin)
                          const Positioned(
                            right: 0,
                            bottom: 0,
                            child: CircleAvatar(
                              radius: 16,
                              backgroundColor: Colors.black,
                              child: Icon(
                                Icons.camera_alt,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (_uploading)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(60, 12, 60, 0),
                    child: LinearProgressIndicator(color: Colors.black),
                  ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (admin)
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => _rename(name),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                if (admin)
                  ListTile(
                    leading: const Icon(Icons.person_add_alt),
                    title: const Text('Add people'),
                    onTap: () => _add(members),
                  ),
                for (final uid in members)
                  ListTile(
                    leading: chatAvatar(_people.of(uid)?.profilePictureUrl),
                    title: Text(
                      uid == ChatService.me
                          ? 'You'
                          : _people.of(uid)?.fullName ?? '...',
                    ),
                    subtitle: Text(_people.status(uid)),
                    trailing: admins.contains(uid)
                        ? const Chip(
                            label:
                                Text('Admin', style: TextStyle(fontSize: 11)),
                          )
                        : null,
                    onTap: () {
                      // The group creator cannot be changed by others
                      if (admin && uid != ChatService.me && uid != creator) {
                        _memberOptions(uid, admins.contains(uid));
                      } else {
                        _viewProfile(uid);
                      }
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.red),
                  title: const Text(
                    'Leave group',
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () => _leave(members, admins),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
