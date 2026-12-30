import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions, Supabase;

import '../../models/profile_model.dart';
import '../../repositories/profile_repository.dart';

class _Frame {
  final String file;
  final double ring;
  final double x;
  final double y;
  final double hole;

  const _Frame(this.file, this.ring, this.x, this.y, this.hole);
}

// Measurements are in pixels of each 1600px frame image.
const Map<String, _Frame> _frames = {
  'white_stripes': _Frame('black_frame_round_white_stripes_20261122_115046', 1274, 800, 800, 1110),
  'white_dots': _Frame('black_frame_round_white_dots_20261122_120511', 976, 800, 800, 894),
  'blue_stripes': _Frame('black_frame_round_blue_stripes_20261122_115346', 1170, 802, 784, 940),
  'blue_wave': _Frame('blue_frame_round_wave_20261122_121904', 996, 801, 800, 930),
  'green_leopard': _Frame('green_frame_round_leopard_20261122_115444', 1223, 801, 800, 1064),
  'pink_hearts': _Frame('pink_frame_round_hearts_20261122_115718', 1268, 801, 801, 1116),
  'purple_stars': _Frame('purple_frame_round_gold_stars_20261122_115928', 1129, 800, 800, 1012),
  'red_zebra': _Frame('red_frame_round_zebra_20261122_115803', 1211, 801, 800, 874),
  // Moving frame
  'blue_lightning': _Frame('frame_blue_lightning.webp', 1488, 800, 800, 1308),
  'floating_hearts': _Frame('frame_floating_hearts.webp', 800, 800, 800, 780),
  'wayv_wave': _Frame('frame_wayv_wave.webp', 1333, 800, 800, 1227),
  'wayv_fire': _Frame('frame_wayv_fire.webp', 1100, 800, 800, 1010),
  'spider_web': _Frame('frame_spider_web.webp', 1100, 800, 800, 1008),
};

/// A profile picture inside a WAYV frame.
class FramedAvatar extends StatelessWidget {
  final String frameId;
  final ImageProvider? image;
  final double size;

  const FramedAvatar({
    super.key,
    required this.frameId,
    required this.image,
    this.size = 130,
  });

  @override
  Widget build(BuildContext context) {
    final frame = _frames[frameId] ?? _frames['white_stripes']!;
    final scale = size / frame.ring;
    final picture = image;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(
            child: SizedBox.square(
              dimension: frame.hole * scale,
              child: ClipOval(
                child: picture == null
                    ? Container(
                        color: const Color(0xFFEAEAEA),
                        child: Icon(
                          Icons.person,
                          size: size * 0.45,
                          color: Colors.black45,
                        ),
                      )
                    : Image(image: picture, fit: BoxFit.cover),
              ),
            ),
          ),
          Positioned(
            left: size / 2 - frame.x * scale,
            top: size / 2 - frame.y * scale,
            width: 1600 * scale,
            height: 1600 * scale,
            child: IgnorePointer(
              child: Image.asset(
                frame.file.endsWith('.webp')
                    ? 'assets/images/${frame.file}'
                    : 'assets/images/Meta_AI_${frame.file}.png',
                gaplessPlayback: true,
                fit: BoxFit.fill,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _repo = ProfileRepository();
  final _picker = ImagePicker();
  final _name = TextEditingController();
  final _username = TextEditingController();
  DateTime? _usernameLockedUntil;
  final _bio = TextEditingController();

  ProfileModel? _profile;
  File? _picture;
  File? _background;
  String _frameId = 'white_stripes';
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final profile = await _repo.getProfile(uid);
      final lockedUntil = await _repo.nextUsernameChange(uid);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _name.text = profile?.fullName ?? '';
        _username.text = profile?.username ?? '';
        _usernameLockedUntil = lockedUntil;
        _bio.text = profile?.bio ?? '';
        if (_frames.containsKey(profile?.frameId)) _frameId = profile!.frameId;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _show('Could not load your profile.');
    }
  }

  void _show(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.black),
    );
  }

  Future<void> _pick(bool isBackground) async {
    final image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1440,
    );
    if (image == null || !mounted) return;
    setState(() {
      if (isBackground) {
        _background = File(image.path);
      } else {
        _picture = File(image.path);
      }
    });
  }

  Future<String> _upload(File file, String uid, String name) async {
    final ext = file.path.split('.').last.toLowerCase();
    final type = ext == 'png' || ext == 'webp' ? ext : 'jpeg';
    final path = '$uid/${name}_${DateTime.now().millisecondsSinceEpoch}.$type';
    final bucket = Supabase.instance.client.storage.from('avatars');
    await bucket.upload(
      path,
      file,
      fileOptions: FileOptions(contentType: 'image/$type'),
    );
    return bucket.getPublicUrl(path);
  }

  Future<void> _save() async {
    final old = _profile;
    if (old == null) return;
    if (_name.text.trim().length < 2) {
      _show('Please enter your name.');
      return;
    }

    final username =
        _username.text.trim().toLowerCase().replaceFirst('@', '');
    final changing = username != old.username;

    if (changing) {
      if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(username)) {
        _show('Username: 3 to 20 letters, numbers or _');
        return;
      }
      final yes = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text('Change username to @$username?'),
          content: const Text('You cannot change it again for 7 days.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Change'),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }

    setState(() => _saving = true);
    try {
      // Check before uploading pictures, to save data
      if (changing && !await _repo.isUsernameAvailable(username)) {
        if (!mounted) return;
        setState(() => _saving = false);
        _show('That username is already taken.');
        return;
      }

      var pictureUrl = old.profilePictureUrl;
      var backgroundUrl = old.backgroundUrl;
      if (_picture != null) {
        pictureUrl = await _upload(_picture!, old.uid, 'profile');
      }
      if (_background != null) {
        backgroundUrl = await _upload(_background!, old.uid, 'background');
      }

      await _repo.saveProfile(
        ProfileModel(
          uid: old.uid,
          fullName: _name.text,
          username: username,
          country: old.country,
          countryFlag: old.countryFlag,
          countryPhoneCode: old.countryPhoneCode,
          bio: _bio.text,
          profilePictureUrl: pictureUrl,
          backgroundUrl: backgroundUrl,
          frameId: _frameId,
          backgroundStyle: old.backgroundStyle,
          createdAt: old.createdAt,
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _show('Could not save: $e');
    }
  }

  ImageProvider? get _pictureImage {
    if (_picture != null) return FileImage(_picture!);
    final url = _profile?.profilePictureUrl;
    if (url != null && url.isNotEmpty) return NetworkImage(url);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('Edit Profile'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Colors.black))
          : ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Center(
                  child: FramedAvatar(frameId: _frameId, image: _pictureImage),
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => _pick(false),
                  child: const Text('Change picture'),
                ),
                OutlinedButton(
                  onPressed: () => _pick(true),
                  child: Text(
                    _background == null
                        ? 'Change background'
                        : 'New background selected',
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final id in _frames.keys)
                      GestureDetector(
                        onTap: () => setState(() => _frameId = id),
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              width: 2,
                              color: id == _frameId
                                  ? Colors.black
                                  : Colors.transparent,
                            ),
                          ),
                          child: FramedAvatar(frameId: id, image: null, size: 58),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Full name'),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _username,
                  enabled: _usernameLockedUntil == null,
                  maxLength: 20,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: 'Username',
                    prefixText: '@',
                    helperText: _usernameLockedUntil == null
                        ? 'You can change it once a week'
                        : 'You can change it again on '
                            '${_usernameLockedUntil!.day}/'
                            '${_usernameLockedUntil!.month}/'
                            '${_usernameLockedUntil!.year}',
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _bio,
                  maxLength: 150,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Bio'),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: Text(_saving ? 'Saving...' : 'Save'),
                ),
              ],
            ),
    );
  }
}
