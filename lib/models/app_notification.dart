class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    this.isRead = false,
  });

  final String id;
  final String title;
  final String body;
  final bool isRead;

  AppNotification asRead() => isRead
      ? this
      : AppNotification(id: id, title: title, body: body, isRead: true);
}
