import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/profile_model.dart';
import '../../repositories/profile_repository.dart';
import 'settings_screen.dart';
import 'edit_profile_screen.dart';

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

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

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

  String _getFrameAsset(String frameId) {
    switch (frameId) {
      case 'blue_stripes':
        return 'assets/images/Meta_AI_black_frame_round_blue_stripes_20261122_115346.png';

      case 'white_dots':
        return 'assets/images/Meta_AI_black_frame_round_white_dots_20261122_120511.png';

      case 'white_stripes':
        return 'assets/images/Meta_AI_black_frame_round_white_stripes_20261122_115046.png';

      case 'blue_wave':
        return 'assets/images/Meta_AI_blue_frame_round_wave_20261122_121904.png';

      case 'green_leopard':
        return 'assets/images/Meta_AI_green_frame_round_leopard_20261122_115444.png';

      case 'pink_hearts':
        return 'assets/images/Meta_AI_pink_frame_round_hearts_20261122_115718.png';

      case 'purple_stars':
        return 'assets/images/Meta_AI_purple_frame_round_gold_stars_20261122_115928.png';

      case 'red_zebra':
        return 'assets/images/Meta_AI_red_frame_round_zebra_20261122_115803.png';

      default:
        return 'assets/images/Meta_AI_black_frame_round_white_stripes_20261122_115046.png';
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      body: _loading
          ? const Center(
              child: CircularProgressIndicator(
                color: Colors.black,
              ),
            )
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _error!,
                        style: const TextStyle(
                          color: Colors.black54,
                        ),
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
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      // PROFILE HEADER

                      SliverAppBar(
                        expandedHeight: 280,
                        pinned: true,
                        backgroundColor: Colors.white,
                        elevation: 0,
                        systemOverlayStyle: SystemUiOverlayStyle.dark,

                        leading: const SizedBox(),

                        actions: [
                          IconButton(
                            onPressed: _openSettings,
                            icon: const Icon(
                              Icons.settings_rounded,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],

                        flexibleSpace: FlexibleSpaceBar(
                          background: Stack(
                            fit: StackFit.expand,
                            children: [
                              Container(
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFFF5F5F5),
                                      Color(0xFFEAEAEA),
                                      Colors.white,
                                    ],
                                  ),
                                ),
                              ),

                              if (_profile?.backgroundUrl != null &&
                                  _profile!.backgroundUrl!.isNotEmpty)
                                Image.network(
                                  _profile!.backgroundUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const SizedBox(),
                                ),

                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.white.withOpacity(0.3),
                                      Colors.white,
                                    ],
                                    stops: const [0.4, 0.75, 1.0],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // PROFILE INFORMATION

                      SliverToBoxAdapter(
                        child: Transform.translate(
                          offset: const Offset(0, -70),
                          child: Column(
                            children: [
                              // PROFILE PICTURE AND FRAME

                              Stack(
                                alignment: Alignment.center,
                                children: [
                                  Image.asset(
                                    _getFrameAsset(
                                      _profile?.frameId ?? 'classic_silver',
                                    ),
                                    width: 140,
                                    height: 140,
                                    fit: BoxFit.contain,
                                    errorBuilder: (_, __, ___) {
                                      return Container(
                                        width: 140,
                                        height: 140,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: Colors.black12,
                                            width: 4,
                                          ),
                                        ),
                                      );
                                    },
                                  ),

                                  CircleAvatar(
                                    radius: 58,
                                    backgroundColor:
                                        const Color(0xFFEAEAEA),
                                    backgroundImage:
                                        _profile?.profilePictureUrl != null &&
                                                _profile!.profilePictureUrl!
                                                    .isNotEmpty
                                            ? NetworkImage(
                                                _profile!.profilePictureUrl!,
                                              )
                                            : null,
                                    child: _profile?.profilePictureUrl ==
                                                null ||
                                            _profile!
                                                .profilePictureUrl!.isEmpty
                                        ? const Icon(
                                            Icons.person,
                                            size: 50,
                                            color: Colors.black45,
                                          )
                                        : null,
                                  ),
                                ],
                              ),

                              const SizedBox(height: 16),

                              // FULL NAME

                              Text(
                                _profile?.fullName ?? 'No Name',
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.black,
                                ),
                              ),

                              const SizedBox(height: 4),

                              // USERNAME

                              Text(
                                '@${_profile?.username ?? 'username'}',
                                style: const TextStyle(
                                  fontSize: 15,
                                  color: Colors.black54,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),

                              // COUNTRY

                              if (_profile?.country.isNotEmpty == true) ...[
                                const SizedBox(height: 8),
                                Text(
                                  '${_profile!.countryFlag} ${_profile!.country}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Colors.black54,
                                  ),
                                ),
                              ],

                              // BIO

                              if (_profile?.bio.isNotEmpty == true) ...[
                                const SizedBox(height: 12),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 32,
                                  ),
                                  child: Text(
                                    _profile!.bio,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.black87,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],

                              const SizedBox(height: 20),

                              // PROFILE STATISTICS

                              const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _StatItem(
                                    count: '0',
                                    label: 'Posts',
                                  ),
                                  SizedBox(width: 32),
                                  _StatItem(
                                    count: '0',
                                    label: 'Followers',
                                  ),
                                  SizedBox(width: 32),
                                  _StatItem(
                                    count: '0',
                                    label: 'Following',
                                  ),
                                ],
                              ),

                              const SizedBox(height: 24),

                              // PROFILE BUTTONS

                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton(
                                        onPressed: _openEditProfile,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.black,
                                          foregroundColor: Colors.white,
                                          elevation: 0,
                                          padding:
                                              const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                        ),
                                        child: const Text(
                                          'Edit Profile',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),

                                    const SizedBox(width: 12),

                                    Container(
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: Colors.black12,
                                        ),
                                        borderRadius:
                                            BorderRadius.circular(12),
                                      ),
                                      child: IconButton(
                                        onPressed: _shareProfile,
                                        icon: const Icon(
                                          Icons.share_outlined,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 28),

                              // POSTS HEADER

                              const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'Posts',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(height: 12),
                            ],
                          ),
                        ),
                      ),

                      // POSTS GRID

                      SliverPadding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                        ),
                        sliver: SliverGrid(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 4,
                            mainAxisSpacing: 4,
                            childAspectRatio: 1,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              return Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF5F5F5),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Center(
                                  child: Icon(
                                    Icons.image_outlined,
                                    color: Colors.black26,
                                  ),
                                ),
                              );
                            },
                            childCount: 0,
                          ),
                        ),
                      ),

                      // EMPTY POSTS STATE

                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            vertical: 40,
                          ),
                          child: Column(
                            children: [
                              Icon(
                                Icons.photo_library_outlined,
                                size: 50,
                                color: Colors.black26,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'No posts yet',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.black45,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SliverToBoxAdapter(
                        child: SizedBox(height: 120),
                      ),
                    ],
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