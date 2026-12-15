import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class VerifyEmailScreen extends StatelessWidget {
  const VerifyEmailScreen({super.key});

  Future<void> checkVerification(BuildContext context) async {
    try {
      await FirebaseAuth.instance.currentUser?.reload();

      final user = FirebaseAuth.instance.currentUser;

      if (user != null && user.emailVerified) {
        final prefs = await SharedPreferences.getInstance();

        await prefs.setBool('rememberMe', true);

        await prefs.setString(
          'username',
          user.email!.split('@').first,
        );

        await user.getIdToken(true);

        debugPrint('Email verified successfully!');
        debugPrint('Remember me set to true');

        if (!context.mounted) return;

        Navigator.pushNamedAndRemoveUntil(
          context,
          '/',
              (route) => false,
        );

      } else {
        if (!context.mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Your email is not verified yet.'),
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      debugPrint('Verification error: ${e.code}');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.mark_email_unread_outlined,
                size: 70,
              ),

              const SizedBox(height: 20),

              const Text(
                'Verify your email',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              Text(
                'Verification email sent to:\n'
                    '${FirebaseAuth.instance.currentUser?.email}',
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 24),

              ElevatedButton(
                onPressed: () => checkVerification(context),
                child: const Text('I have verified my email'),
              ),

              TextButton(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                },
                child: const Text('Log out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}