import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../home/home_screen.dart' show WayvPostCard;
import '../posts/posts.dart';
import '../profile/user_profile_screen.dart';

FirebaseFirestore get _db => FirebaseFirestore.instance;

class _Alert {
  final String uid; // who did it
  final String message;
  final DateTime time;
  final Post? post; // null for a new follower

  const _Alert(this.uid, this.message, this.time, [this.post]);
}

DateTime? _timeOf(Map<String, dynamic> data) =>
    (data['createdAt'] as Timestamp?)?.toDate();

// Newest follows, likes, comments and posts that concern me
Future<List<_Alert>> _loadAlerts(String me) async {
  final myDoc = _db.collection('users').doc(me);
  final alerts = <_Alert>[];

  // New followers
  final followers = await myDoc
      .collection('followers')
      .orderBy('createdAt', descending: true)
      .limit(30)
      .get();
  for (final doc in followers.docs) {
    final time = _timeOf(doc.data());
    if (time != null) {
      alerts.add(_Alert(doc.id, 'started following you', time));
    }
  }

  // Likes and comments on my 10 newest posts
  final mine = await _db.collection('posts').where('uid', isEqualTo: me).get();
  final myPosts = mine.docs.map(Post.fromDoc).toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  await Future.wait(myPosts.take(10).map((post) async {
    final ref = _db.collection('posts').doc(post.id);

    final likes = await ref
        .collection('likes')
        .orderBy('createdAt', descending: true)
        .limit(10)
        .get();
    for (final doc in likes.docs) {
      final time = _timeOf(doc.data());
      if (doc.id != me && time != null) {
        alerts.add(_Alert(doc.id, 'liked your post', time, post));
      }
    }

    final comments = await ref
        .collection('comments')
        .orderBy('createdAt', descending: true)
        .limit(10)
        .get();
    for (final doc in comments.docs) {
      final data = doc.data();
      final uid = data['uid'] as String?;
      final time = _timeOf(data);
      if (uid != null && uid != me && time != null) {
        alerts.add(
          _Alert(uid, 'commented: ${data['text'] ?? ''}', time, post),
        );
      }
    }
  }));

  // New posts from people I follow
  final following = await myDoc.collection('following').get();
  final ids = following.docs.map((doc) => doc.id).toSet();
  if (ids.isNotEmpty) {
    final latest = await _db
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .limit(60)
        .get();
    for (final post in latest.docs.map(Post.fromDoc)) {
      if (ids.contains(post.uid)) {
        alerts.add(
          _Alert(post.uid, 'posted something new', post.createdAt, post),
        );
      }
    }
  }

  // Nothing from people I blocked
  try {
    final blocked = await myDoc.collection('blocked').get();
    final hidden = blocked.docs.map((doc) => doc.id).toSet();
    alerts.removeWhere((alert) => hidden.contains(alert.uid));
  } catch (_) {}

  alerts.sort((a, b) => b.time.compareTo(a.time));
  return alerts.take(60).toList();
}

Future<DateTime?> _lastSeen(String me) async {
  final doc = await _db.collection('users').doc(me).get();
  return (doc.data()?['seenNotifications'] as Timestamp?)?.toDate();
}

// ---------------- BELL ON THE HOME SCREEN ----------------

class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  bool _unread = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null) return;
    try {
      final seen = await _lastSeen(me);
      final alerts = await _loadAlerts(me);
      final unread = alerts.isNotEmpty &&
          (seen == null || alerts.first.time.isAfter(seen));
      if (mounted) setState(() => _unread = unread);
    } catch (e) {
      debugPrint('Notifications check failed: $e');
    }
  }

  Future<void> _open() async {
    setState(() => _unread = false);
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: _open,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(
            Icons.notifications_none_rounded,
            color: Colors.black,
            size: 26,
          ),
          if (_unread)
            Positioned(
              right: 1,
              top: 1,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------- NOTIFICATIONS PAGE ----------------

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<_Alert>? _alerts;
  DateTime? _seen;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load(markSeen: true);
  }

  Future<void> _load({bool markSeen = false}) async {
    final me = FirebaseAuth.instance.currentUser?.uid;
    if (me == null) return;
    try {
      if (markSeen) _seen = await _lastSeen(me);
      final alerts = await _loadAlerts(me);
      if (!mounted) return;
      setState(() {
        _alerts = alerts;
        _failed = false;
      });
    } catch (e) {
      debugPrint('Notifications failed: $e');
      if (mounted) setState(() => _failed = true);
      return;
    }

    try {
      await _db.collection('users').doc(me).set(
        {'seenNotifications': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    } catch (_) {}
  }

  String _ago(DateTime time) {
    final gap = DateTime.now().difference(time);
    if (gap.inMinutes < 1) return 'just now';
    if (gap.inHours < 1) return '${gap.inMinutes}m ago';
    if (gap.inDays < 1) return '${gap.inHours}h ago';
    if (gap.inDays < 7) return '${gap.inDays}d ago';
    return '${time.day}/${time.month}/${time.year}';
  }

  void _openProfile(String uid) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => UserProfileScreen(uid: uid)),
    );
  }

  void _open(_Alert alert) {
    final post = alert.post;
    if (post == null) {
      _openProfile(alert.uid);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: Colors.white,
            foregroundColor: Colors.black,
            title: const Text('Post'),
          ),
          body: SingleChildScrollView(child: WayvPostCard(post: post)),
        ),
      ),
    );
  }

  Widget _row(_Alert alert) {
    final isNew = _seen == null || alert.time.isAfter(_seen!);
    final post = alert.post;

    return ListTile(
      key: ValueKey('${alert.uid} ${alert.message} ${alert.time}'),
      tileColor: isNew ? const Color(0xFFF2F2F2) : Colors.white,
      onTap: () => _open(alert),
      leading: GestureDetector(
        onTap: () => _openProfile(alert.uid),
        child: LivePhoto(uid: alert.uid),
      ),
      title: LiveName(
        uid: alert.uid,
        fallback: 'Someone',
        builder: (name) => Text.rich(
          TextSpan(
            style: const TextStyle(color: Colors.black, fontSize: 13),
            children: [
              TextSpan(
                text: '$name ',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              TextSpan(text: alert.message),
            ],
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      subtitle: Text(
        _ago(alert.time),
        style: const TextStyle(fontSize: 11, color: Colors.black45),
      ),
      trailing: post == null
          ? null
          : ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                post.imageUrl,
                width: 44,
                height: 44,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.broken_image_outlined),
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final alerts = _alerts;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        title: const Text('Notifications'),
      ),
      body: alerts == null
          ? Center(
              child: _failed
                  ? TextButton(
                      onPressed: () {
                        setState(() => _failed = false);
                        _load(markSeen: true);
                      },
                      child: const Text('Could not load. Tap to try again'),
                    )
                  : const CircularProgressIndicator(color: Colors.black),
            )
          : RefreshIndicator(
              color: Colors.black,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (alerts.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: Text('No notifications yet')),
                    ),
                  for (final alert in alerts) _row(alert),
                ],
              ),
            ),
    );
  }
}
