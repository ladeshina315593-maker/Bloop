import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show Supabase, FileOptions;

import '../../models/profile_model.dart';
import '../../repositories/profile_repository.dart';
import '../profile/user_profile_screen.dart';

// ---------------- DATA ----------------

class ChatService {
  static String get me => FirebaseAuth.instance.currentUser!.uid;

  static List<String> _members(String other) => [me, other]..sort();

  static DocumentReference<Map<String, dynamic>> chat(String other) =>
      FirebaseFirestore.instance
          .collection('chats')
          .doc(_members(other).join('_'));

  static Stream<QuerySnapshot<Map<String, dynamic>>> myChats() =>
      FirebaseFirestore.instance
          .collection('chats')
          .where('members', arrayContains: me)
          .snapshots();

  // Newest 50 messages, to save data
  static Stream<QuerySnapshot<Map<String, dynamic>>> messages(String other) =>
      chat(other)
          .collection('messages')
          .orderBy('createdAt', descending: true)
          .limit(50)
          .snapshots();

  static Future<void> send(
    String other, {
    String text = '',
    File? image,
    String? replyText,
  }) async {
    var imageUrl = '';

    if (image != null) {
      final ext = image.path.split('.').last.toLowerCase();
      final type = ext == 'png' || ext == 'webp' ? ext : 'jpeg';
      final path = '$me/chat_${DateTime.now().millisecondsSinceEpoch}.$type';
      final bucket = Supabase.instance.client.storage.from('avatars');
      await bucket.upload(
        path,
        image,
        fileOptions: FileOptions(contentType: 'image/$type'),
      );
      imageUrl = bucket.getPublicUrl(path);
    }

    final batch = FirebaseFirestore.instance.batch();

    batch.set(chat(other).collection('messages').doc(), {
      'senderId': me,
      'text': text,
      'imageUrl': imageUrl,
      'replyText': replyText,
      'createdAt': FieldValue.serverTimestamp(),
    });

    batch.set(
      chat(other),
      {
        'members': _members(other),
        'lastMessage': text.isEmpty ? '📷 Photo' : text,
        'updatedAt': FieldValue.serverTimestamp(),
        'unread': {other: FieldValue.increment(1), me: 0},
      },
      SetOptions(merge: true),
    );

    await batch.commit();
  }

  static Future<void> markRead(String other) async {
    try {
      await chat(other).update({'unread.$me': 0});
    } catch (_) {}
  }
}

// ---------------- CONVERSATION ----------------

class RealChatScreen extends StatefulWidget {
  final String otherUid;

  const RealChatScreen({super.key, required this.otherUid});

  @override
  State<RealChatScreen> createState() => _RealChatScreenState();
}

class _RealChatScreenState extends State<RealChatScreen> {
  final _text = TextEditingController();
  ProfileModel? _other;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _messageSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _chatSub;

  List<QueryDocumentSnapshot<Map<String, dynamic>>>? _messages;
  int _theyHaveNotRead = 0;
  String? _error;
  String? _replyText;
  QueryDocumentSnapshot<Map<String, dynamic>>? _editing;
  bool _sendingPhoto = false;

  @override
  void initState() {
    super.initState();

    ProfileRepository().getProfile(widget.otherUid).then((profile) {
      if (mounted) setState(() => _other = profile);
    }).catchError((_) {});

    _messageSub = ChatService.messages(widget.otherUid).listen(
      (snapshot) {
        if (!mounted) return;
        setState(() => _messages = snapshot.docs);

        if (snapshot.docs.isNotEmpty &&
            snapshot.docs.first.data()['senderId'] == widget.otherUid) {
          ChatService.markRead(widget.otherUid);
        }
      },
      onError: (e) {
        if (mounted) setState(() => _error = 'Could not load messages: $e');
      },
    );

    _chatSub = ChatService.chat(widget.otherUid).snapshots().listen(
      (snapshot) {
        final unread = snapshot.data()?['unread'] as Map<String, dynamic>?;
        if (mounted) {
          setState(() {
            _theyHaveNotRead =
                (unread?[widget.otherUid] as num?)?.toInt() ?? 0;
          });
        }
      },
      onError: (_) {},
    );

    ChatService.markRead(widget.otherUid);
  }

  @override
  void dispose() {
    _messageSub?.cancel();
    _chatSub?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  DateTime _date(Map<String, dynamic> data) =>
      (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;

    final editing = _editing;
    final reply = _replyText;
    _text.clear();
    setState(() {
      _editing = null;
      _replyText = null;
    });

    try {
      if (editing != null) {
        await editing.reference.update({'text': text, 'edited': true});
        if (_messages?.first.id == editing.id) {
          await ChatService.chat(widget.otherUid)
              .update({'lastMessage': text});
        }
      } else {
        await ChatService.send(widget.otherUid, text: text, replyText: reply);
      }
    } catch (e) {
      if (mounted && _text.text.isEmpty) _text.text = text;
      _say('Not sent: $e');
    }
  }

  Future<void> _sendPhoto(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      imageQuality: 75,
      maxWidth: 1080,
    );
    if (picked == null || !mounted) return;

    final caption = _text.text.trim();
    _text.clear();
    setState(() => _sendingPhoto = true);

    try {
      await ChatService.send(
        widget.otherUid,
        text: caption,
        image: File(picked.path),
        replyText: _replyText,
      );
      _replyText = null;
    } catch (e) {
      _say('Picture not sent: $e');
    }

    if (mounted) setState(() => _sendingPhoto = false);
  }

  void _choosePhoto() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_outlined),
              title: const Text('Gallery'),
              onTap: () {
                Navigator.pop(sheet);
                _sendPhoto(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Camera'),
              onTap: () {
                Navigator.pop(sheet);
                _sendPhoto(ImageSource.camera);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _delete(
    QueryDocumentSnapshot<Map<String, dynamic>> message,
  ) async {
    try {
      final newest = _messages?.first.id == message.id;
      await message.reference.delete();
      if (newest) {
        await ChatService.chat(widget.otherUid)
            .update({'lastMessage': 'Message deleted'});
      }
    } catch (e) {
      _say('Could not delete: $e');
    }
  }

  void _actions(QueryDocumentSnapshot<Map<String, dynamic>> message) {
    final data = message.data();
    final mine = data['senderId'] == ChatService.me;
    final text = data['text'] as String? ?? '';

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply),
              title: const Text('Reply'),
              onTap: () {
                Navigator.pop(sheet);
                setState(() {
                  _editing = null;
                  _replyText = text.isEmpty ? '📷 Photo' : text;
                });
              },
            ),
            if (text.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.copy_outlined),
                title: const Text('Copy'),
                onTap: () {
                  Navigator.pop(sheet);
                  Clipboard.setData(ClipboardData(text: text));
                },
              ),
            if (mine && text.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit message'),
                onTap: () {
                  Navigator.pop(sheet);
                  setState(() {
                    _replyText = null;
                    _editing = message;
                    _text.text = text;
                  });
                },
              ),
            if (mine)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text(
                  'Delete message',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () {
                  Navigator.pop(sheet);
                  _delete(message);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _openImage(String url) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
          body: Center(child: InteractiveViewer(child: Image.network(url))),
        ),
      ),
    );
  }

  String _dayLabel(DateTime date) {
    final now = DateTime.now();
    if (DateUtils.isSameDay(date, now)) return 'Today';
    if (DateUtils.isSameDay(date, now.subtract(const Duration(days: 1)))) {
      return 'Yesterday';
    }
    return MaterialLocalizations.of(context).formatMediumDate(date);
  }

  Widget _bubble(
    QueryDocumentSnapshot<Map<String, dynamic>> message,
    bool seen,
  ) {
    final data = message.data();
    final mine = data['senderId'] == ChatService.me;
    final text = data['text'] as String? ?? '';
    final imageUrl = data['imageUrl'] as String? ?? '';
    final reply = data['replyText'] as String?;
    final soft = mine ? Colors.white60 : Colors.black45;

    return GestureDetector(
      onLongPress: () => _actions(message),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(
            color: mine ? Colors.black : const Color(0xFFF1F1F1),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(mine ? 18 : 4),
              bottomRight: Radius.circular(mine ? 4 : 18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (reply != null && reply.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '↪ $reply',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: soft, fontSize: 11),
                  ),
                ),
              if (imageUrl.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: GestureDetector(
                    onTap: () => _openImage(imageUrl),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        imageUrl,
                        width: 220,
                        height: 240,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.grey,
                          size: 50,
                        ),
                      ),
                    ),
                  ),
                ),
              if (text.isNotEmpty)
                Text(
                  text,
                  style: TextStyle(
                    color: mine ? Colors.white : Colors.black,
                    fontSize: 14,
                    height: 1.4,
                  ),
                ),
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (data['edited'] == true)
                    Text('Edited  ', style: TextStyle(color: soft, fontSize: 9)),
                  Text(
                    TimeOfDay.fromDateTime(_date(data)).format(context),
                    style: TextStyle(color: soft, fontSize: 9),
                  ),
                  if (mine) ...[
                    const SizedBox(width: 4),
                    Icon(
                      message.metadata.hasPendingWrites
                          ? Icons.schedule
                          : seen
                              ? Icons.done_all
                              : Icons.done,
                      size: 14,
                      color: seen ? Colors.white : Colors.white60,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list() {
    if (_error != null) return Center(child: Text(_error!));

    final messages = _messages;
    if (messages == null) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.black),
      );
    }
    if (messages.isEmpty) {
      return const Center(child: Text('Say hi 👋'));
    }

    // My newest messages they have not read yet
    final unseen = <String>{};
    for (final message in messages) {
      if (unseen.length >= _theyHaveNotRead) break;
      if (message.data()['senderId'] == ChatService.me) {
        unseen.add(message.id);
      }
    }

    return ListView.builder(
      reverse: true,
      padding: const EdgeInsets.all(16),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[index];
        final date = _date(message.data());
        final newDay = index == messages.length - 1 ||
            !DateUtils.isSameDay(date, _date(messages[index + 1].data()));

        return Column(
          children: [
            if (newDay)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  _dayLabel(date),
                  style: const TextStyle(fontSize: 11, color: Colors.black45),
                ),
              ),
            _bubble(message, !unseen.contains(message.id)),
          ],
        );
      },
    );
  }

  Widget _composer() {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFFEEEEEE))),
      ),
      child: Column(
        children: [
          if (_sendingPhoto)
            const LinearProgressIndicator(color: Colors.black),
          if (_editing != null || _replyText != null)
            Row(
              children: [
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _editing != null
                        ? 'Editing message'
                        : 'Reply: $_replyText',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black54,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(() {
                    if (_editing != null) _text.clear();
                    _editing = null;
                    _replyText = null;
                  }),
                ),
              ],
            ),
          Row(
            children: [
              IconButton(
                onPressed: _sendingPhoto ? null : _choosePhoto,
                icon: const Icon(Icons.add_circle_outline, color: Colors.black),
              ),
              Expanded(
                child: TextField(
                  controller: _text,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: [LengthLimitingTextInputFormatter(1000)],
                  decoration: InputDecoration(
                    hintText: 'Write a message...',
                    filled: true,
                    fillColor: const Color(0xFFF5F5F5),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(25),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _send,
                child: const CircleAvatar(
                  radius: 22,
                  backgroundColor: Colors.black,
                  child: Icon(Icons.send_rounded,
                      color: Colors.white, size: 19),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final picture = _other?.profilePictureUrl;
    final tight = MediaQuery.of(context).orientation == Orientation.landscape &&
        MediaQuery.of(context).viewInsets.bottom > 0;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: tight
          ? null
          : AppBar(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
              foregroundColor: Colors.black,
              elevation: 0,
              titleSpacing: 0,
              title: GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => UserProfileScreen(uid: widget.otherUid),
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 19,
                      backgroundColor: const Color(0xFFEEEEEE),
                      backgroundImage: picture == null || picture.isEmpty
                          ? null
                          : NetworkImage(picture),
                      child: picture == null || picture.isEmpty
                          ? const Icon(Icons.person, color: Colors.black54)
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _other?.fullName ?? '',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (_other != null)
                            Text(
                              '@${_other!.username}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _list()),
            _composer(),
          ],
        ),
      ),
    );
  }
}

// ---------------- FIND SOMEONE ----------------

class FindPeopleScreen extends StatefulWidget {
  const FindPeopleScreen({super.key});

  @override
  State<FindPeopleScreen> createState() => _FindPeopleScreenState();
}

class _FindPeopleScreenState extends State<FindPeopleScreen> {
  List<ProfileModel> _people = [];
  bool _loading = true;
  String? _error;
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
    super.dispose();
  }

  Future<void> _search(String query) async {
    _query = query;
    try {
      final result = await FirebaseFirestore.instance
          .collection('users')
          .orderBy('username')
          .startAt([query])
          .endAt(['$query\uf8ff'])
          .limit(20)
          .get();

      if (!mounted || _query != query) return;

      setState(() {
        _people = result.docs
            .where((doc) => doc.id != ChatService.me)
            .map((doc) => ProfileModel.fromMap(doc.data()))
            .toList();
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not search: $e';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        title: const Text('New chat'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search by username',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) {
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
                  : _error != null
                      ? Center(child: Text(_error!))
                      : _people.isEmpty
                          ? const Center(child: Text('No one found'))
                          : ListView.builder(
                              itemCount: _people.length,
                              itemBuilder: (context, index) {
                                final person = _people[index];
                                final url = person.profilePictureUrl;

                                return ListTile(
                                  leading: CircleAvatar(
                                    backgroundColor: const Color(0xFFEEEEEE),
                                    backgroundImage:
                                        url == null || url.isEmpty
                                            ? null
                                            : NetworkImage(url),
                                    child: url == null || url.isEmpty
                                        ? const Icon(Icons.person,
                                            color: Colors.black54)
                                        : null,
                                  ),
                                  title: Text(person.fullName),
                                  subtitle: Text('@${person.username}'),
                                  onTap: () => Navigator.pushReplacement(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => RealChatScreen(
                                        otherUid: person.uid,
                                      ),
                                    ),
                                  ),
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
