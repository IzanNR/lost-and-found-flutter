import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/auth_service.dart';
import '../services/post_service.dart';
import '../services/notification_service.dart';
import '../models/post_model.dart';
import '../widgets/post_card.dart';
import '../widgets/loading_widget.dart';
import 'add_post_screen.dart';
import 'post_detail_screen.dart';
import 'login_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return const _HomeWithNav();
        } else {
          return const LoginScreen();
        }
      },
    );
  }
}

class _HomeWithNav extends StatefulWidget {
  const _HomeWithNav();

  @override
  State<_HomeWithNav> createState() => _HomeWithNavState();
}

class _HomeWithNavState extends State<_HomeWithNav> {
  int _currentIndex = 0;
  final _authService = AuthService();
  final _postService = PostService();
  final _searchController = TextEditingController();
  String _searchQuery = '';

  // Notification listeners
  StreamSubscription? _ownerRequestsSub;
  StreamSubscription? _myRequestsSub;
  final Set<String> _notifiedRequestIds = {};
  final Set<String> _notifiedStatusChanges = {};

  @override
  void initState() {
    super.initState();
    _setupNotificationListeners();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _ownerRequestsSub?.cancel();
    _myRequestsSub?.cancel();
    super.dispose();
  }

  /// Setup Firestore listeners for real-time notifications
  void _setupNotificationListeners() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // 1. Listen for NEW verification requests on MY posts (as owner)
    _ownerRequestsSub = FirebaseFirestore.instance
        .collectionGroup('verification_requests')
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .listen((snapshot) {
      for (final change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final data = change.doc.data();
          if (data == null) continue;

          final requestId = change.doc.id;
          if (_notifiedRequestIds.contains(requestId)) continue;
          _notifiedRequestIds.add(requestId);

          // Skip historical spam: only notify if created in the last 2 minutes
          final createdAt = data['createdAt'] as Timestamp?;
          if (createdAt != null) {
            final diff = DateTime.now().difference(createdAt.toDate());
            if (diff.inMinutes > 2) continue; 
          }

          final postRef = change.doc.reference.parent.parent;
          if (postRef == null) continue;
          
          // Don't notify myself
          if (data['requesterId'] == user.uid) continue;

          // Non-blocking fetch for post info
          postRef.get().then((postDoc) {
            if (!postDoc.exists) return;
            final postData = postDoc.data() as Map<String, dynamic>?;
            if (postData == null || postData['userId'] != user.uid) return;

            NotificationService.createNotification(
              id: requestId.hashCode,
              title: '📩 New Verification Request',
              body: '${data['requesterEmail']} requested access to "${postData['item']}"',
              payload: {
                'route': 'verification_requests',
                'postId': postRef.id,
                'postItem': postData['item'].toString(),
              },
            );
          });
        }
      }
    });

    // 2. Listen for status changes on requests I SUBMITTED
    _myRequestsSub = FirebaseFirestore.instance
        .collectionGroup('verification_requests')
        .where('requesterId', isEqualTo: user.uid)
        .snapshots()
        .listen((snapshot) {
      for (final change in snapshot.docChanges) {
        // We notify on both added (if it was accepted/declined while app was closed) and modified
        if (change.type == DocumentChangeType.added || change.type == DocumentChangeType.modified) {
          final data = change.doc.data();
          if (data == null) continue;

          final requestId = change.doc.id;
          final status = data['status'] as String?;
          final key = '${requestId}_$status';

          if (status == 'pending') continue; // Don't notify for pending
          if (_notifiedStatusChanges.contains(key)) continue;
          _notifiedStatusChanges.add(key);

          // Skip historical spam: only notify if updated in the last 2 minutes
          final updatedAt = data['updatedAt'] as Timestamp?;
          if (updatedAt != null) {
            final diff = DateTime.now().difference(updatedAt.toDate());
            if (diff.inMinutes > 2) continue;
          }

          final postRef = change.doc.reference.parent.parent;
          
          postRef?.get().then((postDoc) {
            String itemName = 'an item';
            if (postDoc.exists) {
              itemName = (postDoc.data() as Map<String, dynamic>?)?['item'] ?? itemName;
            }

            final isAccepted = status == 'accepted';
            NotificationService.createNotification(
              id: requestId.hashCode + 1,
              title: isAccepted
                  ? '✅ Verification Accepted!'
                  : '❌ Verification Declined',
              body: isAccepted
                  ? 'Your request for "$itemName" was accepted. You can now see the contact info!'
                  : 'Your request for "$itemName" was declined.',
              payload: {
                'route': 'post_detail',
                'postId': postRef.id,
              },
            );
          });
        }
      }
    });
  }

  void _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      _ownerRequestsSub?.cancel();
      _myRequestsSub?.cancel();
      await _authService.signOut();
      if (!mounted) return;
      Navigator.pushReplacementNamed(context, 'login');
    }
  }

  void _navigateToAddPost() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddPostScreen(
          type: _currentIndex == 0 ? 'lost' : 'found',
        ),
      ),
    );
  }

  void _navigateToDetail(PostModel post) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PostDetailScreen(post: post),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final type = _currentIndex == 0 ? 'lost' : 'found';

    return Scaffold(
      appBar: AppBar(
        title: Text(_currentIndex == 0 ? 'Lost Items' : 'Found Items'),
        centerTitle: true,
        actions: [
          if (user != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Center(
                child: Text(
                  user.email ?? '',
                  style: const TextStyle(fontSize: 11),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: _logout,
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search posts...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              onChanged: (value) {
                setState(() => _searchQuery = value);
              },
            ),
          ),
          // Post list
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _postService.getPostsByType(type),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LoadingWidget(message: 'Loading posts...');
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Error: ${snapshot.error}',
                      style: const TextStyle(color: Colors.red),
                    ),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return _buildEmptyState();
                }

                List<PostModel> posts = snapshot.data!.docs.map((doc) {
                  return PostModel.fromMap(
                    doc.data() as Map<String, dynamic>,
                    doc.id,
                  );
                }).toList();

                if (_searchQuery.isNotEmpty) {
                  posts = posts
                      .where((post) => post.matchesSearch(_searchQuery))
                      .toList();
                }

                if (posts.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.search_off,
                            size: 64, color: Colors.grey[400]),
                        const SizedBox(height: 12),
                        Text(
                          'No results found for "$_searchQuery"',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.only(top: 4, bottom: 80),
                  itemCount: posts.length,
                  itemBuilder: (context, index) {
                    return PostCard(
                      post: posts[index],
                      onTap: () => _navigateToDetail(posts[index]),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _navigateToAddPost,
        icon: const Icon(Icons.add),
        label: const Text('Add Post'),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() {
          _currentIndex = index;
          _searchController.clear();
          _searchQuery = '';
        }),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.search),
            label: 'Lost',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.inventory_2_outlined),
            label: 'Found',
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    final isLost = _currentIndex == 0;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            isLost ? Icons.search_off : Icons.inventory_2_outlined,
            size: 80,
            color: Colors.grey[300],
          ),
          const SizedBox(height: 16),
          Text(
            isLost ? 'No lost items reported' : 'No found items reported',
            style: TextStyle(
              color: Colors.grey[500],
              fontSize: 18,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap the + button to add a post',
            style: TextStyle(
              color: Colors.grey[400],
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
