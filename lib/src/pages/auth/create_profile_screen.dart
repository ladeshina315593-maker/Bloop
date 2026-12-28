
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions, Supabase;
import 'package:firebase_auth/firebase_auth.dart';

import '../../app/main_screen.dart';
import '../../models/profile_model.dart';
import '../../repositories/profile_repository.dart';

class CreateProfileScreen extends StatefulWidget {
  final String selectedCountry;
  final String selectedCountryFlag;
  final String selectedCountryPhoneCode;

  const CreateProfileScreen({
    super.key,
    required this.selectedCountry,
    required this.selectedCountryFlag,
    required this.selectedCountryPhoneCode,
  });

  @override
  State<CreateProfileScreen> createState() =>
      _CreateProfileScreenState();
}

class _CreateProfileScreenState extends State<CreateProfileScreen> {
  final ImagePicker picker = ImagePicker();

  final nameController = TextEditingController();
  final usernameController = TextEditingController();

  final _formKey = GlobalKey<FormState>();

  File? profilePicture;
  File? customBackground;

  int selectedFrame = 0;
  int selectedBackground = 0;

  bool isLoading = false;

  // WAYV's eight built-in profile frames.
  final List<String> frameAssets = [
    'assets/images/Meta_AI_black_frame_round_white_stripes_20261122_115046.png',
    'assets/images/Meta_AI_black_frame_round_white_dots_20261122_120511.png',
    'assets/images/Meta_AI_black_frame_round_blue_stripes_20261122_115346.png',
    'assets/images/Meta_AI_blue_frame_round_wave_20261122_121904.png',
    'assets/images/Meta_AI_green_frame_round_leopard_20261122_115444.png',
    'assets/images/Meta_AI_pink_frame_round_hearts_20261122_115718.png',
    'assets/images/Meta_AI_purple_frame_round_gold_stars_20261122_115928.png',
    'assets/images/Meta_AI_red_frame_round_zebra_20261122_115803.png',
  ];

  final List<String> frameNames = [
    'White Stripes',
    'White Dots',
    'Blue Stripes',
    'Blue Wave',
    'Green Leopard',
    'Pink Hearts',
    'Purple Stars',
    'Red Zebra',
  ];

  final List<List<Color>> backgroundStyles = [
    [const Color(0xFFF0F0F0), const Color(0xFFFFFFFF)],
    [const Color(0xFF222222), const Color(0xFF555555)],
    [const Color(0xFFE5E5E5), const Color(0xFFBDBDBD)],
    [const Color(0xFFD6D0C8), const Color(0xFFF5F2ED)],
    [const Color(0xFF333333), const Color(0xFF111111)],
  ];

  @override
  void dispose() {
    nameController.dispose();
    usernameController.dispose();
    super.dispose();
  }

  Future<void> chooseImage(String type) async {
    try {
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1440,
      );

      if (image == null || !mounted) return;

      setState(() {
        if (type == 'profile') {
          profilePicture = File(image.path);
        } else if (type == 'background') {
          customBackground = File(image.path);
        }
      });
    } catch (e) {
      if (!mounted) return;
      showMessage('Unable to open gallery. Please try again.');
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.black,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget sectionTitle(String title, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 5),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 12,
                color: Colors.black54,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget uploadButton({
    required String title,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.add_photo_alternate_outlined),
      label: Text(title),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.black,
        side: const BorderSide(color: Color(0xFFDADADA)),
        padding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 13,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  // For each frame, in pixels of its 1600px image:
  // ring width, centre x, centre y, picture width.
  static const List<List<double>> frameFit = [
    [1274, 800, 800, 1110], // White Stripes
    [976, 800, 800, 894], // White Dots
    [1170, 802, 784, 940], // Blue Stripes
    [996, 801, 800, 930], // Blue Wave
    [1223, 801, 800, 1064], // Green Leopard
    [1268, 801, 801, 1116], // Pink Hearts
    [1129, 800, 800, 1012], // Purple Stars
    [1211, 801, 800, 874], // Red Zebra
  ];

  // Makes every frame ring the same size, with the picture filling the hole.
  Widget framedCircle(int index, double size, Widget picture) {
    final fit = frameFit[index];
    final scale = size / fit[0];

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(
            child: SizedBox.square(
              dimension: fit[3] * scale,
              child: ClipOval(child: picture),
            ),
          ),
          Positioned(
            left: size / 2 - fit[1] * scale,
            top: size / 2 - fit[2] * scale,
            width: 1600 * scale,
            height: 1600 * scale,
            child: IgnorePointer(
              child: Image.asset(frameAssets[index], fit: BoxFit.fill),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildProfilePicture({double size = 136}) {
    return framedCircle(
      selectedFrame,
      size,
      profilePicture == null
          ? Container(
              color: const Color(0xFFF0F0F0),
              child: Icon(Icons.person, size: size * 0.48, color: Colors.black38),
            )
          : Image.file(profilePicture!, fit: BoxFit.cover),
    );
  }

  Widget buildPreview() {
    return Container(
      height: 235,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: customBackground == null
            ? LinearGradient(
                colors: backgroundStyles[selectedBackground],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        image: customBackground == null
            ? null
            : DecorationImage(
                image: FileImage(customBackground!),
                fit: BoxFit.cover,
              ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 15),
            child: buildProfilePicture(size: 145),
          ),
          Positioned(
            bottom: 18,
            child: Text(
              nameController.text.isEmpty
                  ? 'Your Name'
                  : nameController.text,
              style: TextStyle(
                color: selectedBackground == 1 ||
                        selectedBackground == 4
                    ? Colors.white
                    : Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: 17,
                shadows: const [
                  Shadow(
                    color: Colors.black26,
                    blurRadius: 5,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Displays all eight actual PNG frames.
  Widget buildFrameOptions() {
    return Wrap(
      spacing: 12,
      runSpacing: 16,
      children: List.generate(frameAssets.length, (index) {
        final isSelected = selectedFrame == index;

        return GestureDetector(
          onTap: () {
            setState(() {
              selectedFrame = index;
            });
          },
          child: SizedBox(
            width: 76,
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 68,
                  height: 68,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? Colors.black
                          : const Color(0xFFE5E5E5),
                      width: isSelected ? 2.5 : 1,
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      framedCircle(
                        index,
                        57,
                        Container(
                          color: const Color(0xFFF0F0F0),
                          child: const Icon(Icons.person, color: Colors.black38, size: 32),
                        ),
                      ),
                      if (isSelected)
                        const Positioned(
                          right: 0,
                          top: 0,
                          child: CircleAvatar(
                            radius: 10,
                            backgroundColor: Colors.black,
                            child: Icon(Icons.check, size: 12, color: Colors.white),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  frameNames[index],
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: isSelected
                        ? FontWeight.bold
                        : FontWeight.normal,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget buildBackgroundOptions() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: List.generate(backgroundStyles.length, (index) {
        return GestureDetector(
          onTap: () {
            setState(() {
              selectedBackground = index;
              customBackground = null;
            });
          },
          child: Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: backgroundStyles[index],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selectedBackground == index
                    ? Colors.black
                    : Colors.transparent,
                width: 2,
              ),
            ),
            child: selectedBackground == index
                ? const Icon(
                    Icons.check,
                    color: Colors.black,
                  )
                : null,
          ),
        );
      }),
    );
  }

  Widget buildTextField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required String? Function(String?) validator,
    TextCapitalization capitalization = TextCapitalization.none,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        sectionTitle(label),
        TextFormField(
          controller: controller,
          textCapitalization: capitalization,
          validator: validator,
          onChanged: (_) {
            setState(() {});
          },
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: const Color(0xFFF7F7F7),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 17,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: Color(0xFFE5E5E5),
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: Color(0xFFE5E5E5),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: Colors.black,
              ),
            ),
            errorMaxLines: 2,
          ),
        ),
      ],
    );
  }

  String? validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your full name.';
    }

    if (value.trim().length < 2) {
      return 'Your name is too short.';
    }

    return null;
  }

  String? validateUsername(String? value) {
    final username = value?.trim() ?? '';

    if (username.isEmpty) {
      return 'Please choose a username.';
    }

    if (username.length < 3) {
      return 'Username must contain at least 3 characters.';
    }

    if (username.length > 20) {
      return 'Username cannot exceed 20 characters.';
    }

    if (!RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(username)) {
      return 'Use only letters, numbers and underscores.';
    }

    return null;
  }

  // Uploads a picture into the user's own folder and returns its link.
  Future<String?> uploadImage(File? file, String uid, String name) async {
    if (file == null) return null;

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

  Future<void> continueProfile() async {
    if (!_formKey.currentState!.validate()) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      showMessage('Please sign in first.');
      return;
    }

    setState(() => isLoading = true);

    try {
      final pictureUrl = await uploadImage(profilePicture, user.uid, 'profile');
      final backgroundUrl =
          await uploadImage(customBackground, user.uid, 'background');

      await ProfileRepository().saveProfile(
        ProfileModel(
          uid: user.uid,
          fullName: nameController.text,
          username: usernameController.text,
          country: widget.selectedCountry,
          countryFlag: widget.selectedCountryFlag,
          countryPhoneCode: widget.selectedCountryPhoneCode,
          profilePictureUrl: pictureUrl,
          backgroundUrl: backgroundUrl,
          frameId: frameNames[selectedFrame].toLowerCase().replaceAll(' ', '_'),
          backgroundStyle: 'style_$selectedBackground',
          createdAt: DateTime.now(),
        ),
      );
      if (mounted) {
        Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainScreen()),
        (route) => false,
      );
      }
    } on StateError catch (e) {
      if (mounted) showMessage(e.message);
    } catch (e) {
      debugPrint('Profile save failed: $e');
      if (mounted) showMessage('Could not save your profile: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // Displays the selected country, flag and international dialling code.
  Widget buildCountryDisplay() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFE5E5E5),
        ),
      ),
      child: Row(
        children: [
          Text(
            widget.selectedCountryFlag,
            style: const TextStyle(fontSize: 28),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.selectedCountry,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Colors.black,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  widget.selectedCountryPhoneCode,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.check_circle,
            color: Colors.black,
            size: 20,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(
            Icons.arrow_back,
            color: Colors.black,
          ),
        ),
        title: const Text(
          'Create Profile',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),

                const Text(
                  'Make WAYV yours.',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Create your identity and let the world discover you.',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.black54,
                  ),
                ),

                const SizedBox(height: 28),

                sectionTitle(
                  'Profile preview',
                  subtitle: 'See your picture with your selected frame.',
                ),

                buildPreview(),

                const SizedBox(height: 28),

                sectionTitle('Profile picture'),

                Center(
                  child: Column(
                    children: [
                      buildProfilePicture(size: 136),

                      const SizedBox(height: 12),

                      uploadButton(
                        title: 'Upload picture',
                        onPressed: () => chooseImage('profile'),
                      ),

                      if (profilePicture != null)
                        TextButton(
                          onPressed: () {
                            setState(() {
                              profilePicture = null;
                            });
                          },
                          child: const Text(
                            'Remove picture',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 26),

                sectionTitle(
                  'Profile frame',
                  subtitle: 'Choose one of the 8 WAYV frames. You can change it anytime.',
                ),

                buildFrameOptions(),

                const SizedBox(height: 26),

                sectionTitle(
                  'Profile background',
                  subtitle: 'Select a WAYV background or upload yours.',
                ),

                buildBackgroundOptions(),

                const SizedBox(height: 14),

                uploadButton(
                  title: 'Upload background',
                  onPressed: () => chooseImage('background'),
                ),

                if (customBackground != null)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        customBackground = null;
                      });
                    },
                    child: const Text(
                      'Remove custom background',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),

                const SizedBox(height: 28),

                buildTextField(
                  label: 'Full name',
                  hint: 'Enter your full name',
                  controller: nameController,
                  capitalization: TextCapitalization.words,
                  validator: validateName,
                ),

                const SizedBox(height: 22),

                buildTextField(
                  label: 'Username',
                  hint: 'Choose a unique username',
                  controller: usernameController,
                  validator: validateUsername,
                ),

                const SizedBox(height: 24),

                sectionTitle('Your country'),

                buildCountryDisplay(),

                const SizedBox(height: 32),

                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : continueProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      isLoading ? 'Saving...' : 'Continue',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 30),
              ],
            ),
          ),
        ),
      ),
    );
  }
}