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

  final TextEditingController nameController = TextEditingController();
  final TextEditingController usernameController = TextEditingController();

  File? profilePicture;
  File? customFrame;
  File? customBackground;

  Future<void> chooseImage(String type) async {
    try {
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );

      if (image == null) return;

      setState(() {
        if (type == 'profile') {
          profilePicture = File(image.path);
        } else if (type == 'frame') {
          customFrame = File(image.path);
        } else if (type == 'background') {
          customBackground = File(image.path);
        }
      });
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open your gallery. Please try again.'),
        ),
      );
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    usernameController.dispose();
    super.dispose();
  }

  Widget sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: Colors.black,
        ),
      ),
    );
  }

  Widget uploadButton({
    required String title,
    required VoidCallback onPressed,
  }) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.image_outlined),
      label: Text(title),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.black,
        side: const BorderSide(color: Color(0xFFDADADA)),
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  Widget textField({
    required String label,
    required String hint,
    required TextEditingController controller,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        sectionTitle(label),
        TextField(
          controller: controller,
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
          ),
        ),
      ],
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
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),

              const Text(
                'Make WAYV yours.',
                style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'Set up your profile and let people get to know you.',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.black54,
                ),
              ),

              const SizedBox(height: 28),

              sectionTitle('Profile preview'),

              Container(
                width: double.infinity,
                height: 205,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F0F0),
                  borderRadius: BorderRadius.circular(18),
                  image: customBackground == null
                      ? null
                      : DecorationImage(
                          image: FileImage(customBackground!),
                          fit: BoxFit.cover,
                        ),
                ),
                child: Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 112,
                        height: 112,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.black,
                            width: 4,
                          ),
                        ),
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
                      ),

                      if (customFrame != null)
                        ClipOval(
                          child: Image.file(
                            customFrame!,
                            width: 120,
                            height: 120,
                            fit: BoxFit.cover,
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 25),

              sectionTitle('Profile picture'),

              Center(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 48,
                      backgroundColor: const Color(0xFFF0F0F0),
                      backgroundImage: profilePicture == null
                          ? null
                          : FileImage(profilePicture!),
                      child: profilePicture == null
                          ? const Icon(
                              Icons.person,
                              size: 50,
                              color: Colors.black38,
                            )
                          : null,
                    ),
                    const SizedBox(height: 10),
                    uploadButton(
                      title: 'Choose profile picture',
                      onPressed: () => chooseImage('profile'),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              sectionTitle('Profile frame'),

              const Text(
                'Your default black circular frame is already selected.',
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: 13,
                ),
              ),

              const SizedBox(height: 10),

              uploadButton(
                title: 'Choose frame image',
                onPressed: () => chooseImage('frame'),
              ),

              const SizedBox(height: 24),

              sectionTitle('Profile background'),

              Container(
                height: 95,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F0F0),
                  borderRadius: BorderRadius.circular(12),
                  image: customBackground == null
                      ? null
                      : DecorationImage(
                          image: FileImage(customBackground!),
                          fit: BoxFit.cover,
                        ),
                ),
                alignment: Alignment.center,
                child: customBackground == null
                    ? const Text(
                        'Default WAYV background',
                        style: TextStyle(color: Colors.black54),
                      )
                    : null,
              ),

              const SizedBox(height: 10),

              uploadButton(
                title: 'Choose background image',
                onPressed: () => chooseImage('background'),
              ),

              const SizedBox(height: 28),

              textField(
                label: 'Full name',
                hint: 'Enter your name',
                controller: nameController,
              ),

              const SizedBox(height: 22),

              textField(
                label: 'Username',
                hint: 'Choose a username',
                controller: usernameController,
              ),

              const SizedBox(height: 22),

              sectionTitle('Your country'),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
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
                          color: Colors.black,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: () {
                    if (nameController.text.trim().isEmpty ||
                        usernameController.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Please enter your name and username.',
                          ),
                        ),
                      );
                      return;
                    }

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Profile details are ready. Saving is not connected yet.',
                        ),
                      ),
                    );
                  },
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
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }
}
