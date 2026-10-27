import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/features/housing/models/housing_listing.dart';
import 'package:plaza/features/housing/repositories/housing_repository.dart';

class EditHousingScreen extends ConsumerStatefulWidget {
  final HousingListing listing;

  const EditHousingScreen({super.key, required this.listing});

  @override
  ConsumerState<EditHousingScreen> createState() => _EditHousingScreenState();
}

class _EditHousingScreenState extends ConsumerState<EditHousingScreen> {
  late TextEditingController _titleController;
  late TextEditingController _descController;
  late TextEditingController _rentController;
  bool _isSaving = false;
  late bool _markAsRented;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.listing.title);
    _descController = TextEditingController(text: widget.listing.description ?? '');
    _rentController = TextEditingController(text: widget.listing.rentAmount.toString());
    _markAsRented = widget.listing.status == 'rented' || widget.listing.status == 'sold';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _rentController.dispose();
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
      
      final cleanRent = _rentController.text.replaceAll(RegExp(r'[^0-9]'), '');
      final rent = int.tryParse(cleanRent);
      if (rent != null && rent > 0) {
        updates['rent_amount'] = rent;
      }
      updates['status'] = _markAsRented ? 'rented' : 'active';
      
      await ref.read(housingRepositoryProvider).updateListing(widget.listing.id, updates);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Listing updated successfully!'), backgroundColor: Colors.green),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/housing');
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
                labelText: 'Description (e.g., number of rooms)',
                filled: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _rentController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Rent Amount (₦)',
                filled: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 24),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Mark as Rented', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Hide this listing from the active feed'),
              value: _markAsRented,
              activeThumbColor: Colors.green,
              onChanged: (val) => setState(() => _markAsRented = val),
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
