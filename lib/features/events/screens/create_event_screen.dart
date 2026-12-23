import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:plaza/features/sections/sections.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import '../../../core/services/cloudinary_service.dart';
import '../models/event_model.dart';
import '../providers/event_provider.dart';

class CreateEventScreen extends ConsumerStatefulWidget {
  const CreateEventScreen({super.key});

  @override
  ConsumerState<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends ConsumerState<CreateEventScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _venueController = TextEditingController();
  final _timeController = TextEditingController(text: '4:00 PM - 8:00 PM');
  final _regularPriceController = TextEditingController();
  final _vipPriceController = TextEditingController();

  EventCategory _category = EventCategory.academic;
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 4));
  bool _isFree = true;
  bool _isSubmitting = false;
  bool _isUploadingImage = false;
  XFile? _selectedImage;

  String _bannerUrl =
      'https://images.unsplash.com/photo-1511578314322-379afb476865?w=1200&q=80';

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _venueController.dispose();
    _timeController.dispose();
    _regularPriceController.dispose();
    _vipPriceController.dispose();
    super.dispose();
  }

  Future<void> _pickBannerImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked != null) {
      setState(() {
        _selectedImage = picked;
        _isUploadingImage = true;
      });
      try {
        final url = await CloudinaryService.uploadImage(picked);
        if (url != null && mounted) {
          setState(() {
            _bannerUrl = url;
            _isUploadingImage = false;
          });
        } else {
          if (mounted) setState(() => _isUploadingImage = false);
        }
      } catch (e) {
        if (mounted) {
          setState(() => _isUploadingImage = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not upload image: $e')),
          );
        }
      }
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final regPrice = _isFree
        ? 0
        : int.tryParse(_regularPriceController.text.replaceAll(',', '').trim()) ?? 0;
    final vipPrice = _isFree
        ? 0
        : int.tryParse(_vipPriceController.text.replaceAll(',', '').trim()) ?? 0;

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    final result = await ref.read(createEventControllerProvider.notifier).createEvent(
          title: _titleController.text.trim(),
          description: _descController.text.trim(),
          category: _category,
          venue: _venueController.text.trim(),
          eventDate: _selectedDate,
          timeString: _timeController.text.trim(),
          bannerUrl: _bannerUrl,
          isFree: _isFree,
          regularPrice: regPrice,
          vipPrice: vipPrice,
        );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (result == null) {
      final e = ref.read(createEventControllerProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(postProblem(e ?? 'failed'))));
      return;
    }
    var said = result.status == 'active' ? "It's live. People can see it now." : 'Sent. Our team checks events that sell tickets before they go live.';
    if (result.status == 'awaiting_payment') {
      final fee = ref.read(sectionsProvider).value?['events']?.fee ?? 0;
      final paid = fee > 0 && await payToPost(context, section: 'events', postId: result.id, title: result.title, fee: fee);
      if (!mounted) return;
      if (paid) ref.invalidate(hostedEventsProvider);
      if (!paid) {
        said = 'Saved, but not live. Pay for it any time in My hosted events.';
      } else if (_isFree) {
        said = "Paid. We'll tell you as soon as it's live.";
      } else {
        said = 'Paid. Our team checks events that sell tickets before they go live.';
      }
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(said), behavior: SnackBarBehavior.floating));
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;

    final activeCampus = ref.watch(activeCampusProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.canPop() ? context.pop() : context.go('/events'),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Host an Event 🎉',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
            ),
            Row(
              children: [
                Icon(Icons.school_rounded, size: 12, color: plaza.accent),
                const SizedBox(width: 4),
                Text(
                  '${activeCampus.shortName} Campus Calendar',
                  style: TextStyle(fontSize: 11, color: plaza.accent, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            const PostingFeeNote('events'),
            // Flyer Banner Upload Card
            GestureDetector(
              onTap: _isUploadingImage ? null : _pickBannerImage,
              child: Container(
                height: 180,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: plaza.borderColor),
                  image: DecorationImage(
                    image: NetworkImage(_bannerUrl),
                    fit: BoxFit.cover,
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.75),
                      ],
                    ),
                  ),
                  padding: const EdgeInsets.all(16),
                  alignment: Alignment.bottomLeft,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: _isUploadingImage
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedImage != null ? 'Custom Flyer Selected 📸' : 'Upload Event Flyer Banner',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            Text(
                              _isUploadingImage ? 'Uploading flyer to cloud...' : 'Tap to change banner from device photo gallery',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Event Details Section
            Text(
              '1. Event Information',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: plaza.accent,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
                ),
              ),
              child: Column(
                children: [
                  TextFormField(
                    controller: _titleController,
                    decoration: const InputDecoration(
                      labelText: 'Event Title',
                      hintText: 'e.g. Science Gala & Awards Night',
                      prefixIcon: Icon(Icons.title_rounded),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<EventCategory>(
                    initialValue: _category,
                    decoration: const InputDecoration(
                      labelText: 'Category',
                      prefixIcon: Icon(Icons.category_outlined),
                    ),
                    items: EventCategory.values
                        .where((c) => c != EventCategory.other)
                        .map((cat) => DropdownMenuItem(
                              value: cat,
                              child: Text(cat.displayName),
                            ))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _category = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _descController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Event Description',
                      hintText: 'Describe schedule, guest speakers, activities, dress code...',
                    ),
                    validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // Date, Time & Venue
            Text(
              '2. Date, Time & Venue',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: plaza.accent,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
                ),
              ),
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.calendar_today_rounded, color: Colors.blue),
                    title: const Text('Event Date', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(DateFormat('EEEE, MMMM d, yyyy').format(_selectedDate)),
                    trailing: const Icon(Icons.edit_calendar_rounded),
                    onTap: _pickDate,
                  ),
                  const Divider(height: 1),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _timeController,
                    decoration: const InputDecoration(
                      labelText: 'Event Time & Duration',
                      hintText: 'e.g. 10:00 AM - 3:00 PM',
                      prefixIcon: Icon(Icons.access_time_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _venueController,
                    decoration: const InputDecoration(
                      labelText: 'Venue Location',
                      hintText: 'e.g. Main Auditorium / Twin Hall B',
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                    validator: (val) => val == null || val.trim().isEmpty ? 'Required' : null,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // Ticketing & Pricing
            Text(
              '3. Ticketing & Passes',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: plaza.accent,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
                ),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Free Event (RSVP Pass)', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text('Free entry for all attendees (Instantly published)'),
                    value: _isFree,
                    onChanged: (val) => setState(() => _isFree = val),
                  ),
                  if (!_isFree) ...[
                    const Divider(height: 16),
                    TextFormField(
                      controller: _regularPriceController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Regular Ticket Price (₦)',
                        hintText: 'e.g. 2500',
                        prefixIcon: Icon(Icons.confirmation_number_outlined),
                      ),
                      validator: (val) =>
                          !_isFree && (val == null || val.isEmpty) ? 'Required for paid events' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _vipPriceController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'VIP / Table Price (Optional ₦)',
                        hintText: 'e.g. 7000',
                        prefixIcon: Icon(Icons.stars_rounded),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.shield_outlined, color: Colors.orange, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Paid events undergo quick Admin review before appearing on the public feed to protect students from ticket fraud.',
                              style: TextStyle(fontSize: 11, color: Colors.orange),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),

            // Submit Button
            _isSubmitting
                ? const Center(child: CircularProgressIndicator())
                : ElevatedButton(
                    onPressed: _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: plaza.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      _isFree ? 'Publish Free Event' : 'Submit Event for Verification',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                  ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
