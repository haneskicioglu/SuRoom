
import '../app_colors.dart';
import '../theme_controller.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:http/http.dart' as http;

import '../providers/user_provider.dart';

class DeleteAccount extends StatefulWidget {
  const DeleteAccount({super.key});

  @override
  State<DeleteAccount> createState() => _DeleteAccountState();
}

class _DeleteAccountState extends State<DeleteAccount> {
  bool _isDeleting = false;

  Future<void> _deleteAccount() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw StateError('You are not signed in.');

      final idToken = await user.getIdToken();
      String appCheckToken = '';
      try {
        appCheckToken = await FirebaseAppCheck.instance.getToken() ?? '';
      } catch (e) {}

      if (idToken == null || appCheckToken == null) {
        throw StateError('Could not get the required security tokens.');
      }
      final response = await http.delete(
        Uri.parse('https://suroom.youcantdrop.com/api/me'),
        headers: {
          'Authorization': idToken,
          'x-firebase-appcheck': appCheckToken,
        },
      );

      if (response.statusCode != 200) {
        throw Exception(
          '(${response.statusCode}) ${response.body}',
        );
      }
      await FirebaseAuth.instance.signOut();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Account deleted successfully. Goodbye!')),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    final clubs = user.clubs;

    return PopScope<Object?>(
      canPop: !_isDeleting,
      child: Scaffold(
        backgroundColor: AppColors.blueBackground,
        appBar: AppBar(
          backgroundColor: AppColors.blueBackground,
          surfaceTintColor: AppColors.blueBackground,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new, color: AppColors.dark, size: 22),
            onPressed: _isDeleting?null:() => Navigator.maybePop(context),
          ),
          title: Text(
            'Delete Account',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppColors.dark,
            ),
          ),
        ),
        body: user.loading && clubs.isEmpty
            ? Center(child: CircularProgressIndicator(color: AppColors.teal))
            : deleteAccountForm(context, clubs.isEmpty)
        )
    );
  }
  Widget settingsTile({
    required IconData icon,
    required String title,
    required String description,
    required Color textColor,
    required Color accentColor,
    required VoidCallback? onTap,
    Widget? trailing,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 6,
      ),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: accentColor.withAlpha(25),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: accentColor),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: textColor,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          description,
          style: TextStyle(
            color: textColor.withAlpha(170),
            fontSize: 12,
          ),
        ),
      ),
      trailing: trailing ?? (onTap != null ?
          Icon(
            Icons.chevron_right,
            color: accentColor,
          )
      : null),
      onTap: onTap,
    );
  }

  Widget sectionTitle(String title, Color color) {
    return Padding(
      padding: const EdgeInsets.only(
        top: 24,
        bottom: 10,
        left: 4,
      ),
      child: Text(
        title,
        style: TextStyle(
          color: color,
          fontSize: 16,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
  Widget settingsGroup({
    required Color color,
    required List<Widget> children,
  }) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
  Widget deleteAccountForm(BuildContext context, bool notBoardMember) {
    final bool dark = ThemeController.isDark.value;
    final backgroundColor = dark
        ? const Color(0xFF1B252A)
        : AppColors.blueBackground;

    final cardColor = dark
        ? const Color(0xFF29363D)
        : AppColors.cream;

    final textColor = dark
        ? Colors.white
        : AppColors.dark;

    final accentColor = dark
        ? const Color(0xFF8BC9B2)
        : AppColors.teal;
    return ListView(
        children: [
          Padding(
          padding: const EdgeInsets.fromLTRB(32, 32, 32, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.warning_amber_outlined, size: 56, color: AppColors.red),
              const SizedBox(height: 12),
              Text(
                'Please read this carefully!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: AppColors.dark,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'This screen shows you what actually happens when you decide to delete your account.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: AppColors.grey),
              ),
              const SizedBox(height: 6),
              Text(
                'Please understand what happens and be sure before confirming account deletion.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: AppColors.grey),
              ),

            ],
          ),

        ),
          Padding(
          padding: const EdgeInsets.fromLTRB(15, 0, 15, 32),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sectionTitle('This information will be deleted', AppColors.dark),
            settingsGroup(
              color: cardColor,
              children: [
                settingsTile(
                  icon: Icons.settings,
                  title: 'Your Settings',
                  description: 'To keep the settings synced across devices, we store your settings on our services. We\'ll remove them.',
                  textColor: textColor,
                  accentColor: accentColor,
                  onTap: null,
                ),

                const Divider(height: 1, indent: 70),

                settingsTile(
                  icon: Icons.password,
                  title: 'Your Password',
                  description: 'We will remove your authentication details from Firebase.',
                  textColor: textColor,
                  accentColor: accentColor,
                  onTap: null,
                ),

                const Divider(height: 1, indent: 70),

                settingsTile(
                  icon: Icons.notifications_active_outlined,
                  title: 'Notification Keys',
                  description: 'We kept keys in our services to send notifications to your devices. We will remove them from our servers.',
                  textColor: textColor,
                  accentColor: accentColor,
                  onTap: null,
                ),
                if (notBoardMember) ...[
                  const Divider(height: 1, indent: 70),
                  settingsTile(
                    icon: Icons.account_circle_rounded,
                    title: 'Your Name & Email Address',
                    description: 'Since you don\'t manage any student clubs at the moment, we\'ll remove your profile from our database.',
                    textColor: textColor,
                    accentColor: accentColor,
                    onTap: null
                  )
                ]
              ],
            ),

            sectionTitle((!notBoardMember)?'This information will be retained':'This information may be retained later', AppColors.dark),
            settingsGroup(
              color: cardColor,
              children: [
                settingsTile(
                    icon: Icons.account_circle_rounded,
                    title: 'Your Name & Email Address',
                    description: (!notBoardMember)? 'Since you are managing clubs at the moment, we have to have your name and e-mail address on file in case your official reservations show up on our database. We only use this to mark your reservations as a club event. This is purely to populate the campus activities screen.':'In case you start to manage student clubs, your name and email address must be retrieved and retained in order to detect your official reservations as club events. This is purely to populate the campus activities screen.',
                    textColor: textColor,
                    accentColor: accentColor,
                    onTap: null
                ),
                if (!notBoardMember) ...[
                  const Divider(height: 1, indent: 70),
                  settingsTile(
                      icon: Icons.groups_outlined,
                      title: 'Club Preferences Setting',
                      description: 'In addition to marking your reservations as club events. In case you manage multiple clubs, we need to have this setting to automatically mark your events as though they are from the club you are managing.',
                      textColor: textColor,
                      accentColor: accentColor,
                      onTap: null
                    )
                  ]
                ],
              ),
            sectionTitle('You can always take these actions', AppColors.dark),
            settingsGroup(
              color: cardColor,
              children: [
                settingsTile(
                    icon: Icons.app_registration_rounded,
                    title: 'Register at anytime',
                    description: 'You can always register at anytime you want even when deleting your account.',
                    textColor: textColor,
                    accentColor: accentColor,
                    onTap: null
                ),
                const Divider(height: 1, indent: 70),
                settingsTile(
                    icon: Icons.email_outlined,
                    title: 'Contact Us',
                    description: 'If you have any questions or concerns, feel free to contact us at\nsuroom@youcantdrop.com',
                    textColor: textColor,
                    accentColor: accentColor,
                    onTap: () {
                      final Uri emailLaunchUri = Uri(
                        scheme: 'mailto',
                        path: 'suroom@youcantdrop.com',
                      );
                      launchUrl(emailLaunchUri);
                    }
                ),
              ],
            ),
            sectionTitle('Please make sure before confirming deletion', AppColors.dark),
            CustomButton(
                text: _isDeleting ? 'One moment please...' : 'Confirm Account Deletion',
                height: 60,
                background: AppColors.red,
                foreground: Colors.white,
                border: AppColors.red,
                onPressed: _isDeleting? null : () {
                  setState(() => _isDeleting = true);
                  showDialog(
                    context: context,
                    builder: (BuildContext context) {
                      return AlertDialog(
                        title: const Text('Confirm Account Deletion'),
                        content: const Text('Are you sure you want to delete your account? This action cannot be undone.'),
                        actions: <Widget>[
                          TextButton(
                            child: const Text('Cancel'),
                            onPressed: () {
                              Navigator.of(context).pop();
                              setState(() => _isDeleting = false);
                            },
                          ),
                          TextButton(
                            child: const Text('Delete'),
                            onPressed: () async {
                              Navigator.of(context).pop();
                              _deleteAccount();
                            },
                          ),
                        ],
                      );
                    },
                  );
                },
                fontSize: 24,
              ),
            ]
          )
        )
      ]
    );
  }
}