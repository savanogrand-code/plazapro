import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/features/marketplace/models/marketplace_listing.dart';
import 'package:plaza/features/marketplace/repositories/marketplace_repository.dart';
import 'package:plaza/features/marketplace/providers/marketplace_provider.dart';

class EditMarketplaceScreen extends ConsumerStatefulWidget {
  final MarketplaceListing listing;

  const EditMarketplaceScreen({super.key, required this.listing});

  @override
  ConsumerState<EditMarketplaceScreen> createState() => _EditMarketplaceScreenState();
}

class _EditMarketplaceScreenState extends ConsumerState<EditMarketplaceScreen> {
  late TextEditingController _titleController;
  late TextEditingController _descController;
  late TextEditingController _priceController;
  bool _isSaving = false;
  late bool _markAsSold;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.listing.title);
    _descController = TextEditingController(text: widget.listing.description ?? '');
    _priceController = TextEditingController(text: widget.listing.price.toString());
    _markAsSold = widget.listing.status == 'sold';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _saveChanges() async {
    setState(() => _isSaving = true);
    try {
      final updates = <String, dynamic>{};
      if (_titleController.text.trim().isNotEmpty) {
        updates['title'] = _titleController.text.trim();
      }
      updates['description'] = _descController.text.trim();
      
      final cleanPrice = _priceController.text.replaceAll(RegExp(r'[^0-9]'), '');
      final price = int.tryParse(cleanPrice);
      if (price != null && price > 0) {
        updates['price'] = price;
      }
      updates['status'] = _markAsSold ? 'sold' : 'active';
      
      await ref.read(marketplaceRepositoryProvider).updateListing(widget.listing.id, updates);
      
      // Try to invalidate if providers exist
      try {
        ref.invalidate(marketplaceListingsProvider);
        ref.invalidate(paginatedMarketplaceProvider);
      } catch (_) {}

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Listing updated successfully!'), backgroundColor: Colors.green),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/marketplace');
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plaza = context.plaza;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Post'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: 'Title',
                filled: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _descController,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Description (e.g., quantity available)',
                filled: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Price (₦)',
                filled: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 24),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mark as Sold', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Hide this item from the active feed'),
              value: _markAsSold,
              activeThumbColor: Colors.green,
              onChanged: (val) => setState(() => _markAsSold = val),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveChanges,
                style: ElevatedButton.styleFrom(
                  backgroundColor: plaza.accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _isSaving 
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
