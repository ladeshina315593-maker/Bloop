import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../main.dart';
import '../../models/profile_model.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/profile_repository.dart';
import 'settings_screen.dart';
import 'edit_profile_screen.dart';
import '../posts/posts.dart';
import '../home/home_screen.dart' show WayvPostCard;

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ProfileRepository _profileRepo = ProfileRepository();

  ProfileModel? _profile;
  bool _loading = true;
  String? _error;

  List<Post> _posts = [];
  StreamSubscription<List<Post>>? _postsSubscription;

  @override
  void initState() {
    super.initState();
    _loadProfile();

    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      _postsSubscription = PostRepository().byUser(uid).listen(
        (posts) {
          if (mounted) setState(() => _posts = posts);
        },
        onError: (_) {},
      );
    }
  }

  @override
  void dispose() {
    _postsSubscription?.cancel();
    super.dispose();
  }

  // Opens the full post, with its likes and comments
  Future<void> _openPost(Post post) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _PostViewScreen(post: post)),
    );
    // Update the numbers on the pictures
    if (mounted) setState(() => _visit++);
  }

  int _visit = 0;

  Future<void> _loadProfile() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;

      if (uid == null) {
        if (!mounted) return;

        setState(() {
          _error = 'Not logged in';
          _loading = false;
        });
        return;
      }

      final profile = await _profileRepo.getProfile(uid);

      if (!mounted) return;

      setState(() {
        _profile = profile;
        _loading = false;

        if (profile == null) {
          _error = 'Profile not found';
        }
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _error = 'Failed to load profile. Please try again.';
        _loading = false;
      });
    }
  }

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const SettingsScreen(),
      ),
    );

    if (mounted) {
      _loadProfile();
    }
  }

  Future<void> _openEditProfile() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const EditProfileScreen(),
      ),
    );

    if (mounted) {
      _loadProfile();
    }
  }

  void _shareProfile() {
    final username = _profile?.username;

    if (username == null || username.isEmpty) return;

    Clipboard.setData(
      ClipboardData(text: 'Check out my WAYV profile: @$username'),
    );

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Profile details copied!'),
        backgroundColor: Colors.black,
      ),
    );
  }

  // 0 = posts, 1 = reels, 2 = saved
  int _tab = 0;

  String? get _pictureUrl {
    final url = _profile?.profilePictureUrl;
    return url != null && url.isNotEmpty ? url : null;
  }

  Future<void> _logOut() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Log out'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Log out', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (yes != true) return;

    await AuthRepository().logout();
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.black),
            )
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _error!,
                        style: const TextStyle(color: Colors.black54),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadProfile,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadProfile,
                  color: Colors.black,
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 120),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      _header(),
                      _about(),
                      _stats(),
                      _buttons(),
                      _tabs(),
                      _grid(),
                      _menu(),
                    ],
                  ),
                ),
    );
  }

  // Cover, with the picture on the left and the name beside it
  Widget _header() {
    final top = MediaQuery.of(context).padding.top;
    final cover = _profile?.backgroundUrl;

    return SizedBox(
      height: top + 235,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: top + 180,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: Color(0xFFEAEAEA)),
                if (cover != null && cover.isNotEmpty)
                  Image.network(
                    cover,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(),
                  ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x00FFFFFF),
                        Color(0x99FFFFFF),
                        Colors.white,
                      ],
                      stops: [0.5, 0.82, 1.0],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: top + 8,
            right: 12,
            child: Row(
              children: [
                _roundButton(Icons.ios_share, _shareProfile),
                const SizedBox(width: 10),
                _roundButton(Icons.more_horiz, _openSettings),
              ],
            ),
          ),
          Positioned(
            left: 16,
            bottom: 6,
            child: GestureDetector(
              onTap: _openEditProfile,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  FramedAvatar(
                    size: 120,
                    frameId: _profile?.frameId ?? 'white_stripes',
                    image: _pictureUrl == null
                        ? null
                        : NetworkImage(_pictureUrl!),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 4,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(
                        Icons.add,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 150,
            right: 16,
            bottom: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _profile?.fullName ?? 'No Name',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: Colors.black,
                  ),
                ),
                Text(
                  '@${_profile?.username ?? 'username'}',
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

  Widget _roundButton(IconData icon, VoidCallback onTap) {
    return Material(
      color: const Color(0xD9FFFFFF),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Icon(icon, size: 21, color: Colors.black),
        ),
      ),
    );
  }

  // Bio and country, on the left
  Widget _about() {
    final bio = _profile?.bio ?? '';
    final country = _profile?.country ?? '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (bio.isNotEmpty)
            Text(
              bio,
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
          if (country.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '${_profile!.countryFlag} $country',
              style: const TextStyle(fontSize: 13, color: Colors.black54),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stats() {
    const line = SizedBox(
      height: 30,
      child: VerticalDivider(width: 1, color: Color(0xFFE5E5E5)),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: _StatItem(count: '${_posts.length}', label: 'Posts'),
          ),
          line,
          const Expanded(child: _StatItem(count: '0', label: 'Followers')),
          line,
          const Expanded(child: _StatItem(count: '0', label: 'Following')),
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
            flex: 6,
            child: ElevatedButton.icon(
              onPressed: _openEditProfile,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const FittedBox(child: Text('Edit Profile')),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.black,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: shape,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 5,
            child: OutlinedButton.icon(
              onPressed: _shareProfile,
              icon: const Icon(Icons.person_add_alt, size: 18),
              label: const FittedBox(child: Text('Share Profile')),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.black,
                side: const BorderSide(color: Colors.black12),
                padding: const EdgeInsets.symmetric(
                  vertical: 13,
                  horizontal: 8,
                ),
                shape: shape,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.black12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              onPressed: _copyUsername,
              icon: const Icon(Icons.link, color: Colors.black),
            ),
          ),
        ],
      ),
    );
  }

  void _copyUsername() {
    final username = _profile?.username ?? '';
    Clipboard.setData(ClipboardData(text: '@$username'));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Username copied!')),
    );
  }

  Widget _tabs() {
    const icons = [
      Icons.grid_view_rounded,
      Icons.movie_outlined,
      Icons.bookmark_border,
    ];

    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFEEEEEE))),
      ),
      child: Row(
        children: List.generate(3, (index) {
          final selected = _tab == index;

          return Expanded(
            child: InkWell(
              onTap: () => setState(() => _tab = index),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Icon(
                      icons[index],
                      color: selected ? Colors.black : Colors.black38,
                    ),
                  ),
                  Container(
                    width: 34,
                    height: 2,
                    color: selected ? Colors.black : Colors.transparent,
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _grid() {
    if (_tab != 0 || _posts.isEmpty) {
      const messages = ['No posts yet', 'Reels coming soon', 'Saved coming soon'];

      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: Text(
            messages[_tab],
            style: const TextStyle(color: Colors.black45),
          ),
        ),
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
        childAspectRatio: 1.3,
      ),
      itemCount: _posts.length,
      itemBuilder: (context, index) {
        final post = _posts[index];

        return GestureDetector(
          onTap: () => _openPost(post),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  post.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.broken_image_outlined,
                    color: Colors.black26,
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _PostNumbers(
                    key: ValueKey('${post.id}-$_visit'),
                    postId: post.id,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _menu() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Menu',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          _menuCard([
            _menuTile(Icons.settings_outlined, 'Settings', _openSettings),
            _menuTile(Icons.person_outline, 'Edit Profile', _openEditProfile),
            _menuTile(Icons.shield_outlined, 'Privacy', _comingSoon),
            _menuTile(
              Icons.notifications_none,
              'Notifications',
              _comingSoon,
            ),
            // Opens Settings, where deleting asks for the password
            _menuTile(
              Icons.delete_outline,
              'Delete Account',
              _openSettings,
              color: Colors.red,
            ),
          ]),
          const SizedBox(height: 10),
          _menuCard([_menuTile(Icons.logout, 'Log Out', _logOut)]),
        ],
      ),
    );
  }

  void _comingSoon() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Coming soon')),
    );
  }

  Widget _menuCard(List<Widget> tiles) {
    return Material(
      color: const Color(0xFFF7F7F7),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Column(children: tiles),
    );
  }

  Widget _menuTile(
    IconData icon,
    String label,
    VoidCallback onTap, {
    Color color = Colors.black,
  }) {
    return ListTile(
      dense: true,
      leading: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(icon, size: 18, color: Colors.white),
      ),
      title: Text(label, style: TextStyle(fontSize: 14, color: color)),
      trailing: Icon(Icons.chevron_right, color: color.withValues(alpha: 0.5)),
      onTap: onTap,
    );
  }
}

// Likes and comments shown on each picture
class _PostNumbers extends StatefulWidget {
  final String postId;

  const _PostNumbers({super.key, required this.postId});

  @override
  State<_PostNumbers> createState() => _PostNumbersState();
}

class _PostNumbersState extends State<_PostNumbers> {
  late final Future<List<int>> _numbers = _load();

  Future<List<int>> _load() async {
    final post =
        FirebaseFirestore.instance.collection('posts').doc(widget.postId);
    final likes = await post.collection('likes').count().get();
    final comments = await post.collection('comments').count().get();
    return [likes.count ?? 0, comments.count ?? 0];
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<int>>(
      future: _numbers,
      builder: (context, snapshot) {
        final numbers = snapshot.data;
        if (numbers == null) return const SizedBox.shrink();

        const style = TextStyle(color: Colors.white, fontSize: 11);

        return Container(
          color: const Color(0x66000000),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Row(
            children: [
              const Icon(Icons.favorite, size: 12, color: Colors.white),
              const SizedBox(width: 3),
              Text('${numbers[0]}', style: style),
              const SizedBox(width: 8),
              const Icon(Icons.chat_bubble, size: 12, color: Colors.white),
              const SizedBox(width: 3),
              Text('${numbers[1]}', style: style),
            ],
          ),
        );
      },
    );
  }
}

class _PostViewScreen extends StatefulWidget {
  final Post post;

  const _PostViewScreen({required this.post});

  @override
  State<_PostViewScreen> createState() => _PostViewScreenState();
}

class _PostViewScreenState extends State<_PostViewScreen> {
  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _stream =
      FirebaseFirestore.instance
          .collection('posts')
          .doc(widget.post.id)
          .snapshots();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        title: const Text(
          'Post',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: _stream,
          builder: (context, snapshot) {
            if (snapshot.data != null && !snapshot.data!.exists) {
              return const Center(child: Text('Post deleted'));
            }
            return SingleChildScrollView(
              child: WayvPostCard(post: widget.post),
            );
          },
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String count;
  final String label;

  const _StatItem({
    required this.count,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          count,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: Colors.black54,
          ),
        ),
      ],
    );
  }
}