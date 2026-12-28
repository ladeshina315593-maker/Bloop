import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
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
