import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/services/cloudinary_service.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/core/config/campus_config.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import '../repositories/housing_repository.dart';
import '../providers/housing_provider.dart';

class CreateListingScreen extends ConsumerStatefulWidget {
  const CreateListingScreen({super.key});

  @override
  ConsumerState<CreateListingScreen> createState() => _CreateListingScreenState();
}

class _CreateListingScreenState extends ConsumerState<CreateListingScreen> {
  final PageController _pageController = PageController();
  int _currentStep = 0;
  final int _totalSteps = 5;

  final _titleController = TextEditingController();
  final _rentController = TextEditingController();
  final _addressController = TextEditingController();
  final _descController = TextEditingController();
  final _rulesController = TextEditingController();

  final _formKey = GlobalKey<FormState>();

  String _category = 'single_room';
  String _rentPeriod = 'yearly';
  bool _noSuddenIncrement = false;
  double? _selectedLat;
  double? _selectedLng;
  String? _selectedZoneName;
  final List<String> _amenities = [];
  final List<XFile> _photos = [];
  XFile? _videoFile;
  bool _isUploadingVideo = false;

  final _picker = ImagePicker();

  final Map<String, Map<String, dynamic>> _categories = {
    'single_room': {'label': 'Single Room', 'icon': Icons.sensor_door_rounded},
    'self_contained': {'label': 'Self Contained', 'icon': Icons.weekend_rounded},
    'shared': {'label': 'Shared Room', 'icon': Icons.people_alt_rounded},
    'two_bedroom': {'label': '2 Bedroom', 'icon': Icons.bed_rounded},
    'three_bedroom': {'label': '3+ Bedroom', 'icon': Icons.house_rounded},
  };

  final List<Map<String, dynamic>> _availableAmenities = [
    {'id': 'Running Water', 'icon': Icons.water_drop_rounded},
    {'id': 'Electricity', 'icon': Icons.electric_bolt_rounded},
    {'id': 'Generator', 'icon': Icons.power_rounded},
    {'id': 'Security', 'icon': Icons.shield_rounded},
    {'id': 'Ensuite Bathroom', 'icon': Icons.bathtub_rounded},
    {'id': 'Furnished', 'icon': Icons.chair_rounded},
  ];

  @override
  void dispose() {
    _pageController.dispose();
    _titleController.dispose();
    _rentController.dispose();
    _addressController.dispose();
    _descController.dispose();
    _rulesController.dispose();
    super.dispose();
  }

  void _nextStep() {
    FocusScope.of(context).unfocus();
    if (_currentStep == 0 && _titleController.text.trim().isEmpty) {
      _showError('Please enter a title');
      return;
    }
    if (_currentStep == 1 && (_rentController.text.trim().isEmpty || _addressController.text.trim().isEmpty)) {
      _showError('Please enter rent amount and address');
      return;
    }
    if (_currentStep < _totalSteps - 1) {
      HapticFeedback.lightImpact();
      _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOutCubic);
    } else {
      _submit();
    }
  }

  void _prevStep() {
    FocusScope.of(context).unfocus();
    if (_currentStep > 0) {
      HapticFeedback.lightImpact();
      _pageController.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOutCubic);
    } else {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/housing');
      }
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.redAccent));
  }

  Future<void> _pickPhotos() async {
    final pickedFiles = await _picker.pickMultiImage(imageQuality: 80, maxWidth: 1600);
    if (pickedFiles.isNotEmpty) {
      setState(() => _photos.addAll(pickedFiles));
    }
  }

  Future<void> _pickVideo() async {
    try {
      final picked = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 3),
      );
      if (picked != null) {
        setState(() => _videoFile = picked);
      }
    } catch (e) {
      _showError('Failed to pick video: $e');
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_photos.length < 3) {
      _showError('Please upload at least 3 photos');
      return;
    }

    final cleanRent = _rentController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final rent = int.tryParse(cleanRent) ?? 0;
    if (rent <= 0) {
      _showError('Please enter a valid rent amount');
      return;
    }
    String? uploadedVideoUrl;

    if (_videoFile != null) {
      setState(() => _isUploadingVideo = true);
      try {
        // 1. Primary: Cloudinary (high-speed video CDN & adaptive streaming)
        uploadedVideoUrl = await CloudinaryService.uploadVideo(_videoFile!);
      } catch (cloudinaryError) {
        debugPrint('Cloudinary upload error: $cloudinaryError. Falling back to Supabase Storage...');
        try {
          // 2. Resilient Fallback: Supabase Storage
          final userId = ref.read(authUserProvider).value?.id;
          if (userId != null) {
            uploadedVideoUrl = await ref.read(housingRepositoryProvider).uploadVideo(userId, _videoFile!);
          }
        } catch (supabaseError) {
          _showError('Video upload failed: $cloudinaryError\nSupabase fallback error: $supabaseError');
          return;
        }
      } finally {
        if (mounted) setState(() => _isUploadingVideo = false);
      }
    }

    final activeCampus = ref.read(activeCampusProvider);
    ref.read(createListingControllerProvider.notifier).submitListing(
      title: _titleController.text.trim(),
      category: _category,
      rentAmount: rent,
      rentPeriod: _rentPeriod,
      address: _addressController.text.trim(),
      amenities: _amenities,
      noSuddenIncrement: _noSuddenIncrement,
      photos: _photos,
      videoUrl: uploadedVideoUrl,
      description: _descController.text.trim(),
      houseRules: _rulesController.text.trim(),
      latitude: _selectedLat,
      longitude: _selectedLng,
      campusId: activeCampus.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final createState = ref.watch(createListingControllerProvider);
    final isBusy = createState.isLoading || _isUploadingVideo;

    ref.listen<AsyncValue>(createListingControllerProvider, (previous, state) {
      if (!state.isLoading && state.hasError) {
        _showError(state.error.toString());
      } else if (previous?.isLoading == true && !state.isLoading && !state.hasError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle_rounded, color: Colors.white),
                SizedBox(width: 8),
                Text('Listing published successfully!', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ],
            ),
            backgroundColor: Colors.green.shade600,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
        context.go('/home');
      }
    });

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.canPop() ? context.pop() : context.go('/housing'),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            children: [
              // Progress Bar
              Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
              child: Row(
                children: List.generate(_totalSteps, (index) {
                  return Expanded(
                    child: Container(
                      margin: EdgeInsets.only(right: index == _totalSteps - 1 ? 0 : 8),
                      height: 4,
                      decoration: BoxDecoration(
                        color: index <= _currentStep ? plaza.accent : (isDark ? Colors.white12 : Colors.black12),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
            ),

            // Content
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (idx) => setState(() => _currentStep = idx),
                children: [
                  _buildStep1(theme, isDark),
                  _buildStep2(theme, isDark),
                  _buildStep3(theme, isDark),
                  _buildStep4(theme, isDark),
                  _buildStep5(theme, isDark),
                ],
              ),
            ),

            // Bottom Navigation Bar
            Container(
              padding: const EdgeInsets.all(24.0),
              decoration: BoxDecoration(
                color: plaza.bg,
                border: Border(top: BorderSide(color: isDark ? Colors.white10 : Colors.black12)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: isBusy ? null : _prevStep,
                    child: Text('Back', style: TextStyle(color: isDark ? Colors.white70 : Colors.black87, fontSize: 16, fontWeight: FontWeight.w600, decoration: TextDecoration.underline)),
                  ),
                  ElevatedButton(
                    onPressed: isBusy ? null : _nextStep,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: plaza.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: isBusy
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                              const SizedBox(width: 10),
                              Text(_isUploadingVideo ? 'Uploading Video...' : 'Publishing...', style: const TextStyle(fontWeight: FontWeight.bold)),
                            ],
                          )
                        : Text(_currentStep == _totalSteps - 1 ? 'Publish' : 'Next', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  // STEP 1: Basic Info
  Widget _buildStep1(ThemeData theme, bool isDark) {
    return _StepContainer(
      title: 'What kind of place are you listing?',
      subtitle: 'Choose a category that best describes your property.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          ..._categories.entries.map((e) {
            final isSelected = _category == e.key;
            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _category = e.key);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isSelected ? context.plaza.accent.withValues(alpha: 0.1) : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isSelected ? context.plaza.accent : (isDark ? Colors.white12 : Colors.black12), width: 2),
                ),
                child: Row(
                  children: [
                    Icon(e.value['icon'] as IconData, size: 28, color: isSelected ? context.plaza.accent : (isDark ? Colors.white70 : Colors.black87)),
                    const SizedBox(width: 16),
                    Text(e.value['label'] as String, style: TextStyle(fontSize: 18, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, color: isSelected ? context.plaza.accent : (isDark ? Colors.white : Colors.black))),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 32),
          const Text('Give your place a title', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          TextFormField(
            controller: _titleController,
            style: const TextStyle(fontSize: 18),
            decoration: InputDecoration(
              hintText: 'e.g. Spacious Self Contain near Main Gate',
              filled: true,
              fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.all(20),
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) return 'Please enter a title';
              return null;
            },
          ),
        ],
      ),
    );
  }

  // STEP 2: Pricing & Location
  Widget _buildStep2(ThemeData theme, bool isDark) {
    return _StepContainer(
      title: 'Set your price and location',
      subtitle: 'Help students know if this fits their budget and commute.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _rentController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  decoration: InputDecoration(
                    prefixText: '₦ ',
                    prefixStyle: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: context.plaza.textSecondary),
                    hintText: '0',
                    filled: true,
                    fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    contentPadding: const EdgeInsets.all(20),
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) return 'Please enter rent amount';
                    final clean = val.replaceAll(RegExp(r'[^0-9]'), '');
                    if (int.tryParse(clean) == null || int.parse(clean) <= 0) return 'Enter a valid number';
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _rentPeriod,
                      isExpanded: true,
                      icon: const Icon(Icons.keyboard_arrow_down_rounded),
                      items: const [
                        DropdownMenuItem(value: 'yearly', child: Text('Yearly', style: TextStyle(fontSize: 16))),
                        DropdownMenuItem(value: 'monthly', child: Text('Monthly', style: TextStyle(fontSize: 16))),
                      ],
                      onChanged: (v) => setState(() => _rentPeriod = v!),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          const Text('Where is it located?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text('Pick your campus zone for instant map placement, or type below:', style: TextStyle(color: isDark ? Colors.white60 : Colors.black54, fontSize: 13)),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: CampusConfig.getZonesForCampus(ref.watch(activeCampusProvider)).map((zone) {
                final isSelected = _selectedZoneName == zone.name;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(zone.name, style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, fontSize: 13)),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        _selectedZoneName = selected ? zone.name : null;
                        if (selected) {
                          _selectedLat = zone.latitude;
                          _selectedLng = zone.longitude;
                          _addressController.text = zone.name;
                        }
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _addressController,
            style: const TextStyle(fontSize: 18),
            decoration: InputDecoration(
              hintText: 'e.g. Opposite FULAFIA Main Gate',
              prefixIcon: const Icon(Icons.location_on_rounded),
              filled: true,
              fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.all(20),
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) return 'Please enter an address';
              return null;
            },
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? Colors.green.withValues(alpha: 0.1) : Colors.green.shade50,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('No Sudden Rent Increment', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text('Pledge to maintain rent prices to get a special badge on your listing.', style: TextStyle(color: isDark ? Colors.white70 : Colors.black54, fontSize: 13)),
                    ],
                  ),
                ),
                Switch(
                  value: _noSuddenIncrement,
                  activeThumbColor: Colors.green,
                  onChanged: (v) {
                    HapticFeedback.lightImpact();
                    setState(() => _noSuddenIncrement = v);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: isDark ? 0.1 : 0.06),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.green.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                const Icon(Icons.verified_user_rounded, color: Colors.green, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Zero-Inspection-Fee Guarantee',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'By listing on Plaza, you agree never to charge viewing or registration fees to students.',
                        style: TextStyle(color: isDark ? Colors.white70 : Colors.black54, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // STEP 3: Details
  Widget _buildStep3(ThemeData theme, bool isDark) {
    return _StepContainer(
      title: 'Describe your place',
      subtitle: 'Share what makes your place special and any rules tenants should know.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          const Text('Description', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          TextFormField(
            controller: _descController,
            maxLines: 5,
            style: const TextStyle(fontSize: 16),
            decoration: InputDecoration(
              hintText: 'Tell students about the environment, space, and vibe...',
              filled: true,
              fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.all(20),
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) return 'Please enter a description';
              return null;
            },
          ),
          const SizedBox(height: 32),
          const Text('House Rules', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          TextFormField(
            controller: _rulesController,
            maxLines: 3,
            style: const TextStyle(fontSize: 16),
            decoration: InputDecoration(
              hintText: 'e.g. No loud music after 10 PM, keep compound clean...',
              filled: true,
              fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.all(20),
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) return 'Please enter house rules';
              return null;
            },
          ),
        ],
      ),
    );
  }

  // STEP 4: Amenities
  Widget _buildStep4(ThemeData theme, bool isDark) {
    return _StepContainer(
      title: 'What does this place offer?',
      subtitle: 'Select all the amenities available.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: 1.5,
            ),
            itemCount: _availableAmenities.length,
            itemBuilder: (context, index) {
              final amenity = _availableAmenities[index];
              final isSelected = _amenities.contains(amenity['id']);

              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    if (isSelected) {
                      _amenities.remove(amenity['id']);
                    } else {
                      _amenities.add(amenity['id'] as String);
                    }
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: isSelected ? context.plaza.accent.withValues(alpha: 0.1) : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: isSelected ? context.plaza.accent : (isDark ? Colors.white12 : Colors.black12), width: 2),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(amenity['icon'] as IconData, size: 32, color: isSelected ? context.plaza.accent : (isDark ? Colors.white70 : Colors.black87)),
                      const SizedBox(height: 8),
                      Text(amenity['id'] as String, textAlign: TextAlign.center, style: TextStyle(fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, color: isSelected ? context.plaza.accent : (isDark ? Colors.white : Colors.black))),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // STEP 5: Photos & Video Tour
  Widget _buildStep5(ThemeData theme, bool isDark) {
    return _StepContainer(
      title: 'Photos & Video Tour',
      subtitle: 'Upload photos and an optional video tour to give students a virtual walkthrough.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          const Text('Photos (Min 3)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          if (_photos.isEmpty)
            GestureDetector(
              onTap: _pickPhotos,
              child: Container(
                width: double.infinity,
                height: 160,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isDark ? Colors.white24 : Colors.black26, width: 2),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add_photo_alternate_rounded, size: 48, color: isDark ? Colors.white54 : Colors.black45),
                    const SizedBox(height: 12),
                    const Text('Tap to add photos', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            )
          else
            Column(
              children: [
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 12, mainAxisSpacing: 12),
                  itemCount: _photos.length + 1,
                  itemBuilder: (context, index) {
                    if (index == _photos.length) {
                      return GestureDetector(
                        onTap: _pickPhotos,
                        child: Container(
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: isDark ? Colors.white24 : Colors.black26),
                          ),
                          child: Icon(Icons.add, size: 32, color: isDark ? Colors.white54 : Colors.black54),
                        ),
                      );
                    }
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: kIsWeb ? Image.network(_photos[index].path, fit: BoxFit.cover) : Image.file(File(_photos[index].path), fit: BoxFit.cover),
                        ),
                        Positioned(
                          top: 4, right: 4,
                          child: GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              setState(() => _photos.removeAt(index));
                            },
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                              child: const Icon(Icons.close, color: Colors.white, size: 16),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                if (_photos.length < 3)
                  Padding(
                    padding: const EdgeInsets.only(top: 12.0),
                    child: Text('Please add ${3 - _photos.length} more photo${3 - _photos.length > 1 ? 's' : ''}', style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                  ),
              ],
            ),

          const SizedBox(height: 32),
          const Divider(height: 1),
          const SizedBox(height: 24),

          // ── Virtual Video Walkthrough (Cloudinary) ──
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Video Tour (Walkthrough)', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text('Cloudinary ☁️', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 11)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Upload a quick 30-60 second walkthrough video of the rooms and compound.',
            style: TextStyle(color: context.plaza.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 16),

          if (_videoFile == null)
            GestureDetector(
              onTap: _pickVideo,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 24),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.blue.withValues(alpha: 0.3), width: 1.5),
                ),
                child: const Column(
                  children: [
                    Icon(Icons.video_call_rounded, size: 40, color: Colors.blue),
                    SizedBox(height: 8),
                    Text('Select Video Tour from Gallery', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold, fontSize: 15)),
                    SizedBox(height: 2),
                    Text('MP4, MOV up to 3 mins', style: TextStyle(color: Colors.grey, fontSize: 12)),
                  ],
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.blue.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.videocam_rounded, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _videoFile!.name,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Ready to stream on Cloudinary',
                          style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                    onPressed: () => setState(() => _videoFile = null),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _StepContainer extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _StepContainer({required this.title, required this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24.0),
      children: [
        Text(title, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, height: 1.2)),
        const SizedBox(height: 12),
        Text(subtitle, style: TextStyle(fontSize: 16, color: context.plaza.textSecondary, height: 1.5)),
        child,
      ],
    );
  }
}
