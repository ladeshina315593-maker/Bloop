import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show Supabase, FileOptions;

// ---------------- DATA ----------------

class Post {
  final String id;
  final String uid;
  final String username;
  final String? userPhotoUrl;
  final String imageUrl;
  final String caption;
  final DateTime createdAt;

  const Post({
    required this.id,
    required this.uid,
    required this.username,
    required this.userPhotoUrl,
    required this.imageUrl,
    required this.caption,
    required this.createdAt,
  });

  factory Post.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final map = doc.data();
    return Post(
      id: doc.id,
      uid: map['uid'] as String? ?? '',
      username: map['username'] as String? ?? '',
      userPhotoUrl: map['userPhotoUrl'] as String?,
      imageUrl: map['imageUrl'] as String? ?? '',
      caption: map['caption'] as String? ?? '',
      createdAt:
          (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}

class PostRepository {
  CollectionReference<Map<String, dynamic>> get _posts =>
      FirebaseFirestore.instance.collection('posts');

  // Only the newest 20, to save data
  Stream<List<Post>> latest() {
    return _posts
        .orderBy('createdAt', descending: true)
        .limit(20)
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

  Future<void> create(File image, String caption) async {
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
      await _posts.add({
        'uid': uid,
        'username': profile['username'],
        'userPhotoUrl': profile['profilePictureUrl'],
        'imageUrl': bucket.getPublicUrl(path),
        'caption': caption.trim(),
        'createdAt': FieldValue.serverTimestamp(),
      });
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
      await PostRepository().create(image, _caption.text);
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

Future<void> sharePost(BuildContext context, Post post) async {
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
  late final CollectionReference<Map<String, dynamic>> _comments;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _comments = _postDoc(widget.post.id).collection('comments');
    _stream = _comments.orderBy('createdAt').snapshots();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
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
      await _comments.add({
        'uid': uid,
        'username': user.data()?['username'],
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
      });
      _text.clear();
    } catch (e) {
      _say(messenger, 'Could not comment: $e');
    }

    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: FractionallySizedBox(
        heightFactor: 0.75,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Comments',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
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
                    return const Center(child: Text('No comments yet'));
                  }

                  return ListView.builder(
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final comment = docs[index].data();
                      final canDelete =
                          comment['uid'] == uid || widget.post.uid == uid;

                      return ListTile(
                        dense: true,
                        title: Text(
                          '@${comment['username'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(comment['text'] as String? ?? ''),
                        trailing: canDelete
                            ? IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                ),
                                onPressed: () =>
                                    docs[index].reference.delete(),
                              )
                            : null,
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: 3,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(300),
                      ],
                      decoration: const InputDecoration(
                        hintText: 'Add a comment...',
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
