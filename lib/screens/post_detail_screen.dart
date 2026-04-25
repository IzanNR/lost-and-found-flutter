import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/post_model.dart';
import '../services/post_service.dart';
import '../services/storage_service.dart';
import 'edit_post_screen.dart';

class PostDetailScreen extends StatefulWidget {
  final PostModel post;

  const PostDetailScreen({super.key, required this.post});

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  final _postService = PostService();
  final _imageService = ImageService();
  late PostModel _post;

  @override
  void initState() {
    super.initState();
    _post = widget.post;
  }

  bool get _isOwner =>
      FirebaseAuth.instance.currentUser?.uid == _post.userId;

  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return '-';
    return DateFormat('dd/MM/yyyy HH:mm').format(timestamp.toDate());
  }

  String _formatDateTime(DateTime dt) {
    return DateFormat('dd/MM/yyyy HH:mm').format(dt);
  }

  /// Toggle status
  void _toggleStatus() async {
    final newStatus =
        _post.status == 'Not Returned' ? 'Returned' : 'Not Returned';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Update Status'),
        content: Text(
          'Change status to "$newStatus"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _postService.updatePostStatus(
        _post.id!,
        _post.userId,
        newStatus,
      );
      setState(() {
        _post = PostModel(
          id: _post.id,
          item: _post.item,
          notes: _post.notes,
          imagePath: _post.imagePath,
          latitude: _post.latitude,
          longitude: _post.longitude,
          locationDescription: _post.locationDescription,
          dateTime: _post.dateTime,
          status: newStatus,
          name: _post.name,
          social: _post.social,
          type: _post.type,
          userId: _post.userId,
          createdAt: _post.createdAt,
          updatedAt: _post.updatedAt,
        );
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status updated to "$newStatus"'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update status: $e'),
            backgroundColor: Colors.red[700],
          ),
        );
      }
    }
  }

  /// Delete post
  void _deletePost() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Post'),
        content: const Text(
          'Are you sure you want to delete this post? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      // Delete local image file if exists
      if (_post.imagePath != null && _post.imagePath!.isNotEmpty) {
        await _imageService.deleteImage(_post.imagePath!);
      }

      await _postService.deletePost(_post.id!, _post.userId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Post deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete post: $e'),
            backgroundColor: Colors.red[700],
          ),
        );
      }
    }
  }

  /// Navigate to edit
  void _navigateToEdit() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => EditPostScreen(post: _post),
      ),
    );

    // Refresh post data if edited
    if (result == true && mounted) {
      try {
        final doc = await _postService.getPostById(_post.id!);
        if (doc.exists) {
          setState(() {
            _post = PostModel.fromMap(
              doc.data() as Map<String, dynamic>,
              doc.id,
            );
          });
        }
      } catch (_) {}
    }
  }

  /// Build image widget from local file path
  Widget _buildImage() {
    if (_post.imagePath != null && _post.imagePath!.isNotEmpty) {
      final file = File(_post.imagePath!);
      if (file.existsSync()) {
        return Image.file(
          file,
          height: 280,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _imageFallback(),
        );
      }
    }
    return _imageFallback();
  }

  Widget _imageFallback() {
    return Container(
      height: 160,
      color: Colors.grey[100],
      child: Center(
        child: Icon(
          _post.type == 'lost' ? Icons.search : Icons.inventory_2_outlined,
          size: 64,
          color: Colors.grey[300],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isReturned = _post.status == 'Returned';
    final typeLabel = _post.type == 'lost' ? 'Lost' : 'Found';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Post Detail'),
        centerTitle: true,
        actions: [
          if (_isOwner) ...[
            IconButton(
              icon: const Icon(Icons.edit),
              tooltip: 'Edit',
              onPressed: _navigateToEdit,
            ),
            IconButton(
              icon: const Icon(Icons.delete),
              tooltip: 'Delete',
              onPressed: _deletePost,
            ),
          ],
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Image
            _buildImage(),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Type badge + Status badge
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _post.type == 'lost'
                              ? Colors.red.withAlpha(25)
                              : Colors.blue.withAlpha(25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          typeLabel,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: _post.type == 'lost'
                                ? Colors.red[700]
                                : Colors.blue[700],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isReturned
                              ? Colors.green.withAlpha(25)
                              : Colors.orange.withAlpha(25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _post.status,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: isReturned
                                ? Colors.green[700]
                                : Colors.orange[800],
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (_isOwner)
                        OutlinedButton(
                          onPressed: _toggleStatus,
                          child: Text(
                            isReturned
                                ? 'Mark Not Returned'
                                : 'Mark Returned',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Item name
                  Text(
                    _post.item,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Notes
                  Text(
                    _post.notes,
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.grey[800],
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),

                  const Divider(),
                  const SizedBox(height: 8),

                  // Reporter info
                  _detailRow(Icons.person_outline, 'Reported by', _post.name),
                  if (_post.social != null && _post.social!.isNotEmpty)
                    _detailRow(
                        Icons.contact_phone_outlined, 'Contact', _post.social!),
                  _detailRow(Icons.calendar_today, 'Date/Time',
                      _formatDateTime(_post.dateTime)),

                  // Location
                  if (_post.locationDescription != null &&
                      _post.locationDescription!.isNotEmpty)
                    _detailRow(Icons.location_on_outlined, 'Location',
                        _post.locationDescription!),

                  if (_post.latitude != null && _post.longitude != null)
                    _detailRow(
                      Icons.my_location,
                      'GPS',
                      '${_post.latitude!.toStringAsFixed(6)}, ${_post.longitude!.toStringAsFixed(6)}',
                    ),

                  const SizedBox(height: 8),
                  const Divider(),
                  const SizedBox(height: 8),

                  // Timestamps
                  _detailRow(Icons.access_time, 'Created',
                      _formatTimestamp(_post.createdAt)),
                  _detailRow(Icons.update, 'Updated',
                      _formatTimestamp(_post.updatedAt)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: Colors.grey[600]),
          const SizedBox(width: 12),
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}
