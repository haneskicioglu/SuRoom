import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_colors.dart';
import '../models/app_notification.dart';
import '../services/notification_controller.dart';
import '../theme_controller.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ThemeController.isDark,
      builder: (context, dark, _) => Scaffold(
        backgroundColor: AppColors.blue_background,
        appBar: AppBar(
          toolbarHeight: 80,
          backgroundColor: AppColors.blue_background,
          surfaceTintColor: AppColors.blue_background,
          systemOverlayStyle: SystemUiOverlayStyle(
            statusBarColor: AppColors.blue_background,
            statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            statusBarBrightness: dark ? Brightness.dark : Brightness.light,
          ),
          title: Text(
            'Notifications',
            style: TextStyle(
              fontSize: 30, fontWeight: FontWeight.w700, color: AppColors.dark,
            ),
          ),
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new, color: AppColors.dark, size: 22),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: ValueListenableBuilder<List<AppNotification>>(
          valueListenable: NotificationController.items,
          builder: (context, items, _) {
            if (items.isEmpty) {
              return Center(
                child: Text('No notifications',
                    style: TextStyle(color: AppColors.dark)),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              itemCount: items.length,
              separatorBuilder: (_, index) => const SizedBox(height: 16),
              itemBuilder: (context, index) {
                final item = items[index];
                return Dismissible(
                  key: ValueKey(item.id),
                  direction: DismissDirection.endToStart,
                  onDismissed: (_) => NotificationController.remove(item.id),
                  background: Container(
                    alignment: AlignmentDirectional.centerEnd,
                    padding: const EdgeInsets.all(20),
                    color: Colors.red.shade700,
                    child: const Icon(Icons.delete_outline, color: Colors.white),
                  ),
                  child: Material(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(8),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => NotificationController.markRead(item.id),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(item.title,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: item.isRead
                                          ? FontWeight.w600 : FontWeight.w800,
                                      color: AppColors.teal,
                                    ),
                                  ),
                                ),
                                if (!item.isRead)
                                  Icon(Icons.circle, size: 10,
                                      color: AppColors.teal, semanticLabel: 'Unread'),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(item.body,
                              style: TextStyle(
                                fontSize: 18, height: 1.3,
                                color: dark ? Colors.white : Colors.black,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
