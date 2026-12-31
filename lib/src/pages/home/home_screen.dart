
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../map/map_screen.dart';
import '../posts/posts.dart';
import '../profile/user_profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _filters = ['New', 'Trending', ...postCategories];

  StreamSubscription<List<Post>>? _sub;
  List<Post>? _all;
  bool _failed = false;
  String _filter = 'New';

  // Likes + comments of each post, for Trending
  final Map<String, int> _scores = {};

  @override
  void initState() {
    super.initState();
    _sub = PostRepository().latest().listen(
      (posts) {
        if (!mounted) return;
        setState(() => _all = posts);
        if (_filter == 'Trending') _rank();
      },
      onError: (_) {
        if (mounted) setState(() => _failed = true);
      },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _rank() async {
    final missing = (_all ?? <Post>[])
        .take(30)
        .where((post) => !_scores.containsKey(post.id))
        .toList();

    await Future.wait(missing.map((post) async {
      final doc =
          FirebaseFirestore.instance.collection('posts').doc(post.id);
      try {
        final likes = await doc.collection('likes').count().get();
        final comments = await doc.collection('comments').count().get();
        _scores[post.id] = (likes.count ?? 0) + (comments.count ?? 0);
      } catch (_) {
        _scores[post.id] = 0;
      }
    }));

    if (mounted) setState(() {});
  }

  // The posts for the chosen filter. null means still loading.
  List<Post>? get _shown {
    final all = _all;
    if (all == null) return null;
    if (_filter == 'New') return all;

    if (_filter == 'Trending') {
      final top = all.take(30).toList();
      if (top.any((post) => !_scores.containsKey(post.id))) return null;
      top.sort((a, b) {
        final byScore = _scores[b.id]!.compareTo(_scores[a.id]!);
        return byScore != 0 ? byScore : b.createdAt.compareTo(a.createdAt);
      });
      return top;
    }

    return all.where((post) => post.category == _filter).toList();
  }

  void _choose(String filter) {
    setState(() => _filter = filter);
    if (filter == 'Trending') {
      _scores.clear();
      _rank();
    }
  }

  void _search() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _SearchScreen(posts: _all ?? const []),
      ),
    );
  }

  void _newPost() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreatePostScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final posts = _shown;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // APP BAR
            SliverAppBar(
              backgroundColor: Colors.white,
              elevation: 0,
              floating: true,
              pinned: true,
              title: const Text(
                'WAYV',
                style: TextStyle(
                  color: Colors.black,
                  fontSize: 25,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                ),
              ),
              actions: [
                IconButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MapScreen()),
                  ),
                  icon: const Icon(
                    Icons.public_rounded,
                    color: Colors.black,
                    size: 26,
                  ),
                ),
                IconButton(
                  onPressed: _search,
                  icon: const Icon(
                    Icons.search_rounded,
                    color: Colors.black,
                    size: 26,
                  ),
                ),
                IconButton(
                  onPressed: () {},
                  icon: const Icon(
                    Icons.notifications_none_rounded,
                    color: Colors.black,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),

            // FEED INTRODUCTION
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  18, 20, 18, 15,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Explore the world.',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Discover moments from people everywhere.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // CREATE POST
                    GestureDetector(
                      onTap: _newPost,
                      child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F7F7),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Row(
                        children: [
                          const CircleAvatar(
                            radius: 21,
                            backgroundColor: Colors.black12,
                            child: Icon(
                              Icons.person,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Share something with the world...',
                              style: TextStyle(
                                color: Colors.black45,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: _newPost,
                            icon: const Icon(
                              Icons.add_photo_alternate_outlined,
                              color: Colors.black,
                            ),
                          ),
                        ],
                      ),
                      ),
                    ),
                    const SizedBox(height: 22),

                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final name in _filters)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(name),
                                selected: _filter == name,
                                showCheckmark: false,
                                selectedColor: Colors.black,
                                backgroundColor: const Color(0xFFF2F2F2),
                                labelStyle: TextStyle(
                                  color: _filter == name
                                      ? Colors.white
                                      : Colors.black,
                                  fontWeight: FontWeight.w600,
                                ),
                                onSelected: (_) => _choose(name),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // POSTS FEED
            if (posts == null || posts.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: Center(
                    child: _failed
                        ? const Text('Could not load posts')
                        : posts == null
                            ? const CircularProgressIndicator(
                                color: Colors.black,
                              )
                            : Text(
                                _filter == 'New' || _filter == 'Trending'
                                    ? 'No posts yet. Be the first!'
                                    : 'No $_filter posts yet. Be the first!',
                                style: const TextStyle(color: Colors.black45),
                              ),
                  ),
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => WayvPostCard(
                    key: ValueKey(posts[index].id),
                    post: posts[index],
                  ),
                  childCount: posts.length,
                ),
              ),

            const SliverToBoxAdapter(
              child: SizedBox(height: 110),
            ),
          ],
        ),
      ),
    );
  }
}

// WAYV POST CARD

class WayvPostCard extends StatelessWidget {
  final Post post;

  const WayvPostCard({super.key, required this.post});

  String get _date {
    final d = post.createdAt;
    return '${d.day}/${d.month}/${d.year}';
  }

  void _openProfile(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => UserProfileScreen(uid: post.uid)),
    );
  }

  void _preview(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (page) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                onPressed: () => savePostToGallery(page, post),
                icon: const Icon(Icons.download_outlined),
              ),
            ],
          ),
          body: Center(
            child: InteractiveViewer(child: Image.network(post.imageUrl)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // USER INFORMATION
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 10,
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _openProfile(context),
                  child: LivePhoto(uid: post.uid, oldUrl: post.userPhotoUrl),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _openProfile(context),
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LiveName(
                        uid: post.uid,
                        fallback: post.username,
                        builder: (name) => Text(
                          name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: Colors.black,
                          ),
                        ),
                      ),
                      Text(
                        '$_date · ${post.category}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                  ),
                ),
                PostMenuButton(post: post),
              ],
            ),
          ),

          // POST IMAGE
          GestureDetector(
            onTap: () => _preview(context),
            child: Container(
            width: double.infinity,
            height: 310,
            margin: const EdgeInsets.symmetric(
              horizontal: 10,
            ),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFFEAEAEA),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Image.network(
              post.imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.black26,
                size: 50,
              ),
            ),
          ),
          ),

          // LIKE, COMMENT, SHARE, SAVE
          PostActions(post: post),

          // CAPTION
          if (post.caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 17),
              child: LiveName(
                uid: post.uid,
                fallback: post.username,
                builder: (name) => Text.rich(
                  TextSpan(
                    style: const TextStyle(color: Colors.black, fontSize: 13),
                    children: [
                      TextSpan(
                        text: '$name ',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextSpan(text: post.caption),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------- SEARCH ----------------

class _SearchScreen extends StatefulWidget {
  final List<Post> posts;

  const _SearchScreen({required this.posts});

  @override
  State<_SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<_SearchScreen> {
  final _box = TextEditingController();
  Timer? _wait;
  String _query = '';
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _people = [];

  @override
  void dispose() {
    _wait?.cancel();
    _box.dispose();
    super.dispose();
  }

  void _changed(String value) {
    final query = value.trim().toLowerCase().replaceFirst('@', '');
    setState(() {
      _query = query;
      _people = [];
    });
    _wait?.cancel();
    if (query.isEmpty) return;
    // Wait for typing to stop, to save data
    _wait = Timer(const Duration(milliseconds: 500), () => _find(query));
  }

  Future<void> _find(String query) async {
    try {
      final result = await FirebaseFirestore.instance
          .collection('users')
          .where('username', isGreaterThanOrEqualTo: query)
          .where('username', isLessThan: '$query\uf8ff')
          .limit(15)
          .get();
      if (mounted && query == _query) setState(() => _people = result.docs);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not search: $e')),
      );
    }
  }

  void _open(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final posts = _query.isEmpty
        ? <Post>[]
        : widget.posts
            .where((post) =>
                post.caption.toLowerCase().contains(_query) ||
                post.username.toLowerCase().contains(_query) ||
                post.category.toLowerCase() == _query)
            .toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        title: TextField(
          controller: _box,
          autofocus: true,
          onChanged: _changed,
          decoration: const InputDecoration(
            hintText: 'Search people and posts',
            border: InputBorder.none,
          ),
        ),
        actions: [
          if (_box.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                _box.clear();
                _changed('');
              },
            ),
        ],
      ),
      body: ListView(
        children: [
          if (_query.isNotEmpty && _people.isEmpty && posts.isEmpty)
            const Padding(
              padding: EdgeInsets.all(30),
              child: Center(child: Text('Nothing found yet')),
            ),
          for (final doc in _people)
            ListTile(
              leading: LivePhoto(
                uid: doc.id,
                oldUrl: doc.data()['profilePictureUrl'] as String?,
              ),
              title: Text(doc.data()['fullName'] as String? ?? ''),
              subtitle: Text('@${doc.data()['username']}'),
              onTap: () => _open(UserProfileScreen(uid: doc.id)),
            ),
          if (posts.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(2),
              child: GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final post in posts)
                    GestureDetector(
                      onTap: () => _open(
                        Scaffold(
                          backgroundColor: Colors.white,
                          appBar: AppBar(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            title: const Text('Post'),
                          ),
                          body: SingleChildScrollView(
                            child: WayvPostCard(post: post),
                          ),
                        ),
                      ),
                      child: Image.network(
                        post.imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            const Icon(Icons.broken_image_outlined),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
