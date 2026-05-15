import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

import '../models/flood_report.dart';
import '../services/flood_report_service.dart';
import '../services/location_service.dart';

class SubmitFloodReportScreen extends StatefulWidget {
  const SubmitFloodReportScreen({super.key});

  @override
  State<SubmitFloodReportScreen> createState() =>
      _SubmitFloodReportScreenState();
}

class _SubmitFloodReportScreenState extends State<SubmitFloodReportScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController descriptionController = TextEditingController();

  final FloodReportService reportService = FloodReportService();
  final LocationService locationService = LocationService();
  final ImagePicker imagePicker = ImagePicker();

  String selectedSeverity = 'Moderate';

  bool isLoadingLocation = true;
  bool isSubmitting = false;

  Position? currentPosition;
  String? detectedLocationName;

  File? selectedImageFile;

  final DateTime displayDateTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    loadCurrentLocation();
  }

  Future<void> loadCurrentLocation() async {
    setState(() {
      isLoadingLocation = true;
    });

    try {
      final position = await locationService.getCurrentLocation();

      final locationName = await locationService.getLocationName(
        latitude: position.latitude,
        longitude: position.longitude,
      );

      if (!mounted) return;

      setState(() {
        currentPosition = position;
        detectedLocationName = locationName;
        isLoadingLocation = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoadingLocation = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Location error: $e'),
        ),
      );
    }
  }

  Future<void> pickImageFromGallery() async {
    final XFile? pickedImage = await imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
    );

    if (pickedImage == null) return;

    setState(() {
      selectedImageFile = File(pickedImage.path);
    });
  }

  Future<void> captureImageFromCamera() async {
    final XFile? capturedImage = await imagePicker.pickImage(
      source: ImageSource.camera,
      imageQuality: 75,
    );

    if (capturedImage == null) return;

    setState(() {
      selectedImageFile = File(capturedImage.path);
    });
  }

  Future<void> submitReport() async {
    if (!_formKey.currentState!.validate()) return;

    if (currentPosition == null || detectedLocationName == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enable GPS and load your location first.'),
        ),
      );
      return;
    }

    setState(() {
      isSubmitting = true;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        throw Exception('User not logged in');
      }

      String? imageUrl;

      if (selectedImageFile != null) {
        imageUrl = await reportService.uploadReportImage(
          imageFile: selectedImageFile!,
          userId: user.uid,
        );
      }

      final report = FloodReport(
        userId: user.uid,
        locationName: detectedLocationName!,
        description: descriptionController.text.trim(),
        severity: selectedSeverity,
        imageUrl: imageUrl,
        latitude: currentPosition!.latitude,
        longitude: currentPosition!.longitude,
      );

      await reportService.submitFloodReport(report);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Flood report submitted successfully'),
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Submit failed: $e'),
        ),
      );
    }

    if (!mounted) return;

    setState(() {
      isSubmitting = false;
    });
  }

  String formatDisplayDateTime(DateTime dateTime) {
    return '${dateTime.day}/${dateTime.month}/${dateTime.year} '
        '${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool canSubmit =
        !isSubmitting && !isLoadingLocation && currentPosition != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Submit Flood Report'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              const Text(
                'Location',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: isLoadingLocation
                    ? const Row(
                        children: [
                          SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text('Getting current location...'),
                          ),
                        ],
                      )
                    : currentPosition == null
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Unable to get location. Please enable GPS permission.',
                              ),
                              const SizedBox(height: 10),
                              ElevatedButton.icon(
                                onPressed: loadCurrentLocation,
                                icon: const Icon(Icons.my_location),
                                label: const Text('Retry Location'),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                detectedLocationName ?? 'Unknown location',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Latitude: ${currentPosition!.latitude.toStringAsFixed(6)}',
                              ),
                              Text(
                                'Longitude: ${currentPosition!.longitude.toStringAsFixed(6)}',
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed: loadCurrentLocation,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Refresh Location'),
                              ),
                            ],
                          ),
              ),

              const SizedBox(height: 20),

              const Text(
                'Date & Time',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${formatDisplayDateTime(displayDateTime)}\nGenerated automatically by system',
                ),
              ),

              const SizedBox(height: 20),

              DropdownButtonFormField<String>(
                value: selectedSeverity,
                decoration: const InputDecoration(
                  labelText: 'Severity',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'Low',
                    child: Text('Low'),
                  ),
                  DropdownMenuItem(
                    value: 'Moderate',
                    child: Text('Moderate'),
                  ),
                  DropdownMenuItem(
                    value: 'High',
                    child: Text('High'),
                  ),
                ],
                onChanged: (value) {
                  setState(() {
                    selectedSeverity = value!;
                  });
                },
              ),

              const SizedBox(height: 20),

              TextFormField(
                controller: descriptionController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'Describe the flood condition...',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter description';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 20),

              const Text(
                'Flood Image',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              if (selectedImageFile != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(
                    selectedImageFile!,
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                )
              else
                Container(
                  height: 140,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text('No image selected'),
                ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isSubmitting ? null : pickImageFromGallery,
                      icon: const Icon(Icons.photo),
                      label: const Text('Gallery'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isSubmitting ? null : captureImageFromCamera,
                      icon: const Icon(Icons.camera_alt),
                      label: const Text('Camera'),
                    ),
                  ),
                ],
              ),

              if (selectedImageFile != null)
                TextButton.icon(
                  onPressed: isSubmitting
                      ? null
                      : () {
                          setState(() {
                            selectedImageFile = null;
                          });
                        },
                  icon: const Icon(Icons.delete),
                  label: const Text('Remove Image'),
                ),

              const SizedBox(height: 30),

              ElevatedButton(
                onPressed: canSubmit ? submitReport : null,
                child: isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Submit Report'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}