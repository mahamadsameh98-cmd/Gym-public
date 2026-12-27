/// The one document an account writes when it is created.
///
/// Accounts only, for now: the rest of the app still reads its own local data,
/// and this document exists so the same account can be recognised on a second
/// install. It is written by the account holder and readable by them alone.
class MemberDocument {
  const MemberDocument({
    required this.uid,
    required this.email,
    required this.name,
    required this.city,
    required this.area,
    required this.createdAt,
  });

  /// The Firebase Auth uid. The document id, so one account is one document.
  final String uid;
  final String email;
  final String name;
  final String city;
  final String area;
  final DateTime createdAt;

  Map<String, dynamic> toMap() => <String, dynamic>{
        'email': email,
        'name': name,
        'city': city,
        'area': area,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  static MemberDocument? fromMap(String uid, Map<String, dynamic> map) {
    final Object? email = map['email'];
    if (email is! String) {
      return null;
    }
    return MemberDocument(
      uid: uid,
      email: email,
      name: map['name'] is String ? map['name'] as String : '',
      city: map['city'] is String ? map['city'] as String : '',
      area: map['area'] is String ? map['area'] as String : '',
      createdAt: DateTime.tryParse(
              map['createdAt'] is String ? map['createdAt'] as String : '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}
