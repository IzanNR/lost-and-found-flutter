import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/post_model.dart';

/// PostService menggunakan dual-write pattern:
/// - Subcollection: users/{userId}/posts/{postId} → untuk data ownership sesuai modul
/// - Root collection: posts/{postId} → untuk query global Lost/Found tanpa collectionGroup
///
/// Alasan: Firestore subcollection tidak bisa di-query lintas parent document.
/// Untuk menampilkan semua post "lost" atau "found" dari semua user di tab Home,
/// kita perlu root collection. Subcollection tetap dipertahankan sebagai sumber truth
/// per-user sesuai konsep modul (users/{userId}/posts/{postId}).
class PostService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Get current user's UID
  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  // === CRUD Operations ===

  /// Create a new post (dual-write: subcollection + root collection)
  Future<void> addPost(PostModel post) async {
    // Write to subcollection: users/{userId}/posts/{postId}
    final docRef = await _firestore
        .collection('users')
        .doc(_uid)
        .collection('posts')
        .add(post.toMap());

    // Also write to root collection: posts/{postId} (same doc ID)
    await _firestore.collection('posts').doc(docRef.id).set(post.toMap());
  }

  /// Get all posts by type (lost/found) from root collection
  /// Used for the global Lost/Found tabs
  Stream<QuerySnapshot> getPostsByType(String type) {
    return _firestore
        .collection('posts')
        .where('type', isEqualTo: type)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Get posts by the current user from subcollection
  Stream<QuerySnapshot> getMyPosts() {
    return _firestore
        .collection('users')
        .doc(_uid)
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Get a single post by ID from root collection
  Future<DocumentSnapshot> getPostById(String postId) {
    return _firestore.collection('posts').doc(postId).get();
  }

  /// Update a post (dual-write: subcollection + root collection)
  Future<void> updatePost(String postId, PostModel post) async {
    // Update subcollection
    await _firestore
        .collection('users')
        .doc(post.userId)
        .collection('posts')
        .doc(postId)
        .update(post.toUpdateMap());

    // Update root collection
    await _firestore
        .collection('posts')
        .doc(postId)
        .update(post.toUpdateMap());
  }

  /// Update only the status of a post
  Future<void> updatePostStatus(String postId, String userId, String status) async {
    final updateData = {
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    };

    // Update subcollection
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('posts')
        .doc(postId)
        .update(updateData);

    // Update root collection
    await _firestore.collection('posts').doc(postId).update(updateData);
  }

  /// Delete a post (from both subcollection and root collection)
  Future<void> deletePost(String postId, String userId) async {
    // Delete from subcollection
    await _firestore
        .collection('users')
        .doc(userId)
        .collection('posts')
        .doc(postId)
        .delete();

    // Delete from root collection
    await _firestore.collection('posts').doc(postId).delete();
  }
}
