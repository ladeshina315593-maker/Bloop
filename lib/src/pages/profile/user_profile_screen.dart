import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/profile_model.dart';
import '../../repositories/profile_repository.dart';
import '../chats/real_chat.dart' show RealChatScreen;
import '../home/home_screen.dart' show WayvPostCard;
import '../posts/posts.dart';
import 'edit_profile_screen.dart' show FramedAvatar;

DocumentReference<Map<String, dynamic>> _user(String uid) =>
    FirebaseFirestore.instance.collection('users').doc(uid);

// Live number of followers or following
class FollowCount extends StatefulWidget {
  final String uid;
  final String kind; // 'followers' or 'following'
  final String label;

  const FollowCount({
    super.key,
    required this.uid,
    required this.kind,
    required this.label,
  });

  @override
  State<FollowCount> createState() => _FollowCountState();
}

class _FollowCountState extends State<FollowCount> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream =
      _user(widget.uid).collection(widget.kind).snapshots();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) => _Stat(
        count: '${snapshot.data?.size ?? 0}',
        label: widget.label,
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String count;
  final String label;

  const _Stat({required this.count, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          count,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: Colors.black54),
        ),
      ],
    );
  }
}

// Someone's profile, the way other people see it
class UserProfileScreen extends StatefulWidget {
  final String uid;

  const UserProfileScreen({super.key, required this.uid});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  late final Future<ProfileModel?> _profile =
      ProfileRepository().getProfile(widget.uid);
  late final Stream<List<Post>> _posts = PostRepository().byUser(widget.uid);
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _followState;
  final String? _me = FirebaseAuth.instance.currentUser?.uid;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (_me != null) {
      _followState =
          _user(widget.uid).collection('followers').doc(_me).snapshots();
    }
  }

  Future<void> _toggleFollow(bool following) async {
    final me = _me;
    if (me == null || _busy) return;

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);

    final theirs = _user(widget.uid).collection('followers').doc(me);
    final mine = _user(me).collection('following').doc(widget.uid);
    final batch = FirebaseFirestore.instance.batch();

    if (following) {
      batch.delete(theirs);
      batch.delete(mine);
    } else {
      batch.set(theirs, {'createdAt': FieldValue.serverTimestamp()});
      batch.set(mine, {'createdAt': FieldValue.serverTimestamp()});
    }

    try {
      await batch.commit();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not follow: $e')));
    }

    if (mounted) setState(() => _busy = false);
  }

  void _message() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RealChatScreen(otherUid: widget.uid),
      ),
    );
  }

  void _openPost(Post post) {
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
          body: SafeArea(
            child: SingleChildScrollView(child: WayvPostCard(post: post)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: SafeArea(
        child: FutureBuilder<ProfileModel?>(
          future: _profile,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(
                child: CircularProgressIndicator(color: Colors.black),
              );
            }

            final profile = snapshot.data;
            if (profile == null) {
              return const Center(child: Text('Profile not found'));
            }

            return StreamBuilder<List<Post>>(
              stream: _posts,
              builder: (context, postSnapshot) {
                final posts = postSnapshot.data ?? [];

                return ListView(
                  padding: const EdgeInsets.only(bottom: 30),
                  children: [
                    _header(profile),
                    _about(profile),
                    _stats(posts.length),
                    if (widget.uid != _me) _buttons(),
                    const Divider(height: 28),
                    _grid(posts),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _header(ProfileModel profile) {
    final cover = profile.backgroundUrl;
    final picture = profile.profilePictureUrl;

    return SizedBox(
      height: 210,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 155,
            child: ColoredBox(
              color: const Color(0xFFEAEAEA),
              child: cover == null || cover.isEmpty
                  ? null
                  : Image.network(
                      cover,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox(),
                    ),
            ),
          ),
          Positioned(
            left: 16,
            bottom: 6,
            child: FramedAvatar(
              size: 120,
              frameId: profile.frameId,
              image: picture == null || picture.isEmpty
                  ? null
                  : NetworkImage(picture),
            ),
          ),
          Positioned(
            left: 150,
            right: 16,
            bottom: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '@${profile.username}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, color: Colors.black54),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _about(ProfileModel profile) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (profile.bio.isNotEmpty) Text(profile.bio),
          if (profile.country.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '${profile.countryFlag} ${profile.country}',
              style: const TextStyle(fontSize: 13, color: Colors.black54),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stats(int posts) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          Expanded(child: _Stat(count: '$posts', label: 'Posts')),
          Expanded(
            child: FollowCount(
              uid: widget.uid,
              kind: 'followers',
              label: 'Followers',
            ),
          ),
          Expanded(
            child: FollowCount(
              uid: widget.uid,
              kind: 'following',
              label: 'Following',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buttons() {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: _followState,
              builder: (context, snapshot) {
                final following = snapshot.data?.exists ?? false;

                return ElevatedButton(
                  onPressed: _busy ? null : () => _toggleFollow(following),
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        following ? const Color(0xFFF0F0F0) : Colors.black,
                    foregroundColor: following ? Colors.black : Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: shape,
                  ),
                  child: Text(following ? 'Following' : 'Follow'),
                );
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              onPressed: _message,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.black,
                side: const BorderSide(color: Colors.black12),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: shape,
              ),
              child: const Text('Message'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _grid(List<Post> posts) {
    if (posts.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(30),
        child: Center(child: Text('No posts yet')),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 5,
        mainAxisSpacing: 5,
        childAspectRatio: 0.75,
      ),
      itemCount: posts.length,
      itemBuilder: (context, index) => GestureDetector(
        onTap: () => _openPost(posts[index]),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            posts[index].imageUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                const Icon(Icons.broken_image_outlined),
          ),
        ),
      ),
    );
  }
}
