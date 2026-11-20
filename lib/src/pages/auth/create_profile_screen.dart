
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class CreateProfileScreen extends StatefulWidget {
  final String selectedCountry;

  const CreateProfileScreen({
    super.key,
    required this.selectedCountry,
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
  File? customFrame;
  File? customBackground;

  int selectedFrame = 0;
  int selectedBackground = 0;

  bool isLoading = false;

  final List<Color> frameColors = [
    Colors.black,
    Colors.grey,
    const Color(0xFFC9A66B),
    const Color(0xFFB8B8B8),
    Colors.white,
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
      );

      if (image == null || !mounted) return;

      setState(() {
        if (type == 'profile') {
          profilePicture = File(image.path);
        } else if (type == 'frame') {
          customFrame = File(image.path);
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

  Widget buildProfilePicture() {
    return Container(
      width: 116,
      height: 116,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: frameColors[selectedFrame],
          width: 5,
        ),
      ),
      padding: const EdgeInsets.all(3),
      child: ClipOval(
        child: profilePicture == null
            ? Container(
                color: Colors.white,
                child: const Icon(
                  Icons.person,
                  size: 65,
                  color: Colors.black38,
                ),
              )
            : Image.file(
                profilePicture!,
                fit: BoxFit.cover,
              ),
      ),
    );
  }

  Widget buildPreview() {
    return Container(
      height: 215,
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
          buildProfilePicture(),

          if (customFrame != null)
            IgnorePointer(
              child: ClipOval(
                child: Image.file(
                  customFrame!,
                  width: 124,
                  height: 124,
                  fit: BoxFit.cover,
                ),
              ),
            ),

          Positioned(
            bottom: 20,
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

  Widget buildFrameOptions() {
    return Wrap(
      spacing: 15,
      runSpacing: 12,
      children: List.generate(frameColors.length, (index) {
        return GestureDetector(
          onTap: () {
            setState(() {
              selectedFrame = index;
              customFrame = null;
            });
          },
          child: Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(
                color: frameColors[index],
                width: 5,
              ),
              boxShadow: [
                if (selectedFrame == index)
                  const BoxShadow(
                    color: Colors.black26,
                    blurRadius: 5,
                  ),
              ],
            ),
            child: selectedFrame == index
                ? const Icon(
                    Icons.check,
                    size: 17,
                    color: Colors.black,
                  )
                : null,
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

  void continueProfile() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    showMessage(
      'Profile details are ready. Firebase saving will be connected next.',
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
                  subtitle: 'This is how your profile will look.',
                ),

                buildPreview(),

                const SizedBox(height: 28),

                sectionTitle('Profile picture'),

                Center(
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 49,
                        backgroundColor: const Color(0xFFF0F0F0),
                        backgroundImage: profilePicture == null
                            ? null
                            : FileImage(profilePicture!),
                        child: profilePicture == null
                            ? const Icon(
                                Icons.person,
                                size: 55,
                                color: Colors.black38,
                              )
                            : null,
                      ),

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
                  subtitle: 'Choose a style or upload your own.',
                ),

                buildFrameOptions(),

                const SizedBox(height: 14),

                uploadButton(
                  title: 'Upload custom frame',
                  onPressed: () => chooseImage('frame'),
                ),

                if (customFrame != null)
                  TextButton(
                    onPressed: () {
                      setState(() {
                        customFrame = null;
                      });
                    },
                    child: const Text(
                      'Remove custom frame',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),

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

                Container(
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
                      const Icon(
                        Icons.public,
                        color: Colors.black54,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.selectedCountry,
                          style: const TextStyle(
                            fontSize: 15,
                            color: Colors.black,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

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
                    child: const Text(
                      'Continue',
                      style: TextStyle(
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
