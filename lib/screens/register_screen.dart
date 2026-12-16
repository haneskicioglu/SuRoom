import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../app_colors.dart';
import '../theme_controller.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() =>
      _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  bool isLoading = false;
  bool hidePassword = true;
  bool hideConfirmPassword = true;

  User? pendingUser;

  Future<void> registerBackend(
      String email,
      String password,
      ) async {
    final url = Uri.parse(
      'https://suroom.youcantdrop.com/api/register',
    );

    final response = await http.post(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({
        'email': email,
        'password': password,
      }),
    ).timeout(const Duration(seconds: 15));

    debugPrint('Register status: ${response.statusCode}');

    final contentType = response.headers['content-type'] ?? '';
    final responseBody = response.body.trimLeft();

    if (contentType.toLowerCase().contains('text/html') ||
        responseBody.startsWith('<')) {
      throw Exception('Server returned HTML instead of JSON.');
    }

    if (response.statusCode != 200 && response.statusCode != 201) {
      String? errorMessage;

      try {
        final decoded = jsonDecode(responseBody);
        if (decoded is Map && decoded['e'] != null) {
          errorMessage = decoded['e'].toString();
        }
      } on FormatException {
        // responseBody wasn't valid JSON; fall back to status code message below
      }

      if (errorMessage != null && errorMessage.isNotEmpty) {
        throw Exception('Unable to register: $errorMessage');
      }

      throw Exception('Registration failed (${response.statusCode}).');
    }
  }
  // THEME COLORS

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

  // FIREBASE REGISTRATION

  Future<void> register() async {
    if (isLoading) return;

    if (pendingUser == null &&
        !_formKey.currentState!.validate()) {
      return;
    }

    final username = emailController.text.trim();
    final password = passwordController.text;
    final email = '$username@sabanciuniv.edu';

    setState(() => isLoading = true);

    try {
      if (pendingUser == null) {
        await registerBackend(email, password);

        final credential = await FirebaseAuth.instance
            .signInWithEmailAndPassword(
          email: email,
          password: password,
        );

        pendingUser = credential.user;
      }

      await pendingUser!.sendEmailVerification(
        ActionCodeSettings(
          url: 'https://auth.suroom.youcantdrop.com/',
          handleCodeInApp: true,
          linkDomain: 'auth.suroom.youcantdrop.com',
          androidPackageName: 'com.youcantdrop.suroom',
          androidInstallApp: true,
          iOSBundleId: 'com.youcantdrop.suroom.app',
        ),
      );

      if (!mounted) return;

      showMessage('Verification email sent!');

      // Return to AuthGate.
      // AuthGate will display VerifyEmailScreen.
      Navigator.popUntil(
        context,
            (route) => route.isFirst,
      );

    } on FirebaseAuthException catch (e) {
      showMessage(e.message ?? 'Authentication failed.');
        } catch (e) {
        final message = e.toString().replaceFirst('Exception: ', '');
        showMessage(message.isNotEmpty ? message : 'An error occurred.');
      } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  // SHOW MESSAGES

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  // SUROOM LOGO

  Widget buildLogo() {
    return Container(
      height: 120,
      width: double.infinity,
      color: _headerBg,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Column(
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

          Positioned(
            left: 8,
            top: 8,
            child: IconButton(
              onPressed: isLoading
                  ? null
                  : () => Navigator.maybePop(context),
              icon: Icon(
                Icons.arrow_back_ios_new,
                color: _logoRM,
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // REUSABLE FIELD LABEL

  Widget fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.dark,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // REUSABLE INPUT DECORATION

  InputDecoration inputDecoration(
      String hint, {
        Widget? suffixIcon,
      }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontSize: 13,
        color: AppColors.grey,
      ),
      filled: true,
      fillColor: AppColors.cream,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(6),
        borderSide: BorderSide.none,
      ),
    );
  }

  // MAIN UI

  @override
  Widget build(BuildContext context) {
    final fieldsEnabled =
        !isLoading && pendingUser == null;

    return Scaffold(
      backgroundColor: _headerBg,

      body: SafeArea(
        child: Column(
          children: [

            // HEADER

            buildLogo(),

            // BLUE REGISTRATION AREA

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
                    vertical: 20,
                  ),

                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [

                        // TITLE

                        Text(
                          'Create your account',
                          style: TextStyle(
                            color: AppColors.dark,
                            fontSize: 27,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 8),

                        Text(
                          'Join SuRoom and find your next study space.',
                          style: TextStyle(
                            color: AppColors.grey,
                            fontSize: 13,
                          ),
                        ),

                        const SizedBox(height: 34),

                        // UNIVERSITY EMAIL

                        fieldLabel('Sabanci University Email'),

                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                enabled: fieldsEnabled,
                                controller: emailController,
                                keyboardType:
                                TextInputType.emailAddress,
                                autocorrect: false,
                                style: TextStyle(
                                  color: AppColors.dark,
                                ),
                                decoration:
                                inputDecoration('Username'),

                                validator: (value) {
                                  final username =
                                      value?.trim() ?? '';

                                  if (username.isEmpty) {
                                    return 'Required';
                                  }

                                  if (!RegExp(
                                    r'^[^@\s]+$',
                                  ).hasMatch(username)) {
                                    return 'Username only';
                                  }

                                  return null;
                                },
                              ),
                            ),

                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              child: Text(
                                '@sabanciuniv.edu',
                                style: TextStyle(
                                  color: AppColors.dark,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 20),

                        // PASSWORD

                        fieldLabel('Password'),

                        TextFormField(
                          enabled: fieldsEnabled,
                          controller: passwordController,
                          obscureText: hidePassword,
                          style: TextStyle(
                            color: AppColors.dark,
                          ),

                          decoration: inputDecoration(
                            'Create a password',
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

                          validator: (value) {
                            if (value == null ||
                                value.length < 6) {
                              return 'At least 6 characters required';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 6),

                        Text(
                          'Use at least 6 characters.',
                          style: TextStyle(
                            color: AppColors.grey,
                            fontSize: 11,
                          ),
                        ),

                        const SizedBox(height: 20),

                        // CONFIRM PASSWORD

                        fieldLabel('Confirm password'),

                        TextFormField(
                          enabled: fieldsEnabled,
                          controller: confirmPasswordController,
                          obscureText: hideConfirmPassword,
                          style: TextStyle(
                            color: AppColors.dark,
                          ),

                          decoration: inputDecoration(
                            'Repeat your password',
                            suffixIcon: IconButton(
                              icon: Icon(
                                hideConfirmPassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: AppColors.teal,
                              ),
                              onPressed: () {
                                setState(() {
                                  hideConfirmPassword =
                                  !hideConfirmPassword;
                                });
                              },
                            ),
                          ),

                          validator: (value) {
                            if (value != passwordController.text) {
                              return 'Passwords do not match';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 28),

                        // REGISTER BUTTON

                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton(
                            onPressed: isLoading
                                ? null
                                : register,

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
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: _buttonText,
                              ),
                            )
                                : Text(
                              pendingUser == null
                                  ? 'Send verification email'
                                  : 'Retry verification email',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        // RETURN TO LOGIN

                        Center(
                          child: TextButton(
                            onPressed: isLoading
                                ? null
                                : () async {
                              if (pendingUser != null) {
                                await FirebaseAuth.instance
                                    .signOut();
                              }

                              if (!mounted) return;

                              Navigator.popUntil(
                                context,
                                    (route) => route.isFirst,
                              );
                            },
                            child: Text(
                              'Already have an account? Log in',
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
            ),
          ],
        ),
      ),
    );
  }
}