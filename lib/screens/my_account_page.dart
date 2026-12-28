import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../app_colors.dart';
import '../theme_controller.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';

class Accountpage extends StatelessWidget {
  final VoidCallback? onBack;

  const Accountpage({super.key, this.onBack});

  String getName(UserProvider userProvider) {
    final name = userProvider.name?.trim();
    if (name != null && name.isNotEmpty) {
      return name;
    }
    return 'SuRoom User';
  }

  // Generate initials for the profile avatar.
  String getInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));

    return parts
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
  }

  // Edit and save the display name in Firebase.
  Future<void> editProfile(
      BuildContext context,
      User user,
      UserProvider userProvider
      ) async {
    String name = getName(userProvider);

    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit profile'),
        content: TextFormField(
          initialValue: name,
          textCapitalization: TextCapitalization.words,
          maxLength: 80,
          onChanged: (value) => name = value,
          decoration: const InputDecoration(
            labelText: 'Full name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              if (name.trim().isNotEmpty) {
                Navigator.pop(dialogContext, name.trim());
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (newName == null) return;

    try {
      if (newName == null || newName == getName(userProvider)) return;

      final error = await userProvider.updateName(newName);
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error ?? 'Profile updated successfully'),
        ),
      );
    } on Exception catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
        ),
      );
    }
  }

  // Log out and return to AuthGate.
  Future<void> logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out'),
        content: const Text(
          'Are you sure you want to log out?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: const Text(
              'Log out',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final navigator = Navigator.of(
      context,
      rootNavigator: true,
    );

    try {
      await FirebaseAuth.instance.signOut();

      if (!navigator.mounted) return;

      navigator.pushNamedAndRemoveUntil(
        '/',
            (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Logout failed'),
        ),
      );
    }
  }

  // Reusable settings row.
  Widget settingsTile({
    required IconData icon,
    required String title,
    required String description,
    required Color textColor,
    required Color accentColor,
    required VoidCallback onTap,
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
      trailing: trailing ??
          Icon(
            Icons.chevron_right,
            color: accentColor,
          ),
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

  void comingSoon(BuildContext context, String title) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$title coming soon')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ThemeController.isDark,
      builder: (context, dark, _) {
        final backgroundColor = dark
            ? const Color(0xFF1B252A)
            : AppColors.blue_background;

        final cardColor = dark
            ? const Color(0xFF29363D)
            : AppColors.cream;

        final textColor = dark
            ? Colors.white
            : AppColors.dark;

        final accentColor = dark
            ? const Color(0xFF8BC9B2)
            : AppColors.teal;

        return Scaffold(
          backgroundColor: backgroundColor,

          appBar: AppBar(
            toolbarHeight: 80,
            backgroundColor: backgroundColor,
            surfaceTintColor: Colors.transparent,
            systemOverlayStyle: dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,

            leading: IconButton(
              icon: Icon(
                Icons.arrow_back_ios_new,
                color: textColor,
              ),
              onPressed: () {
                if (onBack != null) {
                  onBack!();
                } else {
                  Navigator.maybePop(context);
                }
              },
            ),

            title: Text(
              'My Account',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ),

          body: StreamBuilder<User?>(
            stream: FirebaseAuth.instance.userChanges(),
            initialData: FirebaseAuth.instance.currentUser,

            builder: (context, snapshot) {
              final user = snapshot.data;
              final userProvider = context.watch<UserProvider>();
              final name = getName(userProvider);

              return SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    20, 8, 20, 24,
                  ),
                  children: [

                    // PROFILE CARD
                    Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [

                          // PROFILE AVATAR
                          CircleAvatar(
                            radius: 42,
                            backgroundColor: AppColors.teal,
                            child: Text(
                              getInitials(name),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),

                          const SizedBox(height: 14),

                          // FULL NAME
                          Text(
                            name,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: textColor,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 5),

                          Text(
                            'Sabancı University',
                            style: TextStyle(
                              color: textColor.withAlpha(160),
                              fontSize: 13,
                            ),
                          ),

                          const SizedBox(height: 12),

                          // EMAIL VERIFICATION STATUS
                          Row(
                            mainAxisAlignment:
                            MainAxisAlignment.center,
                            children: [
                              Icon(
                                user?.emailVerified == true
                                    ? Icons.verified_user
                                    : Icons.gpp_maybe_outlined,
                                size: 18,
                                color: user?.emailVerified == true
                                    ? accentColor
                                    : Colors.orange,
                              ),

                              const SizedBox(width: 6),

                              Text(
                                user?.emailVerified == true
                                    ? 'Email verified'
                                    : 'Email not verified',
                                style: TextStyle(
                                  color:
                                  user?.emailVerified == true
                                      ? accentColor
                                      : Colors.orange,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 18),
                          const Divider(),
                          const SizedBox(height: 8),

                          // EMAIL ADDRESS
                          Row(
                            children: [
                              Icon(
                                Icons.email_outlined,
                                color: accentColor,
                                size: 21,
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
                                        color:
                                        textColor.withAlpha(150),
                                        fontSize: 11,
                                      ),
                                    ),

                                    const SizedBox(height: 4),

                                    Text(
                                      user?.email ?? 'Not logged in',
                                      style: TextStyle(
                                        color: textColor,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 18),

                          // EDIT PROFILE BUTTON
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: user == null
                                  ? null
                                  : () => editProfile(context, user, userProvider),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 18,
                              ),
                              label: const Text('Edit profile'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: accentColor,
                                side: BorderSide(
                                  color: accentColor,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius:
                                  BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // PREFERENCES
                    sectionTitle('Preferences', textColor),

                    settingsGroup(
                      color: cardColor,
                      children: [
                        settingsTile(
                          icon: Icons.dark_mode_outlined,
                          title: 'Dark Mode',
                          description: 'Change the app appearance',
                          textColor: textColor,
                          accentColor: accentColor,
                          onTap: () {
                            ThemeController.setDark(!dark);
                          },
                          trailing: Switch(
                            value: dark,
                            activeTrackColor: AppColors.teal,
                            onChanged: ThemeController.setDark,
                          ),
                        ),

                        const Divider(height: 1, indent: 70),

                        settingsTile(
                          icon: Icons.notifications_outlined,
                          title: 'Notifications',
                          description: 'Events and room reservations',
                          textColor: textColor,
                          accentColor: accentColor,
                          onTap: () {
                            Navigator.pushNamed(
                              context,
                              '/notifications',
                            );
                          },
                        ),

                        const Divider(height: 1, indent: 70),

                        settingsTile(
                          icon: Icons.location_on_outlined,
                          title: 'Location Settings',
                          description: 'Location and event privacy',
                          textColor: textColor,
                          accentColor: accentColor,
                          onTap: () {
                            Navigator.pushNamed(
                              context,
                              '/location_settings'
                            );
                          },
                        ),

                        const Divider(height: 1, indent: 70),

                        settingsTile(
                          icon: Icons.groups_outlined,
                          title: 'Club Preferences',
                          description: 'Manage club preferences',
                          textColor: textColor,
                          accentColor: accentColor,
                          onTap: () {
                            Navigator.pushNamed(
                              context,
                              '/club_preferences'
                            );
                          },
                        ),
                        const Divider(height: 1, indent: 70),

                        settingsTile(
                          icon: Icons.no_accounts_rounded,
                          title: 'Delete Account',
                          description: 'Permanently delete your account',
                          textColor: textColor,
                          accentColor: accentColor,
                          onTap: () {
                            Navigator.pushNamed(
                                context,
                                '/delete_account'
                            );
                          },
                        ),
                      ],
                    ),

                    // DEVELOPER SETTINGS
                    sectionTitle('Developer', textColor),

                    settingsGroup(
                      color: cardColor,
                      children: [
                        settingsTile(
                          icon: Icons.location_on_outlined,
                          title: 'Debug Location',
                          description: 'Location and sensor debugging',
                          textColor: textColor,
                          accentColor: accentColor,
                          onTap: () {
                            Navigator.pushNamed(
                              context,
                              '/sensor_debug',
                            );
                          },
                        ),
                      ],
                    ),

                    const SizedBox(height: 28),

                    // LOGOUT BUTTON
                    SizedBox(
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: user == null
                            ? () => Navigator.pushNamedAndRemoveUntil(
                          context,
                          '/',
                              (route) => false,
                        )
                            : () => logout(context),
                        icon: Icon(
                          user == null
                              ? Icons.login
                              : Icons.logout,
                        ),
                        label: Text(
                          user == null ? 'Log in' : 'Log out',
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: cardColor,
                          foregroundColor: user == null
                              ? accentColor
                              : Colors.redAccent,
                          side: BorderSide(
                            color: user == null
                                ? accentColor
                                : Colors.redAccent,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                            BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    Text(
                      'SuRoom · Sabancı University',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: textColor.withAlpha(130),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}