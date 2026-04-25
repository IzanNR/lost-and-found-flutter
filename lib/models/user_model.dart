import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String email;
  final Timestamp? createdAt;

  UserModel({
    required this.uid,
    required this.email,
    this.createdAt,
  });

  /// Create UserModel from Firestore document snapshot
  factory UserModel.fromMap(Map<String, dynamic> map, String uid) {
    return UserModel(
      uid: uid,
      email: map['email'] ?? '',
      createdAt: map['createdAt'],
    );
  }

  /// Convert UserModel to Map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'email': email,
      'createdAt': createdAt ?? FieldValue.serverTimestamp(),
    };
  }
}
