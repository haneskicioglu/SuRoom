import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../app_colors.dart';
import '../theme_controller.dart';

class Accountpage extends StatelessWidget {
  final VoidCallback? onBack;

  const Accountpage({super.key, this.onBack});

  @override
  Widget build(BuildContext context) {
    return _AccountpageContent(onBack: onBack);
  }
}

class _AccountpageContent extends StatelessWidget {
  final VoidCallback? onBack;

  const _AccountpageContent({this.onBack});

  bool get _d => ThemeController.isDark.value;

  Widget settingsCard({
    required String title,
    required String description,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(7),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: AppColors.teal,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 11),
                Text(
                  description,
                  style: TextStyle(
                    color: AppColors.dark,
                    fontSize: 13,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget darkModeCard() {
    return ValueListenableBuilder<bool>(
      valueListenable: ThemeController.isDark,
      builder: (context, dark, _) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(7),
          child: InkWell(
            onTap: () => ThemeController.setDark(!dark),
            borderRadius: BorderRadius.circular(7),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 15, 8, 15),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Dark Mode',
                          style: TextStyle(
                            color: AppColors.teal,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 11),
                        Text(
                          'Use a dark color theme across the app.',
                          style: TextStyle(
                            color: AppColors.dark,
                            fontSize: 13,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: dark,
                    activeColor: dark ? AppColors.onLime : AppColors.cream,
                    activeTrackColor: AppColors.teal,
                    onChanged: ThemeController.setDark,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: AppColors.blue_background,
        surfaceTintColor: AppColors.blue_background,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: AppColors.blue_background,
          statusBarIconBrightness: _d ? Brightness.light : Brightness.dark,
          statusBarBrightness: _d ? Brightness.dark : Brightness.light,
        ),
        title: Text(
          'Settings',
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            color: AppColors.dark,
          ),
        ),
        leading: Row(
          children: [
            IconButton(
              icon: Icon(Icons.arrow_back_ios_new,
                  color: AppColors.dark, size: 22),
              onPressed: () {
                if (onBack != null) {
                  onBack!();
                } else {
                  Navigator.maybePop(context);
                }
              },
            ),
          ],
        ),
      ),
      body: Container(
        color: AppColors.blue_background,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                darkModeCard(),


                settingsCard(
                  title: 'Notifications',
                  description: 'Notification settings regarding upcoming '
                      'events, upcoming reserved rooms, etc.',
                  onTap: () {
                    Navigator.pushNamed(context, '/notifications');
                  },
                ),


                settingsCard(
                  title: 'Privacy Settings',
                  description: 'Location accuracy setup, event privacy '
                      'settings, etc.',
                  onTap: () {
                    // TODO: Open privacy settings page.
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Privacy Settings')),
                    );
                  },
                ),


                settingsCard(
                  title: 'Co-Host Privacy',
                  description: 'Permissions for other club board members '
                      'to co-host events on your reserved rooms',
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Co-Host Privacy')),
                    );
                  },
                ),

                settingsCard(
                  title: 'Debug Location',
                  description:
                  'Debug location settings for development purposes.',
                  onTap: () {
                    Navigator.pushNamed(context, '/sensor_debug');
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}