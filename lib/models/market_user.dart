class MarketUser {
  const MarketUser({
    required this.id,
    required this.name,
    required this.email,
    required this.emailVerified,
    this.photoUrl,
  });

  final String id;
  final String name;
  final String email;
  final bool emailVerified;
  final String? photoUrl;

  static final _campusEmail = RegExp(
    r'^[^@\s]+@sabanciuniv\.edu$',
    caseSensitive: false,
  );

  static bool isCampusEmail(String email) => _campusEmail.hasMatch(email);

  bool get isCampusMember => emailVerified && isCampusEmail(email);

  factory MarketUser.fromMap(String id, Map<String, dynamic> data) {
    return MarketUser(
      id: id,
      name: data['name'] is String ? data['name'] as String : '',
      email: data['email'] is String ? data['email'] as String : '',
      emailVerified: data['emailVerified'] == true,
      photoUrl: data['photoUrl'] is String ? data['photoUrl'] as String : null,
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'email': email,
    'emailVerified': emailVerified,
    if (photoUrl != null) 'photoUrl': photoUrl,
  };
}
