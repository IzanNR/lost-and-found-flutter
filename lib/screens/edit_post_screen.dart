import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../models/post_model.dart';
import '../services/post_service.dart';
import '../services/storage_service.dart';
import '../services/location_service.dart';
import '../widgets/custom_text_field.dart';

class EditPostScreen extends StatefulWidget {
  final PostModel post;

  const EditPostScreen({super.key, required this.post});

  @override
  State<EditPostScreen> createState() => _EditPostScreenState();
}

class _EditPostScreenState extends State<EditPostScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _itemController;
  late final TextEditingController _notesController;
  late final TextEditingController _nameController;
  late final TextEditingController _socialController;
  late final TextEditingController _locationDescController;
  late final TextEditingController _dateTimeController;

  final _postService = PostService();
  final _imageService = ImageService();
  final _locationService = LocationService();

  File? _imageFile;
  String? _existingImagePath;
  double? _latitude;
  double? _longitude;
  late DateTime _selectedDateTime;
  bool _isLoading = false;
  bool _isFetchingLocation = false;
  bool _removeImage = false;

  @override
  void initState() {
    super.initState();
    final p = widget.post;
    _itemController = TextEditingController(text: p.item);
    _notesController = TextEditingController(text: p.notes);
    _nameController = TextEditingController(text: p.name);
    _socialController = TextEditingController(text: p.social ?? '');
    _locationDescController =
        TextEditingController(text: p.locationDescription ?? '');
    _selectedDateTime = p.dateTime;
    _dateTimeController = TextEditingController(
      text: DateFormat('dd/MM/yyyy HH:mm').format(_selectedDateTime),
    );
    _existingImagePath = p.imagePath;
    _latitude = p.latitude;
    _longitude = p.longitude;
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

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 80,
    );
    if (picked != null) {
      setState(() {
        _imageFile = File(picked.path);
        _removeImage = false;
      });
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
            if (_imageFile != null || (_existingImagePath != null && !_removeImage))
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('Remove Image',
                    style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  setState(() {
                    _imageFile = null;
                    _removeImage = true;
                  });
                },
              ),
          ],
        ),
      ),
    );
  }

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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    // If Found type, location is required
    if (widget.post.type == 'found' && _latitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Location is required for Found items.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // Handle image changes
      String? imagePath = _existingImagePath;

      if (_removeImage && _existingImagePath != null) {
        await _imageService.deleteImage(_existingImagePath!);
        imagePath = null;
      }

      if (_imageFile != null) {
        // Delete old image if exists
        if (_existingImagePath != null) {
          await _imageService.deleteImage(_existingImagePath!);
        }
        imagePath = await _imageService.saveImageLocally(_imageFile!);
      }

      final updatedPost = PostModel(
        id: widget.post.id,
        item: _itemController.text.trim(),
        notes: _notesController.text.trim(),
        imagePath: imagePath,
        latitude: _latitude,
        longitude: _longitude,
        locationDescription: _locationDescController.text.trim().isEmpty
            ? null
            : _locationDescController.text.trim(),
        dateTime: _selectedDateTime,
        status: widget.post.status,
        name: _nameController.text.trim(),
        social: _socialController.text.trim().isEmpty
            ? null
            : _socialController.text.trim(),
        type: widget.post.type,
        userId: widget.post.userId,
      );

      await _postService.updatePost(widget.post.id!, updatedPost);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Post updated successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true); // Return true to signal update
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update post: $e'),
            backgroundColor: Colors.red[700],
          ),
        );
      }
    }

    if (mounted) setState(() => _isLoading = false);
  }

  /// Check if existing image file exists on disk
  bool get _hasExistingImage {
    if (_existingImagePath == null || _removeImage) return false;
    return File(_existingImagePath!).existsSync();
  }

  @override
  Widget build(BuildContext context) {
    final isFound = widget.post.type == 'found';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Post'),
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
                            : _hasExistingImage
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: Image.file(
                                      File(_existingImagePath!),
                                      fit: BoxFit.cover,
                                      width: double.infinity,
                                      errorBuilder: (_, __, ___) =>
                                          _imagePlaceholder(),
                                    ),
                                  )
                                : _imagePlaceholder(),
                      ),
                    ),
                    const SizedBox(height: 20),

                    CustomTextField(
                      controller: _itemController,
                      label: 'Item Name *',
                      prefixIcon: Icons.inventory_2_outlined,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Item name is required'
                          : null,
                    ),
                    const SizedBox(height: 14),

                    CustomTextField(
                      controller: _notesController,
                      label: 'Notes / Description *',
                      prefixIcon: Icons.notes,
                      maxLines: 3,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Notes are required'
                          : null,
                    ),
                    const SizedBox(height: 14),

                    CustomTextField(
                      controller: _nameController,
                      label: 'Your Name *',
                      prefixIcon: Icons.person_outline,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Name is required'
                          : null,
                    ),
                    const SizedBox(height: 14),

                    CustomTextField(
                      controller: _socialController,
                      label: 'Contact (Phone/WA/IG/Email)',
                      prefixIcon: Icons.contact_phone_outlined,
                      hint: 'Optional',
                    ),
                    const SizedBox(height: 14),

                    CustomTextField(
                      controller: _dateTimeController,
                      label: 'Date & Time',
                      prefixIcon: Icons.calendar_today,
                      readOnly: true,
                      onTap: _pickDateTime,
                    ),
                    const SizedBox(height: 14),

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
                            onPressed:
                                _isFetchingLocation ? null : _fetchLocation,
                            icon: _isFetchingLocation
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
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

                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        onPressed: _submit,
                        child: const Text(
                          'Update Post',
                          style: TextStyle(fontSize: 16),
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

  Widget _imagePlaceholder() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.add_a_photo, size: 48, color: Colors.grey[400]),
        const SizedBox(height: 8),
        Text(
          'Tap to change photo',
          style: TextStyle(color: Colors.grey[500]),
        ),
      ],
    );
  }
}
