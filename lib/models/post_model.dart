import 'package:cloud_firestore/cloud_firestore.dart';

class PostModel {
  final String? id;
  final String item;
  final String notes;
  final String? imagePath; // Local file path (from image_picker)
  final double? latitude;
  final double? longitude;
  final String? locationDescription;
  final DateTime dateTime;
  final String status; // 'Not Returned' or 'Returned'
  final String name;
  final String? social;
  final String type; // 'lost' or 'found'
  final String userId;
  final bool useVerification; // Whether contact requires verification
  final String? verificationQuestion; // Question to ask for verification
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  PostModel({
    this.id,
    required this.item,
    required this.notes,
    this.imagePath,
    this.latitude,
    this.longitude,
    this.locationDescription,
    required this.dateTime,
    required this.status,
    required this.name,
    this.social,
    required this.type,
    required this.userId,
    this.useVerification = false,
    this.verificationQuestion,
    this.createdAt,
    this.updatedAt,
  });

  /// Create PostModel from Firestore document snapshot
  factory PostModel.fromMap(Map<String, dynamic> map, String id) {
    return PostModel(
      id: id,
      item: map['item'] ?? '',
      notes: map['notes'] ?? '',
      imagePath: map['imagePath'],
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      locationDescription: map['locationDescription'],
      dateTime: map['dateTime'] != null
          ? (map['dateTime'] as Timestamp).toDate()
          : DateTime.now(),
      status: map['status'] ?? 'Not Returned',
      name: map['name'] ?? '',
      social: map['social'],
      type: map['type'] ?? 'lost',
      userId: map['userId'] ?? '',
      useVerification: map['useVerification'] ?? false,
      verificationQuestion: map['verificationQuestion'],
      createdAt: map['createdAt'],
      updatedAt: map['updatedAt'],
    );
  }

  /// Convert PostModel to Map for Firestore (create)
  Map<String, dynamic> toMap() {
    return {
      'item': item,
      'notes': notes,
      'imagePath': imagePath,
      'latitude': latitude,
      'longitude': longitude,
      'locationDescription': locationDescription,
      'dateTime': Timestamp.fromDate(dateTime),
      'status': status,
      'name': name,
      'social': social,
      'type': type,
      'userId': userId,
      'useVerification': useVerification,
      'verificationQuestion': verificationQuestion,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Convert PostModel to Map for Firestore (update)
  Map<String, dynamic> toUpdateMap() {
    return {
      'item': item,
      'notes': notes,
      'imagePath': imagePath,
      'latitude': latitude,
      'longitude': longitude,
      'locationDescription': locationDescription,
      'dateTime': Timestamp.fromDate(dateTime),
      'status': status,
      'name': name,
      'social': social,
      'type': type,
      'useVerification': useVerification,
      'verificationQuestion': verificationQuestion,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Check if the post matches a search query
  bool matchesSearch(String query) {
    final q = query.toLowerCase();
    return item.toLowerCase().contains(q) ||
        notes.toLowerCase().contains(q) ||
        name.toLowerCase().contains(q) ||
        (locationDescription?.toLowerCase().contains(q) ?? false);
  }
}
