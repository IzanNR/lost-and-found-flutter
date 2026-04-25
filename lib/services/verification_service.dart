import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Model for a verification request
class VerificationRequest {
  final String? id;
  final String postId;
  final String requesterId;
  final String requesterEmail;
  final String answer;
  final String status; // 'pending', 'accepted', 'declined'
  final Timestamp? createdAt;
  final Timestamp? updatedAt;

  VerificationRequest({
    this.id,
    required this.postId,
    required this.requesterId,
    required this.requesterEmail,
    required this.answer,
    required this.status,
    this.createdAt,
    this.updatedAt,
  });

  factory VerificationRequest.fromMap(Map<String, dynamic> map, String id) {
    return VerificationRequest(
      id: id,
      postId: map['postId'] ?? '',
      requesterId: map['requesterId'] ?? '',
      requesterEmail: map['requesterEmail'] ?? '',
      answer: map['answer'] ?? '',
      status: map['status'] ?? 'pending',
      createdAt: map['createdAt'],
      updatedAt: map['updatedAt'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'postId': postId,
      'requesterId': requesterId,
      'requesterEmail': requesterEmail,
      'answer': answer,
      'status': status,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

/// Service for managing verification requests
/// Subcollection: posts/{postId}/verification_requests/{requestId}
class VerificationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Submit a verification request (anti-spam: 1 per user per post)
  Future<void> submitRequest(String postId, String answer) async {
    final user = FirebaseAuth.instance.currentUser!;

    // Check if user already has a request for this post (anti-spam)
    final existing = await _firestore
        .collection('posts')
        .doc(postId)
        .collection('verification_requests')
        .where('requesterId', isEqualTo: user.uid)
        .get();

    if (existing.docs.isNotEmpty) {
      throw Exception('You have already submitted a verification request for this post.');
    }

    final request = VerificationRequest(
      postId: postId,
      requesterId: user.uid,
      requesterEmail: user.email ?? '',
      answer: answer,
      status: 'pending',
    );

    await _firestore
        .collection('posts')
        .doc(postId)
        .collection('verification_requests')
        .add(request.toMap());
  }

  /// Get all verification requests for a post (owner view)
  Stream<QuerySnapshot> getRequestsForPost(String postId) {
    return _firestore
        .collection('posts')
        .doc(postId)
        .collection('verification_requests')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Get the current user's request status for a post
  Future<VerificationRequest?> getMyRequest(String postId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    final snapshot = await _firestore
        .collection('posts')
        .doc(postId)
        .collection('verification_requests')
        .where('requesterId', isEqualTo: user.uid)
        .get();

    if (snapshot.docs.isEmpty) return null;

    final doc = snapshot.docs.first;
    return VerificationRequest.fromMap(doc.data(), doc.id);
  }

  /// Accept or decline a request
  Future<void> updateRequestStatus(
    String postId,
    String requestId,
    String newStatus,
  ) async {
    await _firestore
        .collection('posts')
        .doc(postId)
        .collection('verification_requests')
        .doc(requestId)
        .update({
      'status': newStatus,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Listen for changes on requests user has submitted (for notification)
  Stream<QuerySnapshot> getMyRequestsStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Stream.empty();

    return _firestore
        .collectionGroup('verification_requests')
        .where('requesterId', isEqualTo: user.uid)
        .snapshots();
  }
}
