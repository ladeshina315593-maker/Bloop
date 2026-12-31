import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../../services/notify.dart';
import '../chats/chat_extras.dart' show People, chatAvatar;
import '../chats/real_chat.dart' show ChatService;
import '../profile/user_profile_screen.dart'
    show LivePhoto, UserProfileScreen;
import 'package:supabase_flutter/supabase_flutter.dart'
    show Supabase, FileOptions;

// ---------------- DATA ----------------

const postCategories = [
  'Sports',
  'Games',
  'Music',
  'Comedy',
  'Fashion',
  'Food',
  'Other',
];

class Post {
  final String id;
  final String uid;
  final String username;
  final String? userPhotoUrl;
  final String imageUrl;
  final String caption;
  final String category;
  final DateTime createdAt;

  const Post({
    required this.id,
    required this.uid,
    required this.username,
    required this.userPhotoUrl,
    required this.imageUrl,
    required this.caption,
    required this.category,
    required this.createdAt,
  });

  factory Post.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final map = doc.data() ?? {};
    return Post(
      id: doc.id,
      uid: map['uid'] as String? ?? '',
      username: map['username'] as String? ?? '',
      userPhotoUrl: map['userPhotoUrl'] as String?,
      imageUrl: map['imageUrl'] as String? ?? '',
      caption: map['caption'] as String? ?? '',
      category: map['category'] as String? ?? 'Other',
      createdAt:
          (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

class PostRepository {
  CollectionReference<Map<String, dynamic>> get _posts =>
      FirebaseFirestore.instance.collection('posts');

  // Only the newest 60, to save data
  Stream<List<Post>> latest() {
    return _posts
        .orderBy('createdAt', descending: true)
        .limit(60)
        .snapshots()
        .map((s) => s.docs.map(Post.fromDoc).toList());
  }

  Stream<List<Post>> byUser(String uid) {
    return _posts.where('uid', isEqualTo: uid).snapshots().map((s) {
      final list = s.docs.map(Post.fromDoc).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Future<void> create(File image, String caption, String category) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final user =
        await FirebaseFirestore.instance.collection('users').doc(uid).get();
    final profile = user.data();
    if (profile == null) throw StateError('Profile not found');

    final ext = image.path.split('.').last.toLowerCase();
    final type = ext == 'png' || ext == 'webp' ? ext : 'jpeg';
    final path = '$uid/post_${DateTime.now().millisecondsSinceEpoch}.$type';
    final bucket = Supabase.instance.client.storage.from('avatars');

    await bucket.upload(
      path,
      image,
      fileOptions: FileOptions(contentType: 'image/$type'),
    );

    try {
      final ref = await _posts.add({
        'uid': uid,
        'username': profile['username'],
        'userPhotoUrl': profile['profilePictureUrl'],
        'imageUrl': bucket.getPublicUrl(path),
        'caption': caption.trim(),
        'category': category,
        'createdAt': FieldValue.serverTimestamp(),
      });
      sendAlert('post', postId: ref.id);
    } catch (_) {
      // Do not leave a picture with no post
      await bucket.remove([path]);
      rethrow;
    }
  }

  Future<void> delete(Post post) async {
    await _posts.doc(post.id).delete();
    final name = Uri.parse(post.imageUrl).pathSegments.last;
    await Supabase.instance.client.storage
        .from('avatars')
        .remove(['${post.uid}/$name']);
  }

  Future<void> deleteAllFor(String uid) async {
    final snapshot = await _posts.where('uid', isEqualTo: uid).get();
    for (final doc in snapshot.docs) {
      await doc.reference.delete();
    }
  }
}

// ---------------- NEW POST SCREEN ----------------

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final _caption = TextEditingController();
  File? _image;
  String _category = 'Other';
  bool _posting = false;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
      maxWidth: 1080,
    );
    if (picked == null || !mounted) return;
    setState(() => _image = File(picked.path));
  }

  Future<void> _post() async {
    final image = _image;
    if (image == null) return;

    setState(() => _posting = true);

    try {
      await PostRepository().create(image, _caption.text, _category);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _posting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not post: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        title: const Text(
          'New Post',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            GestureDetector(
              onTap: _posting ? null : _pick,
              child: Container(
                height: 320,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F7F7),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: _image == null
                    ? const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 55,
                            color: Colors.black45,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Tap to choose a picture',
                            style: TextStyle(color: Colors.black45),
                          ),
                        ],
                      )
                    : Image.file(_image!, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _caption,
              maxLength: 500,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Write a caption...',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Where should it show?',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final name in postCategories)
                  ChoiceChip(
                    label: Text(name),
                    selected: _category == name,
                    showCheckmark: false,
                    selectedColor: Colors.black,
                    backgroundColor: const Color(0xFFF2F2F2),
                    labelStyle: TextStyle(
                      color: _category == name ? Colors.white : Colors.black,
                    ),
                    onSelected: _posting
                        ? null
                        : (_) => setState(() => _category = name),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _image == null || _posting ? null : _post,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              child: Text(_posting ? 'Posting...' : 'Post'),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------- LIKE, COMMENT, SHARE, SAVE ----------------

DocumentReference<Map<String, dynamic>> _postDoc(String id) =>
    FirebaseFirestore.instance.collection('posts').doc(id);

void _say(ScaffoldMessengerState messenger, String text) {
  messenger.showSnackBar(SnackBar(content: Text(text)));
}

Future<Uint8List> _download(String url) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(Uri.parse(url));
    final response = await request.close();
    if (response.statusCode != 200) {
      throw HttpException('Could not load picture');
    }
    return await consolidateHttpClientResponseBytes(response);
  } finally {
    client.close();
  }
}

Future<void> savePostToGallery(BuildContext context, Post post) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    if (!await Gal.hasAccess()) await Gal.requestAccess();
    await Gal.putImageBytes(await _download(post.imageUrl));
    _say(messenger, 'Saved to your gallery');
  } catch (e) {
    _say(messenger, 'Could not save: $e');
  }
}

// Share to friends inside WAYV
Future<void> sharePost(BuildContext context, Post post) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    builder: (_) => _ShareSheet(
      post: post,
      outside: () => _shareOutside(context, post),
    ),
  );
}

// WhatsApp and other apps
Future<void> _shareOutside(BuildContext context, Post post) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final ext = post.imageUrl.split('.').last;
    final file = File('${Directory.systemTemp.path}/wayv_${post.id}.$ext');
    await file.writeAsBytes(await _download(post.imageUrl));

    final text = post.caption.isEmpty
        ? '@${post.username} on WAYV'
        : '${post.caption}\n\n@${post.username} on WAYV';

    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: text),
    );
  } catch (e) {
    _say(messenger, 'Could not share: $e');
  }
}

// One friend or group I can send to
class _Target {
  final String chatId;
  final List<String> members;
  final bool isGroup;
  final Map<String, dynamic> chat;

  const _Target(this.chatId, this.members, this.isGroup, this.chat);
}

class _ShareSheet extends StatefulWidget {
  final Post post;
  final VoidCallback outside;

  const _ShareSheet({required this.post, required this.outside});

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final _people = People();
  List<_Target>? _targets;
  final Set<String> _sending = {};
  final Set<String> _sent = {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _people.addListener(_refresh);
    _people.of(widget.post.uid);
    _load();
  }

  @override
  void dispose() {
    _people.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  // My chats first, then people I follow
  Future<void> _load() async {
    try {
      final me = ChatService.me;
      final chats = (await ChatService.myChats().first).docs.toList();
      DateTime time(Map<String, dynamic> data) =>
          (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime(2000);
      chats.sort((a, b) => time(b.data()).compareTo(time(a.data())));

      final targets = <_Target>[
        for (final doc in chats)
          _Target(
            doc.id,
            List<String>.from(doc.data()['members'] as List? ?? const []),
            doc.data()['isGroup'] == true,
            doc.data(),
          ),
      ];

      final following = await FirebaseFirestore.instance
          .collection('users')
          .doc(me)
          .collection('following')
          .get();
      final have = {for (final target in targets) target.chatId};
      for (final doc in following.docs) {
        final id = ChatService.directId(doc.id);
        if (have.contains(id)) continue;
        targets.add(_Target(id, [me, doc.id]..sort(), false, const {}));
      }

      if (mounted) setState(() => _targets = targets);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not load friends: $e');
    }
  }

  Future<void> _send(_Target target) async {
    final post = widget.post;
    final author = _people.of(post.uid)?.fullName ?? post.username;
    setState(() {
      _sending.add(target.chatId);
      _error = null;
    });

    try {
      await ChatService.send(
        target.chatId,
        members: target.members,
        isGroup: target.isGroup,
        text: post.caption.isEmpty
            ? 'Post by $author'
            : 'Post by $author\n${post.caption}',
        imageUrl: post.imageUrl,
        postId: post.id,
      );
      _sent.add(target.chatId);
    } catch (e) {
      _error = 'Not sent: $e';
    }

    if (mounted) setState(() => _sending.remove(target.chatId));
  }

  Widget _row(_Target target) {
    String name;
    String? picture;

    if (target.isGroup) {
      name = target.chat['name'] as String? ?? 'Group';
      picture = target.chat['photoUrl'] as String?;
    } else {
      final other = target.members.firstWhere(
        (uid) => uid != ChatService.me,
        orElse: () => ChatService.me,
      );
      name = _people.of(other)?.fullName ?? '...';
      picture = _people.of(other)?.profilePictureUrl;
    }

    final sent = _sent.contains(target.chatId);
    final sending = _sending.contains(target.chatId);

    return ListTile(
      leading: chatAvatar(
        picture,
        icon: target.isGroup ? Icons.groups : Icons.person,
      ),
      title: Text(name, overflow: TextOverflow.ellipsis),
      trailing: FilledButton(
        onPressed: sent || sending ? null : () => _send(target),
        style: FilledButton.styleFrom(backgroundColor: Colors.black),
        child: Text(sent ? 'Sent' : sending ? '...' : 'Send'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final targets = _targets;

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.65,
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(14),
            child: Text(
              'Send to',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          Expanded(
            child: targets == null
                ? Center(
                    child: _error != null
                        ? const SizedBox()
                        : const CircularProgressIndicator(
                            color: Colors.black,
                          ),
                  )
                : targets.isEmpty
                    ? const Center(
                        child: Text('Follow or chat someone first'),
                      )
                    : ListView(
                        children: [for (final t in targets) _row(t)],
                      ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.ios_share),
            title: const Text('Share outside WAYV'),
            onTap: () {
              Navigator.pop(context);
              widget.outside();
            },
          ),
        ],
      ),
    );
  }
}

// The person's normal name, always up to date
class LiveName extends StatefulWidget {
  final String uid;
  final String fallback;
  final Widget Function(String name) builder;

  const LiveName({
    super.key,
    required this.uid,
    required this.fallback,
    required this.builder,
  });

  @override
  State<LiveName> createState() => _LiveNameState();
}

class _LiveNameState extends State<LiveName> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _stream =
      FirebaseFirestore.instance
          .collection('users')
          .doc(widget.uid)
          .snapshots();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        final name = snapshot.data?.data()?['fullName'] as String?;
        return widget.builder(name ?? widget.fallback);
      },
    );
  }
}

// The three dots at the top of a post
class PostMenuButton extends StatelessWidget {
  final Post post;

  const PostMenuButton({super.key, required this.post});

  Future<void> _delete(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Delete this post?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (yes != true) return;

    try {
      await PostRepository().delete(post);
    } catch (e) {
      _say(messenger, 'Could not delete: $e');
    }
  }

  void _open(BuildContext context) {
    final mine = post.uid == FirebaseAuth.instance.currentUser?.uid;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.download_outlined),
              title: const Text('Save to gallery'),
              onTap: () {
                Navigator.pop(sheet);
                savePostToGallery(context, post);
              },
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('Share'),
              onTap: () {
                Navigator.pop(sheet);
                sharePost(context, post);
              },
            ),
            if (post.caption.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.copy_outlined),
                title: const Text('Copy caption'),
                onTap: () {
                  Navigator.pop(sheet);
                  Clipboard.setData(ClipboardData(text: post.caption));
                  _say(ScaffoldMessenger.of(context), 'Caption copied');
                },
              ),
            if (mine)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.red),
                title: const Text(
                  'Delete post',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () {
                  Navigator.pop(sheet);
                  _delete(context);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () => _open(context),
      icon: const Icon(Icons.more_horiz, color: Colors.black),
    );
  }
}

// The row of buttons under a post
class PostActions extends StatefulWidget {
  final Post post;

  const PostActions({super.key, required this.post});

  @override
  State<PostActions> createState() => _PostActionsState();
}

class _PostActionsState extends State<PostActions> {
  late Stream<QuerySnapshot<Map<String, dynamic>>> _likes;
  int _comments = 0;

  @override
  void initState() {
    super.initState();
    _likes = _postDoc(widget.post.id).collection('likes').snapshots();
    _countComments();
  }

  Future<void> _countComments() async {
    try {
      final result = await _postDoc(widget.post.id)
          .collection('comments')
          .count()
          .get();
      if (mounted) setState(() => _comments = result.count ?? 0);
    } catch (_) {}
  }

  Future<void> _toggleLike(bool liked) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final messenger = ScaffoldMessenger.of(context);
    final like = _postDoc(widget.post.id).collection('likes').doc(uid);

    try {
      if (liked) {
        await like.delete();
      } else {
        await like.set({'createdAt': FieldValue.serverTimestamp()});
        sendAlert('like', postId: widget.post.id);
      }
    } catch (e) {
      _say(messenger, 'Could not like: $e');
    }
  }

  Future<void> _openComments() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      builder: (_) => _CommentsSheet(post: widget.post),
    );
    if (mounted) _countComments();
  }

  Widget _button(IconData icon, VoidCallback onTap, {Color? color}) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(icon, color: color ?? Colors.black, size: 24),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _likes,
      builder: (context, snapshot) {
        final likes = snapshot.data?.docs ?? [];
        final uid = FirebaseAuth.instance.currentUser?.uid;
        final liked = likes.any((doc) => doc.id == uid);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 5, 12, 0),
              child: Row(
                children: [
                  _button(
                    liked ? Icons.favorite : Icons.favorite_border,
                    () => _toggleLike(liked),
                    color: liked ? Colors.red : null,
                  ),
                  _button(Icons.chat_bubble_outline, _openComments),
                  _button(
                    Icons.send_outlined,
                    () => sharePost(context, widget.post),
                  ),
                  const Spacer(),
                  _button(
                    Icons.bookmark_border,
                    () => savePostToGallery(context, widget.post),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 17),
              child: Text(
                '${likes.length} ${likes.length == 1 ? 'like' : 'likes'}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 5),
            if (_comments > 0)
              GestureDetector(
                onTap: _openComments,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(17, 0, 17, 5),
                  child: Text(
                    'View comments ($_comments)',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black45,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CommentsSheet extends StatefulWidget {
  final Post post;

  const _CommentsSheet({required this.post});

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _text = TextEditingController();
  final _focus = FocusNode();
  late final CollectionReference<Map<String, dynamic>> _comments;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream;
  bool _sending = false;

  // Who I am replying to
  String? _parentId;
  String? _replyTo;

  @override
  void initState() {
    super.initState();
    _comments = _postDoc(widget.post.id).collection('comments');
    _stream = _comments.orderBy('createdAt').snapshots();
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _reply(String parentId, String username) {
    setState(() {
      _parentId = parentId;
      _replyTo = username;
    });
    _focus.requestFocus();
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (text.isEmpty || uid == null || _sending) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);

    try {
      final user =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final added = await _comments.add({
        'uid': uid,
        'username': user.data()?['username'],
        'text': text,
        'parentId': _parentId,
        'replyTo': _replyTo,
        'createdAt': FieldValue.serverTimestamp(),
      });
      sendAlert('comment', postId: widget.post.id, commentId: added.id);
      _text.clear();
      _parentId = null;
      _replyTo = null;
    } catch (e) {
      _say(messenger, 'Could not comment: $e');
    }

    if (mounted) setState(() => _sending = false);
  }

  Widget _list(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final ids = {for (final doc in docs) doc.id};
    final replies =
        <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};
    final main = <QueryDocumentSnapshot<Map<String, dynamic>>>[];

    for (final doc in docs) {
      final parent = doc.data()['parentId'] as String?;
      if (parent != null && ids.contains(parent)) {
        replies.putIfAbsent(parent, () => []).add(doc);
      } else {
        main.add(doc);
      }
    }

    // Each comment, then its replies under it
    final rows = <Widget>[];
    for (final comment in main) {
      for (final doc in [comment, ...?replies[comment.id]]) {
        rows.add(
          _CommentTile(
            key: ValueKey(doc.id),
            comment: doc,
            postOwner: widget.post.uid,
            isReply: doc.id != comment.id,
            onReply: (username) => _reply(comment.id, username),
          ),
        );
      }
    }

    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: rows,
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: FractionallySizedBox(
        heightFactor: 0.82,
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFD8D8D8),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'Comments',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            const Divider(height: 1, color: Color(0xFFEEEEEE)),
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _stream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Center(
                      child: Text('Could not load comments'),
                    );
                  }

                  final docs = snapshot.data?.docs;
                  if (docs == null) {
                    return const Center(
                      child: CircularProgressIndicator(color: Colors.black),
                    );
                  }
                  if (docs.isEmpty) {
                    return const Center(
                      child: Text(
                        'No comments yet\nStart the conversation',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.black45, height: 1.6),
                      ),
                    );
                  }

                  return _list(docs);
                },
              ),
            ),
            if (_replyTo != null)
              Container(
                color: const Color(0xFFF7F7F7),
                padding: const EdgeInsets.only(left: 18),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Replying to @$_replyTo',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(() {
                        _parentId = null;
                        _replyTo = null;
                      }),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
              child: Row(
                children: [
                  if (uid != null) LivePhoto(uid: uid, radius: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _text,
                      focusNode: _focus,
                      minLines: 1,
                      maxLines: 3,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(300),
                      ],
                      decoration: InputDecoration(
                        hintText: 'Add a comment...',
                        filled: true,
                        fillColor: const Color(0xFFF5F5F5),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_rounded, color: Colors.black),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// One comment with picture, like and reply
class _CommentTile extends StatefulWidget {
  final QueryDocumentSnapshot<Map<String, dynamic>> comment;
  final String postOwner;
  final bool isReply;
  final void Function(String username) onReply;

  const _CommentTile({
    super.key,
    required this.comment,
    required this.postOwner,
    required this.isReply,
    required this.onReply,
  });

  @override
  State<_CommentTile> createState() => _CommentTileState();
}

class _CommentTileState extends State<_CommentTile> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _likes =
      widget.comment.reference.collection('likes').snapshots();

  String _ago(Timestamp? time) {
    if (time == null) return 'now';
    final gap = DateTime.now().difference(time.toDate());
    if (gap.inMinutes < 1) return 'now';
    if (gap.inHours < 1) return '${gap.inMinutes}m';
    if (gap.inDays < 1) return '${gap.inHours}h';
    if (gap.inDays < 7) return '${gap.inDays}d';
    return '${gap.inDays ~/ 7}w';
  }

  Future<void> _toggleLike(bool liked) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final messenger = ScaffoldMessenger.of(context);
    final like = widget.comment.reference.collection('likes').doc(uid);

    try {
      if (liked) {
        await like.delete();
      } else {
        await like.set({'createdAt': FieldValue.serverTimestamp()});
      }
    } catch (e) {
      _say(messenger, 'Could not like: $e');
    }
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Delete this comment?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (yes == true) await widget.comment.reference.delete();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.comment.data();
    final author = data['uid'] as String? ?? '';
    final username = data['username'] as String? ?? '';
    final replyTo = data['replyTo'] as String?;
    final me = FirebaseAuth.instance.currentUser?.uid;
    final canDelete = author == me || widget.postOwner == me;

    void openProfile() {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => UserProfileScreen(uid: author)),
      );
    }

    const small = TextStyle(
      fontSize: 11,
      color: Colors.black45,
      fontWeight: FontWeight.w600,
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(widget.isReply ? 56 : 12, 6, 6, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: openProfile,
            child: LivePhoto(uid: author, radius: widget.isReply ? 14 : 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF4F4F4),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: openProfile,
                        child: LiveName(
                          uid: author,
                          fallback: username,
                          builder: (name) => Text(
                            name,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text.rich(
                        TextSpan(
                          children: [
                            if (widget.isReply && replyTo != null)
                              TextSpan(
                                text: '@$replyTo ',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            TextSpan(text: data['text'] as String? ?? ''),
                          ],
                        ),
                        style: const TextStyle(fontSize: 13.5, height: 1.35),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 12, top: 4),
                  child: Row(
                    children: [
                      Text(
                        _ago(data['createdAt'] as Timestamp?),
                        style: small,
                      ),
                      const SizedBox(width: 18),
                      GestureDetector(
                        onTap: () async {
                          final user = await FirebaseFirestore.instance
                              .collection('users')
                              .doc(author)
                              .get();
                          if (!mounted) return;
                          widget.onReply(
                            user.data()?['fullName'] as String? ?? username,
                          );
                        },
                        child: const Text('Reply', style: small),
                      ),
                      if (canDelete) ...[
                        const SizedBox(width: 18),
                        GestureDetector(
                          onTap: _delete,
                          child: const Text('Delete', style: small),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _likes,
            builder: (context, snapshot) {
              final likes = snapshot.data?.docs ?? [];
              final liked = likes.any((doc) => doc.id == me);

              return Column(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _toggleLike(liked),
                    icon: Icon(
                      liked ? Icons.favorite : Icons.favorite_border,
                      size: 18,
                      color: liked ? Colors.red : Colors.black45,
                    ),
                  ),
                  if (likes.isNotEmpty) Text('${likes.length}', style: small),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
