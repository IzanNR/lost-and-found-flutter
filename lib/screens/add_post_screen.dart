import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:latlong2/latlong.dart';
import '../models/post_model.dart';
import '../services/post_service.dart';
import '../services/storage_service.dart';

import '../widgets/custom_text_field.dart';
import 'map_picker_screen.dart';

class AddPostScreen extends StatefulWidget {
  final String type; // 'lost' or 'found'

  const AddPostScreen({super.key, required this.type});

  @override
  State<AddPostScreen> createState() => _AddPostScreenState();
}

class _AddPostScreenState extends State<AddPostScreen> {
  final _formKey = GlobalKey<FormState>();
  final _itemController = TextEditingController();
  final _notesController = TextEditingController();
  final _nameController = TextEditingController();
  final _socialController = TextEditingController();
  final _locationDescController = TextEditingController();
  final _dateTimeController = TextEditingController();
  final _verificationQuestionController = TextEditingController();

  final _postService = PostService();
  final _imageService = ImageService();


  File? _imageFile;
  double? _latitude;
  double? _longitude;
  DateTime _selectedDateTime = DateTime.now();
  bool _isLoading = false;
  bool _useVerification = false;

  @override
  void initState() {
    super.initState();
    _dateTimeController.text =
        DateFormat('dd/MM/yyyy HH:mm').format(_selectedDateTime);
  }

  @override
  void dispose() {
    _itemController.dispose();
    _notesController.dispose();
    _nameController.dispose();
    _socialController.dispose();
    _locationDescController.dispose();
    _dateTimeController.dispose();
    _verificationQuestionController.dispose();
    super.dispose();
  }

  /// Pick image from camera or gallery
  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 80,
    );
    if (picked != null) {
      setState(() => _imageFile = File(picked.path));
    }
  }

  void _showImagePicker() {
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Take Photo'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
            if (_imageFile != null)
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Remove Image',
                    style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _imageFile = null);
                },
              ),
          ],
        ),
      ),
    );
  }

  /// Pick date and time
  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (time == null) return;

    setState(() {
      _selectedDateTime = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      _dateTimeController.text =
          DateFormat('dd/MM/yyyy HH:mm').format(_selectedDateTime);
    });
  }

  /// Open interactive map picker
  Future<void> _openMapPicker() async {
    final result = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (context) => MapPickerScreen(
          initialLatitude: _latitude,
          initialLongitude: _longitude,
        ),
      ),
    );

    if (result != null) {
      setState(() {
        _latitude = result.latitude;
        _longitude = result.longitude;
      });
    }
  }

  /// Submit form
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    // If Found type, location is required
    if (widget.type == 'found' && _latitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Location is required for Found items. Please pick a location on the map.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // If using verification, question is required
    if (_useVerification && _verificationQuestionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a verification question.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Save image locally if exists
      String? imagePath;
      if (_imageFile != null) {
        imagePath = await _imageService.saveImageLocally(_imageFile!);
      }

      final uid = FirebaseAuth.instance.currentUser!.uid;

      final post = PostModel(
        item: _itemController.text.trim(),
        notes: _notesController.text.trim(),
        imagePath: imagePath,
        latitude: _latitude,
        longitude: _longitude,
        locationDescription: _locationDescController.text.trim().isEmpty
            ? null
            : _locationDescController.text.trim(),
        dateTime: _selectedDateTime,
        status: 'Not Returned',
        name: _nameController.text.trim(),
        social: _socialController.text.trim().isEmpty
            ? null
            : _socialController.text.trim(),
        type: widget.type,
        userId: uid,
        useVerification: _useVerification,
        verificationQuestion: _useVerification
            ? _verificationQuestionController.text.trim()
            : null,
      );

      await _postService.addPost(post);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Post created successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create post: $e'),
            backgroundColor: Colors.red[700],
          ),
        );
      }
    }

    if (mounted) setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final isFound = widget.type == 'found';
    final typeLabel = isFound ? 'Found' : 'Lost';

    return Scaffold(
      appBar: AppBar(
        title: Text('Report $typeLabel Item'),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Image picker
                    GestureDetector(
                      onTap: _showImagePicker,
                      child: Container(
                        height: 200,
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: _imageFile != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.file(
                                  _imageFile!,
                                  fit: BoxFit.cover,
                                  width: double.infinity,
                                ),
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_a_photo,
                                      size: 48, color: Colors.grey[400]),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Tap to add photo (optional)',
                                    style: TextStyle(color: Colors.grey[500]),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Item name
                    CustomTextField(
                      controller: _itemController,
                      label: 'Item Name *',
                      prefixIcon: Icons.inventory_2_outlined,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Item name is required' : null,
                    ),
                    const SizedBox(height: 14),

                    // Notes
                    CustomTextField(
                      controller: _notesController,
                      label: 'Notes / Description *',
                      prefixIcon: Icons.notes,
                      maxLines: 3,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Notes are required' : null,
                    ),
                    const SizedBox(height: 14),

                    // Reporter name
                    CustomTextField(
                      controller: _nameController,
                      label: 'Your Name *',
                      prefixIcon: Icons.person_outline,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Name is required' : null,
                    ),
                    const SizedBox(height: 14),

                    // Social / contact
                    CustomTextField(
                      controller: _socialController,
                      label: 'Contact (Phone/WA/IG/Email) *',
                      prefixIcon: Icons.contact_phone_outlined,
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Contact info is required' : null,
                    ),
                    const SizedBox(height: 14),

                    // Date & Time
                    CustomTextField(
                      controller: _dateTimeController,
                      label: 'Date & Time',
                      prefixIcon: Icons.calendar_today,
                      readOnly: true,
                      onTap: _pickDateTime,
                    ),
                    const SizedBox(height: 14),

                    // Location description
                    CustomTextField(
                      controller: _locationDescController,
                      label: 'Location Description *',
                      prefixIcon: Icons.location_on_outlined,
                      hint: 'e.g. Near library building',
                      validator: (v) =>
                          (v == null || v.trim().isEmpty) ? 'Location description is required' : null,
                    ),
                    const SizedBox(height: 14),

                    // Map picker button
                    OutlinedButton.icon(
                      onPressed: _openMapPicker,
                      icon: const Icon(Icons.map),
                      label: Text(
                        _latitude != null
                            ? 'Location: ${_latitude!.toStringAsFixed(4)}, ${_longitude!.toStringAsFixed(4)}'
                            : 'Pick Location on Map${isFound ? ' *' : ''}',
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                    if (_latitude != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () {
                            setState(() {
                              _latitude = null;
                              _longitude = null;
                            });
                          },
                          child: const Text('Clear location',
                              style: TextStyle(color: Colors.red)),
                        ),
                      ),
                    if (isFound && _latitude == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '* Location is required for Found items',
                          style: TextStyle(
                            color: Colors.orange[700],
                            fontSize: 12,
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),

                    // === Verification Toggle ===
                    const Divider(),
                    SwitchListTile(
                      title: const Text('Use Contact Verification'),
                      subtitle: const Text(
                        'Protect your contact. Others must answer a question before seeing it.',
                        style: TextStyle(fontSize: 12),
                      ),
                      value: _useVerification,
                      onChanged: (val) =>
                          setState(() => _useVerification = val),
                      contentPadding: EdgeInsets.zero,
                    ),
                    if (_useVerification) ...[
                      const SizedBox(height: 8),
                      CustomTextField(
                        controller: _verificationQuestionController,
                        label: 'Verification Question *',
                        prefixIcon: Icons.help_outline,
                        hint: 'e.g. What name is on the ID card in the wallet?',
                        maxLines: 2,
                        validator: (v) {
                          if (_useVerification &&
                              (v == null || v.trim().isEmpty)) {
                            return 'Verification question is required';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Your contact info will be hidden until the viewer answers correctly and you approve.',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 11,
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),

                    // Submit button
                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        onPressed: _submit,
                        child: Text(
                          'Submit $typeLabel Report',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
    );
  }
}
