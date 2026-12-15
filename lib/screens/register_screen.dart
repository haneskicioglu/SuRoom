import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() =>
      _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isLoading = false;
  bool emailSent = false;

  User? pendingUser;

  Future<void> register() async {
    if (isLoading) return;

    final username = emailController.text.trim();
    final password = passwordController.text;

    if (username.isEmpty ||
        username.contains('@') ||
        password.length < 6) {
      showMessage('Please enter a valid email and password.');
      return;
    }

    final email = '$username@sabanciuniv.edu';

    setState(() => isLoading = true);

    try {
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      pendingUser = credential.user;

      await pendingUser!.sendEmailVerification();

      if (!mounted) return;

      setState(() => emailSent = true);

      showMessage('Verification email sent!');

    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? 'Registration failed.');
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  void showMessage(String message) {
    if (!mounted) return;

    Navigator.popUntil(context, (route) => route.isFirst);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Register'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'Create your account',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 32),

            TextField(
              controller: emailController,
              decoration: const InputDecoration(
                labelText: 'University email',
                suffixText: '@sabanciuniv.edu',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 16),

            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 24),

            ElevatedButton(
              onPressed: isLoading || emailSent
                  ? null
                  : register,
              child: isLoading
                  ? const CircularProgressIndicator()
                  : Text(
                emailSent
                    ? 'Email sent'
                    : 'Send verification email',
              ),
            ),

            if (emailSent)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Check your university inbox and '
                      'click the verification link.',
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }
}