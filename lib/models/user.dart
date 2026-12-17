class AppUser {
  final String name;
  final String email;
  final bool emailVerified;
  final Map<String, dynamic> settings;
  final String? preferredClub;
  final List<Map<String, dynamic>> clubs;
  final Map<String, dynamic>? claim;

  const AppUser({
    required this.name,
    required this.email,
    required this.emailVerified,
    required this.settings,
    required this.preferredClub,
    required this.clubs,
    required this.claim,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final settings = json['settings'];
    final claim = json['claim'];
    final clubs = json['clubs'];

    return AppUser(
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      emailVerified: json['emailVerified'] == true,
      settings: settings is Map
          ? Map<String, dynamic>.from(settings)
          : const {},
      preferredClub: json['preferredClub']?.toString(),
      clubs: clubs is List
          ? clubs
              .whereType<Map>()
              .map((club) => Map<String, dynamic>.from(club))
              .toList()
          : const [],
      claim: claim is Map ? Map<String, dynamic>.from(claim) : null,
    );
  }
}
