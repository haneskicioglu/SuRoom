
class User {
  String name;
  final String email;
  dynamic settings;
  String? preferredClub;
  List<dynamic>? clubs;
  dynamic? claim;

  User({required this.name, required this.email, preferredClub, settings, clubs, claim});
}