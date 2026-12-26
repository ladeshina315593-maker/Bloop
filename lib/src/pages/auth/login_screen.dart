import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../app/auth_gate.dart';
import '../../repositories/auth_repository.dart';

class LoginScreen extends StatefulWidget {
const LoginScreen({super.key});

@override
State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
final _formKey = GlobalKey<FormState>();
final emailController = TextEditingController();
final passwordController = TextEditingController();

bool hidePassword = true;
bool isSubmitting = false;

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
return 'Please enter your password.';
}

return null;

}

Future<void> login() async {
  FocusScope.of(context).unfocus();
  if (isSubmitting || !_formKey.currentState!.validate()) return;
  setState(() => isSubmitting = true);

  try {
    await AuthRepository().login(
      email: emailController.text,
      password: passwordController.text,
    );
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AuthGate()),
      (route) => false,
    );
  } on FirebaseException catch (e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(e.message ?? 'Could not sign you in.')),
    );
  } finally {
    if (mounted) setState(() => isSubmitting = false);
  }
}

Future<void> forgotPassword() async {
  final messenger = ScaffoldMessenger.of(context);
  if (validateEmail(emailController.text) != null) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Type your email above first.')),
    );
    return;
  }
  try {
    await AuthRepository().sendPasswordResetEmail(emailController.text);
    messenger.showSnackBar(const SnackBar(
      content: Text('If that account exists, a reset email is on its way.'),
    ));
  } on FirebaseException catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(e.message ?? 'Could not send the email.')),
    );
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
padding: const EdgeInsets.fromLTRB(26, 12, 26, 30),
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
                  'WELCOME BACK',
                  style: TextStyle(
                    color: muted,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2.5,
                  ),
                ),

                const SizedBox(height: 13),

                const Text(
                  'Good to see you.',
                  style: TextStyle(
                    color: black,
                    fontSize: 31,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                  ),
                ),

                const SizedBox(height: 12),

                const Text(
                  'Sign in to continue your WAYV journey.',
                  style: TextStyle(
                    color: muted,
                    fontSize: 14,
                    height: 1.6,
                  ),
                ),

                const SizedBox(height: 43),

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
                  'Password',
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
                  onFieldSubmitted: (_) => login(),
                  decoration: fieldDecoration(
                    hint: 'Enter your password',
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

                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: forgotPassword,
                    child: const Text('Forgot password?'),
                  ),
                ),
                const SizedBox(height: 34),

                SizedBox(
                  width: double.infinity,
                  height: 59,
                  child: ElevatedButton(
                    onPressed: isSubmitting ? null : login,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: black,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.black54,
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
                          'Sign in',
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

                const SizedBox(height: 27),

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