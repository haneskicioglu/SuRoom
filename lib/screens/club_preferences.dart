import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../app_colors.dart';
import '../providers/user_provider.dart';


class ClubPreferences extends StatelessWidget {
  const ClubPreferences({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<UserProvider>();
    final clubs = user.clubs;

    return Scaffold(
      backgroundColor: AppColors.blue_background,
      appBar: AppBar(
        backgroundColor: AppColors.blue_background,
        surfaceTintColor: AppColors.blue_background,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: AppColors.dark, size: 22),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(
          'Club Preferences',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: AppColors.dark,
          ),
        ),
      ),
      body: user.loading && clubs.isEmpty
          ? Center(child: CircularProgressIndicator(color: AppColors.teal))
          : clubs.isEmpty
          ? _notBoardMember()
          : ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(
            'Choose the club your room reservations belong to.',
            style: TextStyle(fontSize: 15, color: AppColors.dark),
          ),
          const SizedBox(height: 16),
          ...clubs.map((club) => _clubTile(context, user, club)),
        ],
      ),
    );
  }

  Widget _notBoardMember() {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.groups_outlined, size: 56, color: AppColors.grey),
            const SizedBox(height: 12),
            Text(
              'You are not a board member of any club.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Club preferences are only available to club board members.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: AppColors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _clubTile(
      BuildContext context,
      UserProvider user,
      Map<String, dynamic> club,
      ) {
    final url = club['url']?.toString() ?? '';
    final name = club['name']?.toString() ?? url;
    final code = club['code']?.toString() ?? '';
    final selected = url.isNotEmpty && url == user.preferredClub;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: AppColors.teal,
          ),
          title: Text(
            name,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: AppColors.dark,
            ),
          ),
          subtitle: code.isEmpty
              ? null
              : Text(code, style: TextStyle(color: AppColors.grey)),
          onTap: url.isEmpty || selected
              ? null
              : () async {
            final err = await user.updatePreferredClub(url);
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  err == null
                      ? '$name set as your preferred club.'
                      : 'Could not save: $err',
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}