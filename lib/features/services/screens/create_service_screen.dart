import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import '../../sections/sections.dart';
import '../models/service_model.dart';
import '../providers/service_provider.dart';

class CreateServiceScreen extends ConsumerStatefulWidget {
  const CreateServiceScreen({super.key});

  @override
  ConsumerState<CreateServiceScreen> createState() => _CreateServiceScreenState();
}

class _CreateServiceScreenState extends ConsumerState<CreateServiceScreen> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _priceController = TextEditingController();
  final _locationController = TextEditingController();
  final _phoneController = TextEditingController();
  final _whatsappController = TextEditingController();

  ServiceCategory _category = ServiceCategory.barbering;
  String _deliveryType = 'hostel_visit';
  bool _isSubmitting = false;

  final List<ServicePackageTier> _packages = [];
  final _pkgTitleController = TextEditingController();
  final _pkgPriceController = TextEditingController();
  final _pkgDescController = TextEditingController();

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _priceController.dispose();
    _locationController.dispose();
    _phoneController.dispose();
    _whatsappController.dispose();
    _pkgTitleController.dispose();
    _pkgPriceController.dispose();
    _pkgDescController.dispose();
    super.dispose();
  }

  void _addPackage() {
    final title = _pkgTitleController.text.trim();
    final price = int.tryParse(_pkgPriceController.text.trim());
    if (title.isEmpty || price == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter package title and price')),
      );
      return;
    }

    setState(() {
      _packages.add(ServicePackageTier(
        title: title,
        price: price,
        description: _pkgDescController.text.trim(),
      ));
      _pkgTitleController.clear();
      _pkgPriceController.clear();
      _pkgDescController.clear();
    });
    HapticFeedback.lightImpact();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final startingPrice = int.tryParse(_priceController.text.trim()) ?? 1500;

    setState(() => _isSubmitting = true);
    HapticFeedback.mediumImpact();

    final result = await ref.read(createServiceControllerProvider.notifier).createService(
          title: _titleController.text.trim(),
          description: _descController.text.trim(),
          category: _category,
          startingPrice: startingPrice,
          packages: _packages.isNotEmpty
              ? _packages
              : [
                  ServicePackageTier(
                    title: 'Standard Service',
                    price: startingPrice,
                    description: _descController.text.trim(),
                  ),
                ],
          location: _locationController.text.trim().isNotEmpty
              ? _locationController.text.trim()
              : 'Campus Environs',
          deliveryType: _deliveryType,
          portfolioPhotos: const [
            'https://images.unsplash.com/photo-1521737604893-d14cc237f11d?w=800',
          ],
          phone: _phoneController.text.trim().isNotEmpty
              ? _phoneController.text.trim()
              : (ref.read(userProfileProvider).value?.phoneNumber ?? ''),
          whatsapp: _whatsappController.text.trim().isNotEmpty
              ? _whatsappController.text.trim()
              : (ref.read(userProfileProvider).value?.phoneNumber ?? ''),
        );

    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (result == null) {
      final e = ref.read(createServiceControllerProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(postProblem(e ?? 'failed'))));
      return;
    }
    var said = result.status == 'active' ? 'Your service is live now.' : 'Sent. Our team will check it before it goes live.';
    if (result.status == 'awaiting_payment') {
      final fee = ref.read(sectionsProvider).value?['services']?.fee ?? 0;
      final paid = fee > 0 && await payToPost(context, section: 'services', postId: result.id, title: result.title, fee: fee);
      if (paid) ref.invalidate(servicesFeedProvider);
      said = paid ? "Paid. We'll tell you as soon as it's live." : 'Saved, but not live. Pay for it any time on the Services page.';
    }
    if (!mounted) return;
    ref.invalidate(unpaidPostsProvider('services'));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(said), behavior: SnackBarBehavior.floating));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Offer a Campus Service',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            const PostingFeeNote('services'),
            Text(
              'Publish your freelance service, haircuts, braiding, phone repairs, photography, or coaching to fellow students across campus.',
              style: TextStyle(color: plaza.textSecondary, fontSize: 13, height: 1.3),
            ),
            const SizedBox(height: 20),

            // Service Title
            Text('Business / Service Title', style: TextStyle(fontWeight: FontWeight.w800, color: plaza.accent)),
            const SizedBox(height: 6),
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                hintText: 'e.g. Precision Skin Fades by Dave',
                border: OutlineInputBorder(),
              ),
              validator: (v) => v == null || v.trim().isEmpty ? 'Please enter service title' : null,
            ),
            const SizedBox(height: 16),

            // Category Selector
            Text('Skill Category', style: TextStyle(fontWeight: FontWeight.w800, color: plaza.accent)),
            const SizedBox(height: 6),
            DropdownButtonFormField<ServiceCategory>(
              initialValue: _category,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              items: ServiceCategory.values
                  .map((cat) => DropdownMenuItem(
                        value: cat,
                        child: Row(
                          children: [
                            Icon(cat.icon, size: 18, color: plaza.accent),
                            const SizedBox(width: 8),
                            Text(cat.displayName),
                          ],
                        ),
                      ))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _category = val);
              },
            ),
            const SizedBox(height: 16),

            // Starting Price & Delivery Type
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Starting Price (₦)', style: TextStyle(fontWeight: FontWeight.w800, color: plaza.accent)),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _priceController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          hintText: '1500',
                          prefixText: '₦ ',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => v == null || int.tryParse(v.trim()) == null
                            ? 'Enter starting price'
                            : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Delivery Method', style: TextStyle(fontWeight: FontWeight.w800, color: plaza.accent)),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<String>(
                        initialValue: _deliveryType,
                        decoration: const InputDecoration(border: OutlineInputBorder()),
                        items: const [
                          DropdownMenuItem(value: 'hostel_visit', child: Text('Hostel Visits')),
                          DropdownMenuItem(value: 'walk_in', child: Text('Walk-In')),
                          DropdownMenuItem(value: 'remote', child: Text('Remote')),
                        ],
                        onChanged: (val) {
                          if (val != null) setState(() => _deliveryType = val);
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Location
            Text('Operating Base / Lodge Address', style: TextStyle(fontWeight: FontWeight.w800, color: plaza.accent)),
            const SizedBox(height: 6),
            TextFormField(
              controller: _locationController,
              decoration: const InputDecoration(
                hintText: 'e.g. Precious Lodge, Gate 2 Road or Campus Quad',
                border: OutlineInputBorder(),
              ),
              validator: (v) => v == null || v.trim().isEmpty ? 'Enter your location' : null,
            ),
            const SizedBox(height: 16),

            // Description
            Text('Service Description & Past Experience', style: TextStyle(fontWeight: FontWeight.w800, color: plaza.accent)),
            const SizedBox(height: 6),
            TextFormField(
              controller: _descController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Describe your tools, materials used, past client work, and turnaround time...',
                border: OutlineInputBorder(),
              ),
              validator: (v) => v == null || v.trim().isEmpty ? 'Enter service description' : null,
            ),
            const SizedBox(height: 20),

            // ── Pricing Package Tiers (Optional) ──
            Text('Package Tiers & Options (Optional)', style: TextStyle(fontWeight: FontWeight.w800, color: plaza.accent)),
            const SizedBox(height: 8),

            if (_packages.isNotEmpty) ...[
              ..._packages.asMap().entries.map((entry) {
                final idx = entry.key;
                final pkg = entry.value;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('${pkg.title} • ₦${pkg.price}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 18),
                        onPressed: () => setState(() => _packages.removeAt(idx)),
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 10),
            ],

            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: plaza.borderColor),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _pkgTitleController,
                          decoration: const InputDecoration(
                            hintText: 'Package Title (e.g. Fade + Beard)',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: _pkgPriceController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            hintText: 'Price ₦',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _pkgDescController,
                          decoration: const InputDecoration(
                            hintText: 'Includes wash, conditioning, etc.',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: _addPackage,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                        child: const Text('+ Add', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Contact & WhatsApp
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Phone Call Line', style: TextStyle(fontWeight: FontWeight.w800, color: plaza.accent)),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          hintText: '08139402911',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('WhatsApp Number', style: TextStyle(fontWeight: FontWeight.w800, color: plaza.accent)),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _whatsappController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          hintText: '2348139402911',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 30),

            // Submit Button
            _isSubmitting
                ? const Center(child: CircularProgressIndicator())
                : ElevatedButton.icon(
                    onPressed: _submit,
                    icon: const Icon(Icons.check_circle_rounded, size: 20),
                    label: const Text(
                      'Publish Campus Service',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: plaza.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
