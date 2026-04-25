import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/post_model.dart';
import '../services/post_service.dart';
import '../services/storage_service.dart';
import '../services/location_service.dart';
import '../widgets/custom_text_field.dart';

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

  final _postService = PostService();
  final _imageService = ImageService();
  final _locationService = LocationService();

  File? _imageFile;
  double? _latitude;
  double? _longitude;
  DateTime _selectedDateTime = DateTime.now();
  bool _isLoading = false;
  bool _isFetchingLocation = false;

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

  /// Get GPS location
  Future<void> _fetchLocation() async {
    setState(() => _isFetchingLocation = true);
    try {
      final position = await _locationService.getCurrentLocation();
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Location: ${position.latitude.toStringAsFixed(6)}, ${position.longitude.toStringAsFixed(6)}',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to get location: $e'),
            backgroundColor: Colors.red[700],
          ),
        );
      }
    }
    if (mounted) setState(() => _isFetchingLocation = false);
  }

  /// Submit form
  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    // If Found type, location is required
    if (widget.type == 'found' && _latitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Location is required for Found items. Please get GPS location.'),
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
                      label: 'Contact (Phone/WA/IG/Email)',
                      prefixIcon: Icons.contact_phone_outlined,
                      hint: 'Optional',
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
                      label: 'Location Description',
                      prefixIcon: Icons.location_on_outlined,
                      hint: 'e.g. Near library building',
                    ),
                    const SizedBox(height: 14),

                    // GPS location
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _isFetchingLocation ? null : _fetchLocation,
                            icon: _isFetchingLocation
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.my_location),
                            label: Text(
                              _latitude != null
                                  ? 'GPS: ${_latitude!.toStringAsFixed(4)}, ${_longitude!.toStringAsFixed(4)}'
                                  : 'Get GPS Location${isFound ? ' *' : ''}',
                            ),
                          ),
                        ),
                        if (_latitude != null) ...[
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.clear, color: Colors.red),
                            onPressed: () {
                              setState(() {
                                _latitude = null;
                                _longitude = null;
                              });
                            },
                          ),
                        ],
                      ],
                    ),
                    if (isFound)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '* GPS location is required for Found items',
                          style: TextStyle(
                            color: Colors.orange[700],
                            fontSize: 12,
                          ),
                        ),
                      ),
                    const SizedBox(height: 28),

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
