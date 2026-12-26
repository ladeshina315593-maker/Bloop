import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../main.dart';
import '../pages/auth/country_select_screen.dart';
import '../repositories/profile_repository.dart';
import 'main_screen.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool failed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => route());
  }

  void open(Widget screen, {bool overWelcome = false}) {
    final navigator = Navigator.of(context);
    navigator.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => overWelcome ? const WelcomeScreen() : screen,
      ),
      (route) => false,
    );
    if (overWelcome) {
      navigator.push(MaterialPageRoute(builder: (_) => screen));
    }
  }

  Future<void> route() async {
    setState(() => failed = false);
    try {
      var user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        open(const WelcomeScreen());
        return;
      }
      if (!user.emailVerified) {
        open(const VerifyEmailScreen(), overWelcome: true);
        return;
      }
      await user.getIdToken(true);
      final profile = await ProfileRepository().getProfile(user.uid);
      if (!mounted) return;
      if (profile == null) {
        open(const CountrySelectScreen(), overWelcome: true);
      } else {
        open(const MainScreen());
      }
    } catch (e) {
      debugPrint('Startup failed: $e');
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: failed
            ? TextButton(
                onPressed: route,
                child: const Text('Check your internet and tap to retry'),
              )
            : const CircularProgressIndicator(color: Colors.black),
      ),
    );
  }
}

class VerifyEmailScreen extends StatelessWidget {
  const VerifyEmailScreen({super.key});

  void notice(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> check(BuildContext context) async {
    try {
      await FirebaseAuth.instance.currentUser?.reload();
      if (!context.mounted) return;
      if (FirebaseAuth.instance.currentUser?.emailVerified ?? false) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const AuthGate()),
          (route) => false,
        );
      } else {
        notice(context, 'Not verified yet. Open the link in your email.');
      }
    } catch (_) {
      if (context.mounted) notice(context, 'Could not check. Try again.');
    }
  }

  Future<void> resend(BuildContext context) async {
    try {
      await FirebaseAuth.instance.currentUser?.sendEmailVerification();
      if (context.mounted) notice(context, 'Email sent. Check spam too.');
    } catch (_) {
      if (context.mounted) notice(context, 'Please wait a bit and try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = FirebaseAuth.instance.currentUser?.email ?? 'your email';
    return Scaffold(
      appBar: AppBar(title: const Text('Verify your email')),
      body: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Open the link we sent to $email, then come back here.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => check(context),
              child: const Text('I have verified'),
            ),
            TextButton(
              onPressed: () => resend(context),
              child: const Text('Resend email'),
            ),
            TextButton(
              onPressed: () async {
                await FirebaseAuth.instance.signOut();
                if (context.mounted) Navigator.pop(context);
              },
              child: const Text('Use another account'),
            ),
          ],
        ),
      ),
    );
  }
}
