
class User {
  String name;
  final String email;
  dynamic settings;
  String? preferredClub;
  List<dynamic>? clubs;

  User({required this.name, required this.email, preferredClub, settings, clubs});
}