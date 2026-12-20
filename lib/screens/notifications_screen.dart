import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../app_colors.dart';
import '../theme_controller.dart';

import '../models/app_notification.dart';
import '../providers/notification_provider.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});


  Future<void> _confirmClearAll(
    BuildContext context,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.cream,

          title: Text(
            'Clear notifications?',
            style: TextStyle(
              color: AppColors.dark,
              fontWeight: FontWeight.w700,
            ),
          ),

          content: Text(
            'Are you sure you want to delete '
            'all notifications?',
            style: TextStyle(
              color: AppColors.dark,
            ),
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },

              child: Text(
                'Cancel',
                style: TextStyle(
                  color: AppColors.teal,
                ),
              ),
            ),

            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },

              child: const Text(
                'Clear All',
                style: TextStyle(
                  color: Colors.red,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed == true && context.mounted) {
      context.read<NotificationProvider>().clearAll();
    }
  }

  @override
  Widget build(BuildContext context) {

    final provider =
        context.watch<NotificationProvider>();

    final notifications = provider.notifications;

    return ValueListenableBuilder<bool>(
      valueListenable: ThemeController.isDark,

      builder: (context, dark, _) {
        return Scaffold(
          backgroundColor: AppColors.blue_background,

          appBar: AppBar(
            toolbarHeight: 80,

            backgroundColor: AppColors.blue_background,

            surfaceTintColor: AppColors.blue_background,

            systemOverlayStyle: SystemUiOverlayStyle(
              statusBarColor: AppColors.blue_background,

              statusBarIconBrightness: dark
                  ? Brightness.light
                  : Brightness.dark,

              statusBarBrightness: dark
                  ? Brightness.dark
                  : Brightness.light,
            ),

            title: Text(
              'Notifications',

              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: AppColors.dark,
              ),
            ),

            leading: IconButton(
              icon: Icon(
                Icons.arrow_back_ios_new,
                color: AppColors.dark,
                size: 22,
              ),

              onPressed: () {
                Navigator.pop(context);
              },
            ),


            actions: [
              if (!provider.isEmpty)
                PopupMenuButton<String>(
                  color: AppColors.cream,

                  icon: Icon(
                    Icons.more_vert,
                    color: AppColors.dark,
                  ),

                  onSelected: (value) {
                    if (value == 'read') {
                      context
                          .read<NotificationProvider>()
                          .markAllAsRead();
                    }

                    if (value == 'clear') {
                      _confirmClearAll(context);
                    }
                  },

                  itemBuilder: (context) => [
                    PopupMenuItem<String>(
                      value: 'read',

                      enabled: provider.hasUnread,

                      child: Row(
                        children: [
                          Icon(
                            Icons.done_all,
                            color: AppColors.teal,
                            size: 20,
                          ),

                          const SizedBox(width: 10),

                          Text(
                            'Mark all as read',

                            style: TextStyle(
                              color: AppColors.dark,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const PopupMenuItem<String>(
                      value: 'clear',

                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                            size: 20,
                          ),

                          SizedBox(width: 10),

                          Text(
                            'Clear all',

                            style: TextStyle(
                              color: Colors.red,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

              const SizedBox(width: 8),
            ],
          ),


          body: provider.isEmpty
              ? _emptyState()

              : Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,

                  children: [

                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        20,
                        8,
                        20,
                        4,
                      ),

                      child: Row(
                        children: [
                          Text(
                            '${provider.unreadCount} unread',

                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.teal,
                            ),
                          ),

                          const Spacer(),

                          if (provider.hasUnread)
                            TextButton(
                              onPressed: () {
                                context
                                    .read<NotificationProvider>()
                                    .markAllAsRead();
                              },

                              child: Text(
                                'Mark all as read',

                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight:
                                      FontWeight.w600,
                                  color: AppColors.teal,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),


                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(
                          20,
                          12,
                          20,
                          24,
                        ),

                        itemCount: notifications.length,

                        separatorBuilder: (_, index) =>
                            const SizedBox(height: 16),

                        itemBuilder: (context, index) {
                          final notification =
                              notifications[index];

                          return _notificationCard(
                            context,
                            notification,
                            dark,
                          );
                        },
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }


  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,

        children: [
          Icon(
            Icons.notifications_off_outlined,
            size: 64,
            color: AppColors.teal,
          ),

          const SizedBox(height: 16),

          Text(
            'No notifications',

            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.dark,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'You are all caught up!',

            style: TextStyle(
              fontSize: 16,
              color: AppColors.grey,
            ),
          ),
        ],
      ),
    );
  }


  Widget _notificationCard(
    BuildContext context,
    AppNotification notification,
    bool dark,
  ) {
    return Dismissible(
      key: ValueKey(notification.id),

      direction: DismissDirection.endToStart,


      onDismissed: (_) {
        context
            .read<NotificationProvider>()
            .removeNotification(notification.id);
      },

      background: Container(
        alignment: AlignmentDirectional.centerEnd,

        padding: const EdgeInsets.all(20),

        decoration: BoxDecoration(
          color: Colors.red.shade700,

          borderRadius: BorderRadius.circular(8),
        ),

        child: const Icon(
          Icons.delete_outline,
          color: Colors.white,
          size: 26,
        ),
      ),

      child: Material(
        color: AppColors.cream,

        borderRadius: BorderRadius.circular(8),

        clipBehavior: Clip.antiAlias,

        child: InkWell(

          onTap: () {
            context
                .read<NotificationProvider>()
                .markAsRead(notification.id);
          },

          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              20,
              20,
              20,
              22,
            ),

            child: Column(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        notification.title,

                        style: TextStyle(
                          fontSize: 18,

                          fontWeight: notification.isRead
                              ? FontWeight.w600
                              : FontWeight.w800,

                          color: AppColors.teal,
                        ),
                      ),
                    ),


                    if (!notification.isRead)
                      Icon(
                        Icons.circle,
                        size: 10,
                        color: AppColors.teal,
                        semanticLabel: 'Unread',
                      ),
                  ],
                ),

                const SizedBox(height: 14),

                Text(
                  notification.body,

                  style: TextStyle(
                    fontSize: 18,
                    height: 1.3,

                    color: dark
                        ? Colors.white
                        : Colors.black,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
      ),
    );
  }
}
