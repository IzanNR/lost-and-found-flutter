import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../models/post_model.dart';
import '../services/post_service.dart';
import '../services/storage_service.dart';
import '../services/verification_service.dart';
import '../services/notification_service.dart';
import 'edit_post_screen.dart';
import 'verification_requests_screen.dart';

class PostDetailScreen extends StatefulWidget {
  final PostModel post;

  const PostDetailScreen({super.key, required this.post});

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  final _postService = PostService();
  final _imageService = ImageService();
  final _verificationService = VerificationService();
  late PostModel _post;

  // Verification state
  VerificationRequest? _myVerification;
  bool _loadingVerification = true;

  @override
  void initState() {
    super.initState();
    _post = widget.post;
    _loadMyVerification();
  }

  bool get _isOwner =>
      FirebaseAuth.instance.currentUser?.uid == _post.userId;



  Future<void> _loadMyVerification() async {
    if (_post.useVerification && !_isOwner && _post.id != null) {
      final req = await _verificationService.getMyRequest(_post.id!);
      if (mounted) {
        setState(() {
          _myVerification = req;
          _loadingVerification = false;
        });
      }
    } else {
      setState(() => _loadingVerification = false);
    }
  }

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
        content: Text('Change status to "$newStatus"?'),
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
          useVerification: _post.useVerification,
          verificationQuestion: _post.verificationQuestion,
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

  /// Show verification question dialog and submit answer
  void _showVerificationDialog({String? initialAnswer, bool isEdit = false}) {
    final answerController = TextEditingController(text: initialAnswer);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isEdit ? 'Edit Verification' : 'Contact Verification'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'The owner has set a verification question:',
              style: TextStyle(fontSize: 13, color: Colors.grey[600]),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.indigo.withAlpha(15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.indigo.withAlpha(40)),
              ),
              child: Text(
                _post.verificationQuestion ?? '',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: answerController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Your Answer',
                hintText: 'Type your answer here...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (answerController.text.trim().isEmpty) return;
              Navigator.pop(context);
              await _submitVerification(answerController.text.trim(), isEdit: isEdit);
            },
            child: Text(isEdit ? 'Save Changes' : 'Submit'),
          ),
        ],
      ),
    );
  }

  Future<void> _cancelMyRequest() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Request'),
        content: const Text('Are you sure you want to cancel your verification request?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancel Request'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _verificationService.cancelRequest(_post.id!, _myVerification!.id!);
      await _loadMyVerification();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Verification request cancelled.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to cancel: $e'), backgroundColor: Colors.red[700]),
        );
      }
    }
  }

  Future<void> _submitVerification(String answer, {bool isEdit = false}) async {
    try {
      await _verificationService.submitRequest(_post.id!, answer, isEdit: isEdit);

      // Send notification to post owner (via Firestore listener on their side)
      // We trigger a local notification for confirmation
      await NotificationService.createNotification(
        id: DateTime.now().millisecondsSinceEpoch.remainder(100000),
        title: isEdit ? 'Verification Updated' : 'Verification Submitted',
        body: 'Your verification answer for "${_post.item}" has been ${isEdit ? 'updated' : 'sent'}. '
            'Waiting for the owner to review.',
      );

      await _loadMyVerification();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Verification request sent! Waiting for approval.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$e'),
            backgroundColor: Colors.red[700],
          ),
        );
      }
    }
  }

  /// Owner views verification requests
  void _openVerificationRequests() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VerificationRequestsScreen(
          postId: _post.id!,
          postItem: _post.item,
        ),
      ),
    );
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

  /// Build mini map showing the location
  Widget _buildMiniMap() {
    if (_post.latitude == null || _post.longitude == null || 
        !_post.latitude!.isFinite || !_post.longitude!.isFinite) {
      return const SizedBox.shrink();
    }

    final loc = LatLng(_post.latitude!, _post.longitude!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Text(
          'Location on Map',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
            color: Colors.grey[700],
          ),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 180,
            child: FlutterMap(
              options: MapOptions(
                initialCenter: loc,
                initialZoom: 16.0,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.none,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
                  subdomains: const ['a', 'b', 'c', 'd'],
                  userAgentPackageName:
                      'com.example.lost_and_found_flutter',
                  tileProvider: NetworkTileProvider(
                    headers: {
                      'User-Agent': 'lost_and_found_flutter/1.0 (Flutter; Android)',
                    },
                  ),
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: loc,
                      width: 40,
                      height: 40,
                      child: const Icon(
                        Icons.location_pin,
                        color: Colors.red,
                        size: 40,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${_post.latitude!.toStringAsFixed(6)}, ${_post.longitude!.toStringAsFixed(6)}',
          style: TextStyle(fontSize: 12, color: Colors.grey[500]),
        ),
      ],
    );
  }

  /// Build contact / verification section
  Widget _buildContactSection() {
    // Owner always sees their own contact + verification requests link
    if (_isOwner) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_post.social != null && _post.social!.isNotEmpty)
            _detailRow(Icons.contact_phone_outlined, 'Contact', _post.social!),
          if (_post.useVerification)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(
                onPressed: _openVerificationRequests,
                icon: const Icon(Icons.verified_user),
                label: const Text('View Verification Requests'),
              ),
            ),
        ],
      );
    }

    // Non-owner: check verification
    if (!_post.useVerification) {
      // No verification needed - show contact directly
      if (_post.social != null && _post.social!.isNotEmpty) {
        return _detailRow(Icons.contact_phone_outlined, 'Contact', _post.social!);
      }
      return const SizedBox.shrink();
    }

    // Verification required
    if (_loadingVerification) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(),
      );
    }

    if (_myVerification == null) {
      // No request yet - show Contact button
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.amber.withAlpha(25),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.withAlpha(60)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.lock, size: 18, color: Colors.amber),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Contact is protected. Answer a verification question to request access.',
                      style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _showVerificationDialog,
                icon: const Icon(Icons.contact_phone),
                label: const Text('Request Contact'),
              ),
            ),
          ],
        ),
      );
    }

    // Request exists - show status
    if (_myVerification!.status == 'pending') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.orange.withAlpha(20),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.hourglass_empty, color: Colors.orange, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Your verification request is pending. Waiting for the owner to review.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _cancelMyRequest,
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.red,
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Cancel Request'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: () => _showVerificationDialog(
                      initialAnswer: _myVerification!.answer,
                      isEdit: true,
                    ),
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    child: const Text('Edit Answer'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (_myVerification!.status == 'declined') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.red.withAlpha(20),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.cancel, color: Colors.red, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Your verification request was declined.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _showVerificationDialog(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try Again'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Accepted - show contact!
    if (_post.social != null && _post.social!.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.green.withAlpha(20),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green, size: 20),
                SizedBox(width: 8),
                Text(
                  'Verified! Contact info unlocked.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _detailRow(Icons.contact_phone_outlined, 'Contact', _post.social!),
        ],
      );
    }

    return const SizedBox.shrink();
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

                  // Verification badge
                  if (_post.useVerification) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.indigo.withAlpha(20),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.verified_user,
                              size: 14, color: Colors.indigo),
                          SizedBox(width: 4),
                          Text(
                            'Verification Required',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.indigo,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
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

                  // Contact section (with verification logic)
                  _buildContactSection(),

                  _detailRow(Icons.calendar_today, 'Date/Time',
                      _formatDateTime(_post.dateTime)),

                  // Location
                  if (_post.locationDescription != null &&
                      _post.locationDescription!.isNotEmpty)
                    _detailRow(Icons.location_on_outlined, 'Location',
                        _post.locationDescription!),

                  // Inline map
                  _buildMiniMap(),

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
