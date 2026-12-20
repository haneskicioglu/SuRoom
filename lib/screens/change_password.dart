import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../app_colors.dart';

class ChangePasswordScreen extends StatefulWidget {
  final String? code;

  const ChangePasswordScreen({
    super.key,
    this.code,
  });

  @override
  State<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState
    extends State<ChangePasswordScreen> {

  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  bool isLoading = false;
  bool emailSent = false;
  bool codeVerified = false;
  bool hidePassword = true;

  String? verifiedEmail;
  String? verificationError;

  @override
  void initState() {
    super.initState();

    if (widget.code != null) {
      verifyCode();
    }
  }

  // SEND PASSWORD RESET EMAIL

  Future<void> sendResetEmail() async {
    if (isLoading) return;

    String email = emailController.text.trim();

    if (!email.contains('@')) {
      email = '$email@sabanciuniv.edu';
    }

    if (!RegExp(
      r'^[^@\s]+@sabanciuniv\.edu$',
      caseSensitive: false,
    ).hasMatch(email)) {
      showMessage('Please enter your university email.');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() => isLoading = true);

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: email,

        actionCodeSettings: ActionCodeSettings(
          url: 'https://auth.suroom.youcantdrop.com/',
          handleCodeInApp: true,
          linkDomain: 'auth.suroom.youcantdrop.com',
          androidPackageName: 'com.youcantdrop.suroom',
          androidInstallApp: true,
          iOSBundleId: 'com.youcantdrop.suroom.app',
        ),
      );

      if (!mounted) return;

      setState(() => emailSent = true);

      showMessage(
        'If your account exists, a password reset link '
            'will be sent to your email.',
      );

    } on FirebaseAuthException catch (e) {
      debugPrint('Password reset error: ${e.code}');

      if (!mounted) return;

      if (e.code == 'user-not-found') {
        setState(() => emailSent = true);

        showMessage(
          'If your account exists, a password reset link '
              'will be sent to your email.',
        );

      } else if (e.code == 'too-many-requests') {
        showMessage(
          'Too many requests. Please try again later.',
        );

      } else {
        showMessage(
          'Could not send password reset email.',
        );
      }

    } catch (e) {
      showMessage('An unexpected error occurred.');
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  // VERIFY CODE FROM EMAIL LINK

  Future<void> verifyCode() async {
    final code = widget.code;

    if (code == null || code.isEmpty) return;

    setState(() {
      isLoading = true;
      verificationError = null;
    });

    try {
      final email = await FirebaseAuth.instance
          .verifyPasswordResetCode(code);

      if (!mounted) return;

      setState(() {
        verifiedEmail = email;
        codeVerified = true;
      });

      debugPrint('Password reset code verified.');

    } on FirebaseAuthException catch (e) {
      debugPrint('Reset verification error: ${e.code}');

      if (!mounted) return;

      setState(() {
        codeVerified = false;
        verificationError = e.code == 'network-request-failed'
            ? 'Unable to verify the link. Check your connection.'
            : 'Invalid or expired reset link. Request a new link.';
      });

    } catch (e) {
      if (!mounted) return;

      setState(() {
        verificationError = 'Could not verify the reset link.';
      });

    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  // CHANGE PASSWORD

  Future<void> changePassword() async {
    if (isLoading || !codeVerified || widget.code == null) {
      return;
    }

    final password = passwordController.text;
    final confirmPassword = confirmPasswordController.text;

    if (password.length < 6) {
      showMessage(
        'Password must contain at least 6 characters.',
      );
      return;
    }

    if (password != confirmPassword) {
      showMessage('Passwords do not match.');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() => isLoading = true);

    try {
      await FirebaseAuth.instance.confirmPasswordReset(
        code: widget.code!,
        newPassword: password,
      );

      if (!mounted) return;

      passwordController.clear();
      confirmPasswordController.clear();

      showMessage('Password changed successfully!');

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/',
            (route) => false,
      );

    } on FirebaseAuthException catch (e) {
      debugPrint('Change password error: ${e.code}');

      if (!mounted) return;

      if (e.code == 'expired-action-code' ||
          e.code == 'invalid-action-code') {
        passwordController.clear();
        confirmPasswordController.clear();

        setState(() {
          codeVerified = false;
          verificationError =
          'Your reset link has expired. Request a new link.';
        });

      } else {
        showMessage(
          e.message ?? 'Could not change password.',
        );
      }

    } catch (e) {
      showMessage('An unexpected error occurred.');
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  // SHOW MESSAGE

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
      );
  }

  // INPUT DESIGN

  InputDecoration inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: AppColors.grey,
        fontSize: 13,
      ),
      filled: true,
      fillColor: AppColors.cream,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide.none,
      ),
    );
  }

  Widget fieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: TextStyle(
          color: AppColors.dark,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.blue_background,

      appBar: AppBar(
        title: const Text('SuRoom'),
        centerTitle: true,
        backgroundColor: AppColors.cream,
        foregroundColor: AppColors.teal,
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              const SizedBox(height: 30),

              // HEADER ICON

              Center(
                child: CircleAvatar(
                  radius: 50,
                  backgroundColor: AppColors.cream,
                  child: Icon(
                    codeVerified
                        ? Icons.lock_reset
                        : Icons.mark_email_unread_outlined,
                    color: AppColors.teal,
                    size: 48,
                  ),
                ),
              ),

              const SizedBox(height: 30),

              // TITLE

              Text(
                codeVerified
                    ? 'Change password'
                    : 'Forgot password?',
                style: TextStyle(
                  color: AppColors.dark,
                  fontSize: 27,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              if (verificationError != null) ...[
                Text(
                  verificationError!,
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontSize: 13,
                  ),
                ),

                const SizedBox(height: 16),
              ],

              // PASSWORD RESET MODE

              if (codeVerified) ...[

                Text(
                  'Create a new password for your account.',
                  style: TextStyle(
                    color: AppColors.grey,
                    fontSize: 13,
                  ),
                ),

                const SizedBox(height: 16),

                Text(
                  verifiedEmail ?? '',
                  style: TextStyle(
                    color: AppColors.teal,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 24),

                fieldLabel('New password'),

                TextField(
                  controller: passwordController,
                  obscureText: hidePassword,
                  enabled: !isLoading,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: inputDecoration(
                    'Enter your new password',
                  ).copyWith(
                    suffixIcon: IconButton(
                      icon: Icon(
                        hidePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: AppColors.teal,
                      ),
                      onPressed: () {
                        setState(() {
                          hidePassword = !hidePassword;
                        });
                      },
                    ),
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  'Use at least 6 characters.',
                  style: TextStyle(
                    color: AppColors.grey,
                    fontSize: 11,
                  ),
                ),

                const SizedBox(height: 20),

                fieldLabel('Confirm password'),

                TextField(
                  controller: confirmPasswordController,
                  obscureText: hidePassword,
                  enabled: !isLoading,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: inputDecoration(
                    'Repeat your new password',
                  ),
                ),

              ] else ...[

                // EMAIL REQUEST MODE

                Text(
                  emailSent
                      ? 'Check your university inbox and '
                      'click the password reset link.'
                      : 'Enter your university email address '
                      'to reset your SuRoom password.',
                  style: TextStyle(
                    color: AppColors.grey,
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 24),

                fieldLabel('University email'),

                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  enabled: !isLoading,
                  autocorrect: false,
                  decoration: inputDecoration(
                    'username@sabanciuniv.edu',
                  ),
                ),

              ],

              const SizedBox(height: 28),

              // MAIN BUTTON

              SizedBox(
                width: double.infinity,
                height: 48,

                child: ElevatedButton(
                  onPressed: isLoading
                      ? null
                      : codeVerified
                      ? changePassword
                      : sendResetEmail,

                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.lime,
                    foregroundColor: AppColors.onLime,
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                      side: BorderSide(
                        color: AppColors.teal,
                        width: 1,
                      ),
                    ),
                  ),

                  child: isLoading
                      ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                      : Text(
                    codeVerified
                        ? 'Change password'
                        : emailSent
                        ? 'Resend reset link'
                        : 'Send reset link',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // RETURN BUTTON

              Center(
                child: TextButton(
                  onPressed: isLoading
                      ? null
                      : () {
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      '/',
                          (route) => false,
                    );
                  },

                  child: Text(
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
    );
  }
}