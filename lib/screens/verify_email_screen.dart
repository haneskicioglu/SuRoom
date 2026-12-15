import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app_colors.dart';
import '../theme_controller.dart';

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() =>
      _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool isLoading = false;

  bool get _d => ThemeController.isDark.value;

  Color get _headerBg =>
      _d ? const Color(0xFF2A2A2A) : AppColors.cream;

  Color get _logoRM =>
      _d ? const Color(0xFF40827B) : AppColors.teal;

  Color get _logoOO =>
      _d ? const Color(0xFF579D49) : AppColors.green;

  Color get _buttonText =>
      _d ? AppColors.onLime : AppColors.dark;

  Color get _buttonBorder =>
      _d ? AppColors.onLime : AppColors.teal;

  // EMAIL VERIFICATION
  Future<void> checkVerification() async {
    if (isLoading) return;

    setState(() => isLoading = true);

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

        if (!mounted) return;

        Navigator.pushNamedAndRemoveUntil(
          context,
          '/',
              (route) => false,
        );
      } else {
        showMessage('Your email is not verified yet.');
      }
    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? 'Verification failed.');
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // SUROOM LOGO
  Widget buildLogo() {
    return Container(
      height: 120,
      width: double.infinity,
      color: _headerBg,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          RichText(
            text: TextSpan(
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                letterSpacing: -1,
                fontFamily: 'Nexa',
              ),
              children: [
                TextSpan(
                  text: 'SU',
                  style: TextStyle(
                    color: AppColors.blue,
                    fontSize: 36,
                  ),
                ),
                TextSpan(
                  text: 'R',
                  style: TextStyle(
                    color: _logoRM,
                    fontSize: 32,
                  ),
                ),
                TextSpan(
                  text: 'OO',
                  style: TextStyle(
                    color: _logoOO,
                    fontSize: 32,
                  ),
                ),
                TextSpan(
                  text: 'M',
                  style: TextStyle(
                    color: _logoRM,
                    fontSize: 32,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 5),

          Text(
            'Sabanci University',
            style: TextStyle(
              color: _logoRM,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final email =
        FirebaseAuth.instance.currentUser?.email ?? '';

    return Scaffold(
      backgroundColor: _headerBg,

      body: SafeArea(
        child: Column(
          children: [

            // HEADER
            buildLogo(),

            // BLUE VERIFICATION AREA
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.blue_background,
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(26),
                    bottomRight: Radius.circular(26),
                  ),
                ),

                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 30,
                  ),

                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [

                      // EMAIL ICON
                      Center(
                        child: Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            color: AppColors.cream,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.mark_email_read_outlined,
                            color: AppColors.teal,
                            size: 52,
                          ),
                        ),
                      ),

                      const SizedBox(height: 30),

                      // TITLE
                      Text(
                        'Verify your email',
                        style: TextStyle(
                          color: AppColors.dark,
                          fontSize: 27,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 10),

                      Text(
                        'We have sent a verification link to '
                            'your university email address.',
                        style: TextStyle(
                          color: AppColors.grey,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),

                      const SizedBox(height: 26),

                      // EMAIL ADDRESS CARD
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.cream,
                          borderRadius:
                          BorderRadius.circular(7),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.email_outlined,
                              color: AppColors.teal,
                              size: 26,
                            ),

                            const SizedBox(width: 12),

                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'University email',
                                    style: TextStyle(
                                      color: AppColors.grey,
                                      fontSize: 12,
                                    ),
                                  ),

                                  const SizedBox(height: 6),

                                  Text(
                                    email,
                                    style: TextStyle(
                                      color: AppColors.dark,
                                      fontSize: 13,
                                      fontWeight:
                                      FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      Text(
                        'Open your inbox, click the '
                            'verification link and return '
                            'to SuRoom.',
                        style: TextStyle(
                          color: AppColors.dark,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),

                      const SizedBox(height: 32),

                      // VERIFY BUTTON
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: isLoading
                              ? null
                              : checkVerification,

                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.lime,
                            foregroundColor: _buttonText,
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(5),
                              side: BorderSide(
                                color: _buttonBorder,
                                width: 1,
                              ),
                            ),
                          ),

                          child: isLoading
                              ? SizedBox(
                            width: 22,
                            height: 22,
                            child:
                            CircularProgressIndicator(
                              strokeWidth: 2,
                              color: _buttonText,
                            ),
                          )
                              : const Text(
                            'I have verified my email',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight:
                              FontWeight.bold,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // LOGOUT BUTTON
                      Center(
                        child: TextButton.icon(
                          onPressed: isLoading
                              ? null
                              : () async {
                            await FirebaseAuth.instance
                                .signOut();
                          },
                          icon: Icon(
                            Icons.logout,
                            color: AppColors.teal,
                            size: 18,
                          ),
                          label: Text(
                            'Back to login',
                            style: TextStyle(
                              color: AppColors.teal,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}