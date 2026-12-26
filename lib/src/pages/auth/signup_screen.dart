import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../repositories/auth_repository.dart';
import '../../app/auth_gate.dart';

class SignUpScreen extends StatefulWidget {
const SignUpScreen({super.key});

@override
State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
final _formKey = GlobalKey<FormState>();
final emailController = TextEditingController();
final passwordController = TextEditingController();

bool hidePassword = true;

static const Color black = Color(0xFF090909);
static const Color muted = Color(0xFF777777);

@override
void dispose() {
emailController.dispose();
passwordController.dispose();
super.dispose();
}

String? validateEmail(String? value) {
final email = value?.trim() ?? '';

if (email.isEmpty) {
  return 'Please enter your email address.';
}

final emailPattern =
    RegExp(r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');

if (!emailPattern.hasMatch(email)) {
  return 'Please enter a valid email address.';
}

return null;

}

String? validatePassword(String? value) {
if (value == null || value.isEmpty) {
return 'Please create a password.';
}

if (value.length < 8) {
  return 'Your password must have at least 8 characters.';
}

return null;

}

bool isBusy = false;

Future<void> continueSignUp() async {
  FocusScope.of(context).unfocus();
  if (isBusy || !_formKey.currentState!.validate()) return;
  isBusy = true;

  try {
    await AuthRepository().register(
      email: emailController.text,
      password: passwordController.text,
    );
    try {
      await FirebaseAuth.instance.currentUser?.sendEmailVerification();
    } catch (_) {}
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AuthGate()),
      (route) => false,
    );
  } on FirebaseAuthException catch (e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(e.message ?? 'Could not create your account.')),
    );
  } finally {
    isBusy = false;
  }
}

InputDecoration fieldDecoration({
required String hint,
required IconData icon,
Widget? suffix,
}) {
return InputDecoration(
hintText: hint,
hintStyle: const TextStyle(color: Color(0xFFAAAAAA)),
prefixIcon: Icon(icon, color: muted, size: 21),
suffixIcon: suffix,
filled: true,
fillColor: const Color(0xFFF7F7F7),
contentPadding: const EdgeInsets.symmetric(
horizontal: 18,
vertical: 19,
),
border: OutlineInputBorder(
borderRadius: BorderRadius.circular(16),
borderSide: BorderSide.none,
),
enabledBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(16),
borderSide: const BorderSide(color: Color(0xFFEEEEEE)),
),
focusedBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(16),
borderSide: const BorderSide(color: black, width: 1.3),
),
errorBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(16),
borderSide: const BorderSide(color: Colors.redAccent),
),
focusedErrorBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(16),
borderSide: const BorderSide(color: Colors.redAccent, width: 1.3),
),
);
}

@override
Widget build(BuildContext context) {
return Scaffold(
backgroundColor: Colors.white,
body: SafeArea(
child: Stack(
children: [
Positioned(
top: -100,
right: -100,
child: Container(
width: 240,
height: 240,
decoration: const BoxDecoration(
color: Color(0xFFF7F7F7),
shape: BoxShape.circle,
),
),
),
SingleChildScrollView(
physics: const BouncingScrollPhysics(),
padding: const EdgeInsets.fromLTRB(26, 12, 26, 35),
child: Form(
key: _formKey,
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
IconButton(
onPressed: () => Navigator.pop(context),
icon: const Icon(
Icons.arrow_back_rounded,
color: black,
),
style: IconButton.styleFrom(
backgroundColor: const Color(0xFFF5F5F5),
fixedSize: const Size(46, 46),
),
),

                const SizedBox(height: 43),

                const Text(
                  'YOUR NEXT CHAPTER',
                  style: TextStyle(
                    color: muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.5,
                  ),
                ),

                const SizedBox(height: 13),

                const Text(
                  'Join WAYV.',
                  style: TextStyle(
                    color: black,
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                  ),
                ),

                const SizedBox(height: 12),

                const Text(
                  'Create your account and start connecting '
                  'with people around the world.',
                  style: TextStyle(
                    color: muted,
                    fontSize: 14,
                    height: 1.7,
                  ),
                ),

                const SizedBox(height: 40),

                const Text(
                  'Email address',
                  style: TextStyle(
                    color: black,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 11),

                TextFormField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  validator: validateEmail,
                  decoration: fieldDecoration(
                    hint: 'Enter your email address',
                    icon: Icons.email_outlined,
                  ),
                ),

                const SizedBox(height: 25),

                const Text(
                  'Create password',
                  style: TextStyle(
                    color: black,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 11),

                TextFormField(
                  controller: passwordController,
                  obscureText: hidePassword,
                  textInputAction: TextInputAction.done,
                  validator: validatePassword,
                  onFieldSubmitted: (_) => continueSignUp(),
                  decoration: fieldDecoration(
                    hint: 'Create a password',
                    icon: Icons.lock_outline_rounded,
                    suffix: IconButton(
                      onPressed: () {
                        setState(() {
                          hidePassword = !hidePassword;
                        });
                      },
                      icon: Icon(
                        hidePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: muted,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 17,
                      color: muted,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Use at least 8 characters. Choose a password '
                        'that is difficult for others to guess.',
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: muted,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 35),

                SizedBox(
                  width: double.infinity,
                  height: 59,
                  child: ElevatedButton(
                    onPressed: continueSignUp,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: black,
                      foregroundColor: Colors.white,
                      elevation: 4,
                      shadowColor: Colors.black.withValues(alpha: 0.15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(17),
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Continue',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(width: 10),
                        Icon(Icons.arrow_forward_rounded, size: 19),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 28),

                const Center(
                  child: Text(
                    'WAYV',
                    style: TextStyle(
                      color: Color(0xFFAAAAAA),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  ),
);

}
}