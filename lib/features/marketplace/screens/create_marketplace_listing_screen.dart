import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/config/campus_config.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import '../providers/marketplace_provider.dart';

class CreateMarketplaceListingScreen extends ConsumerStatefulWidget {
  const CreateMarketplaceListingScreen({super.key});

  @override
  ConsumerState<CreateMarketplaceListingScreen> createState() =>
      _CreateMarketplaceListingScreenState();
}

class _CreateMarketplaceListingScreenState
    extends ConsumerState<CreateMarketplaceListingScreen> {
  final PageController _pageController = PageController();
  int _currentStep = 0;
  final int _totalSteps = 4;

  final _titleController = TextEditingController();
  final _priceController = TextEditingController();
  final _descController = TextEditingController();
  final _locationController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  String? _selectedZoneName;
  double? _selectedLat;
  double? _selectedLng;

  String _category = 'electronics';
  String _condition = 'like_new';
  final List<XFile> _photos = [];
  XFile? _videoFile;
  final _picker = ImagePicker();

  final Map<String, Map<String, dynamic>> _categories = {
    'electronics': {'label': 'Tech & Phones', 'icon': Icons.devices_rounded},
    'appliances': {'label': 'Hostel Appliances', 'icon': Icons.kitchen_rounded},
    'textbooks': {'label': 'Books & Courseware', 'icon': Icons.menu_book_rounded},
    'fashion': {'label': 'Fashion & Wears', 'icon': Icons.checkroom_rounded},
    'furniture': {'label': 'Furniture & Bedding', 'icon': Icons.chair_rounded},
    'other': {'label': 'General Items', 'icon': Icons.category_rounded},
  };

  final Map<String, Map<String, dynamic>> _conditions = {
    'new': {
      'label': 'Brand New',
      'desc': 'Sealed or never used, in original packaging',
      'color': Colors.green,
    },
    'like_new': {
      'label': 'Like New',
      'desc': 'Flawless condition with minimal or no signs of wear',
      'color': Colors.blue,
    },
    'fair': {
      'label': 'Fair / Used',
      'desc': 'Working condition with normal cosmetic wear',
      'color': Colors.amber,
    },
  };

  @override
  void dispose() {
    _pageController.dispose();
    _titleController.dispose();
    _priceController.dispose();
    _descController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  void _nextStep() {
    FocusScope.of(context).unfocus();
    if (_currentStep == 0 && _photos.isEmpty) {
      _showError('Please upload at least 1 photo');
      return;
    }
    if (_currentStep == 1 && _titleController.text.trim().isEmpty) {
      _showError('Please enter a title for your item');
      return;
    }
    if (_currentStep == 2) {
      final clean = _priceController.text.replaceAll(RegExp(r'[^0-9]'), '');
      final p = int.tryParse(clean);
      if (p == null || p <= 0) {
        _showError('Please enter a valid price');
        return;
      }
    }
    if (_currentStep < _totalSteps - 1) {
      HapticFeedback.lightImpact();
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOutCubic,
      );
    } else {
      _submit();
    }
  }

  void _prevStep() {
    FocusScope.of(context).unfocus();
    if (_currentStep > 0) {
      HapticFeedback.lightImpact();
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOutCubic,
      );
    } else {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/marketplace');
      }
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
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
        maxDuration: const Duration(minutes: 2),
      );
      if (picked != null) {
        setState(() => _videoFile = picked);
      }
    } catch (e) {
      _showError('Failed to pick video: $e');
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_photos.isEmpty) {
      _showError('Please upload at least 1 photo');
      return;
    }

    final cleanPrice = _priceController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final price = int.tryParse(cleanPrice) ?? 0;
    if (price <= 0) {
      _showError('Please enter a valid price');
      return;
    }

    ref
        .read(createMarketplaceListingControllerProvider.notifier)
        .submitListing(
          title: _titleController.text.trim(),
          category: _category,
          condition: _condition,
          price: price,
          photos: _photos,
          videoFile: _videoFile,
          description: _descController.text.trim(),
          locationText: _locationController.text.trim(),
          latitude: _selectedLat,
          longitude: _selectedLng,
        );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final createState = ref.watch(createMarketplaceListingControllerProvider);

    ref.listen<AsyncValue>(createMarketplaceListingControllerProvider, (previous, state) {
      if (!state.isLoading && state.hasError) {
        _showError(state.error.toString());
      } else if (previous?.isLoading == true && !state.isLoading && !state.hasError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: [
                Icon(Icons.check_circle_rounded, color: Colors.white),
                SizedBox(width: 8),
                Text(
                  'Item listed successfully!',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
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
          onPressed: () => context.canPop() ? context.pop() : context.go('/marketplace'),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            children: [
              // ── Progress Bar ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
              child: Row(
                children: List.generate(_totalSteps, (index) {
                  return Expanded(
                    child: Container(
                      margin: EdgeInsets.only(right: index == _totalSteps - 1 ? 0 : 8),
                      height: 4,
                      decoration: BoxDecoration(
                        color: index <= _currentStep
                            ? plaza.accent
                            : (isDark ? Colors.white12 : Colors.black12),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
            ),

            // ── Content Pages ──
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (idx) => setState(() => _currentStep = idx),
                children: [
                  _buildStepPhotos(isDark),
                  _buildStepCategoryAndTitle(isDark),
                  _buildStepPriceAndCondition(isDark),
                  _buildStepLocationAndSummary(isDark),
                ],
              ),
            ),

            // ── Bottom Fixed Navigation Bar ──
            Container(
              padding: const EdgeInsets.all(20.0),
              decoration: BoxDecoration(
                color: plaza.bg,
                border: Border(
                  top: BorderSide(
                    color: isDark ? Colors.white10 : Colors.black12,
                  ),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: createState.isLoading ? null : _prevStep,
                    child: Text(
                      'Back',
                      style: TextStyle(
                        color: isDark ? Colors.white70 : Colors.black87,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: createState.isLoading ? null : _nextStep,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: plaza.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: createState.isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text(
                            _currentStep == _totalSteps - 1 ? 'Publish Item' : 'Next',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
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

  // 📸 STEP 1: Photos 📸──
  Widget _buildStepPhotos(bool isDark) {
    return _StepWrapper(
      title: 'Show off your item',
      subtitle: 'Upload clear photos so buyers can see its exact condition.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          if (_photos.isEmpty)
            GestureDetector(
              onTap: _pickPhotos,
              child: Container(
                width: double.infinity,
                height: 220,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark ? Colors.white24 : Colors.black26,
                    width: 2,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add_a_photo_rounded,
                      size: 56,
                      color: isDark ? Colors.white54 : Colors.black45,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Tap to add photos',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Add at least 1 photo',
                      style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                    ),
                  ],
                ),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: _photos.length + 1,
                  itemBuilder: (context, index) {
                    if (index == _photos.length) {
                      return GestureDetector(
                        onTap: _pickPhotos,
                        child: Container(
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDark ? Colors.white24 : Colors.black26,
                            ),
                          ),
                          child: Icon(
                            Icons.add,
                            size: 32,
                            color: isDark ? Colors.white54 : Colors.black54,
                          ),
                        ),
                      );
                    }
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: kIsWeb
                              ? Image.network(_photos[index].path, fit: BoxFit.cover)
                              : Image.file(File(_photos[index].path), fit: BoxFit.cover),
                        ),
                        Positioned(
                          top: 4,
                          right: 4,
                          child: GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              setState(() => _photos.removeAt(index));
                            },
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.close, color: Colors.white, size: 16),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  '${_photos.length} photo${_photos.length > 1 ? 's' : ''} selected',
                  style: TextStyle(color: Colors.grey.shade500, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ),
          const SizedBox(height: 24),
          const Text('Optional Item Video', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(
            'Attach a quick video showing the item working (max 50MB, optional).',
            style: TextStyle(color: isDark ? Colors.white54 : Colors.black54, fontSize: 13),
          ),
          const SizedBox(height: 12),
          if (_videoFile == null)
            GestureDetector(
              onTap: _pickVideo,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? Colors.white24 : Colors.black26,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.video_call_rounded, size: 28, color: context.plaza.accent),
                    const SizedBox(width: 10),
                    const Text(
                      'Import Video (Optional)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ],
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.plaza.accent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.plaza.accent.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: context.plaza.accent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.videocam_rounded, color: Colors.white, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _videoFile!.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Text(
                          'Video attached • Ready to upload',
                          style: TextStyle(color: isDark ? Colors.white60 : Colors.black54, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      setState(() => _videoFile = null);
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ── STEP 2: Category & Title ──
  Widget _buildStepCategoryAndTitle(bool isDark) {
    return _StepWrapper(
      title: 'What are you selling?',
      subtitle: 'Pick a category and give your listing a descriptive title.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),
          const Text('Category', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 2.2,
            ),
            itemCount: _categories.length,
            itemBuilder: (context, index) {
              final key = _categories.keys.elementAt(index);
              final cat = _categories[key]!;
              final isSelected = _category == key;

              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _category = key);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? context.plaza.accent.withValues(alpha: 0.12)
                        : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected ? context.plaza.accent : (isDark ? Colors.white12 : Colors.black12),
                      width: 2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        cat['icon'] as IconData,
                        size: 24,
                        color: isSelected ? context.plaza.accent : (isDark ? Colors.white70 : Colors.black87),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          cat['label'] as String,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                            color: isSelected ? context.plaza.accent : (isDark ? Colors.white : Colors.black87),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 28),
          const Text('Listing Title', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextFormField(
            controller: _titleController,
            style: const TextStyle(fontSize: 17),
            decoration: InputDecoration(
              hintText: 'e.g. iPhone 13 128GB Blue / Mini Refrigerator',
              filled: true,
              fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.all(18),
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

  // ── STEP 3: Price & Condition ──
  Widget _buildStepPriceAndCondition(bool isDark) {
    return _StepWrapper(
      title: 'Set your price & condition',
      subtitle: 'Be honest about item wear to build trust with student buyers.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          const Text('Price (₦)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextFormField(
            controller: _priceController,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
            decoration: InputDecoration(
              prefixText: '₦ ',
              prefixStyle: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: context.plaza.textSecondary,
              ),
              hintText: '0',
              filled: true,
              fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.all(20),
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) return 'Please enter a price';
              final clean = val.replaceAll(RegExp(r'[^0-9]'), '');
              if (int.tryParse(clean) == null || int.parse(clean) <= 0) return 'Enter a valid number';
              return null;
            },
          ),
          const SizedBox(height: 28),
          const Text('Condition', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          ..._conditions.entries.map((e) {
            final isSelected = _condition == e.key;
            final condColor = e.value['color'] as Color;

            return GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _condition = e.key);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isSelected
                      ? condColor.withValues(alpha: 0.1)
                      : (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03)),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected ? condColor : (isDark ? Colors.white12 : Colors.black12),
                    width: 2,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: isSelected ? condColor : Colors.transparent,
                        shape: BoxShape.circle,
                        border: Border.all(color: condColor, width: 2),
                      ),
                      child: isSelected
                          ? const Center(
                              child: Icon(Icons.check, color: Colors.white, size: 10),
                            )
                          : null,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.value['label'] as String,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: isSelected ? condColor : (isDark ? Colors.white : Colors.black87),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            e.value['desc'] as String,
                            style: TextStyle(
                              color: isDark ? Colors.white54 : Colors.black54,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ── STEP 4: Location & Summary ──
  Widget _buildStepLocationAndSummary(bool isDark) {
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);
    final clean = _priceController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final p = int.tryParse(clean) ?? 0;

    return _StepWrapper(
      title: 'Location & description',
      subtitle: 'Where on campus can buyers pick it up?',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),
          const Text('Campus Neighborhood / Zone', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(
            'Tap your zone for instant campus map placement:',
            style: TextStyle(color: isDark ? Colors.white60 : Colors.black54, fontSize: 13),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: CampusConfig.getZonesForCampus(ref.watch(activeCampusProvider)).map((zone) {
                final isSelected = _selectedZoneName == zone.name;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(
                      zone.name,
                      style: TextStyle(
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        fontSize: 13,
                      ),
                    ),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        _selectedZoneName = selected ? zone.name : null;
                        if (selected) {
                          _selectedLat = zone.latitude;
                          _selectedLng = zone.longitude;
                          _locationController.text = zone.name;
                        }
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 18),
          const Text('Pickup Location / Landmark', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextFormField(
            controller: _locationController,
            style: const TextStyle(fontSize: 16),
            decoration: InputDecoration(
              hintText: 'e.g. FULAFIA Main Campus / Faculty of Science',
              prefixIcon: const Icon(Icons.location_on_rounded),
              filled: true,
              fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.all(18),
            ),
            validator: (val) {
              if (val == null || val.trim().isEmpty) return 'Please enter a pickup location';
              return null;
            },
          ),
          const SizedBox(height: 24),
          const Text('Item Description (Optional)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          TextFormField(
            controller: _descController,
            maxLines: 4,
            style: const TextStyle(fontSize: 15),
            decoration: InputDecoration(
              hintText: 'Include specs, battery health, accessories included, reason for selling...',
              filled: true,
              fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.all(18),
            ),
          ),
          const SizedBox(height: 28),

          // Live mini preview
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.plaza.accent.withValues(alpha: 0.3)),
              boxShadow: [
                BoxShadow(
                  color: context.plaza.accent.withValues(alpha: 0.08),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(12),
                    image: _photos.isNotEmpty
                        ? DecorationImage(
                            image: kIsWeb
                                ? NetworkImage(_photos.first.path) as ImageProvider
                                : FileImage(File(_photos.first.path)),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: _photos.isEmpty
                      ? const Icon(Icons.shopping_bag_rounded, color: Colors.grey)
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _titleController.text.isEmpty ? 'Untitled Item' : _titleController.text,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        currencyFormatter.format(p),
                        style: TextStyle(
                          color: context.plaza.accent,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _conditions[_condition]?['label'] ?? _condition.toUpperCase(),
                        style: TextStyle(color: Colors.grey.shade500, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _StepWrapper extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _StepWrapper({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24.0),
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, height: 1.2),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: TextStyle(fontSize: 15, color: context.plaza.textSecondary, height: 1.4),
        ),
        child,
      ],
    );
  }
}
