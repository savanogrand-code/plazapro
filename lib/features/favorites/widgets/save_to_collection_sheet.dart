import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_spacing.dart';
import '../providers/collection_provider.dart';
import '../providers/favorites_provider.dart';

class SaveToCollectionSheet extends ConsumerStatefulWidget {
  final String listingId;
  final String listingType;

  const SaveToCollectionSheet({
    super.key,
    required this.listingId,
    required this.listingType,
  });

  static Future<void> show(BuildContext context, String listingId, String listingType) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => SaveToCollectionSheet(
        listingId: listingId,
        listingType: listingType,
      ),
    );
  }

  @override
  ConsumerState<SaveToCollectionSheet> createState() => _SaveToCollectionSheetState();
}

class _SaveToCollectionSheetState extends ConsumerState<SaveToCollectionSheet> {
  final _newCollectionController = TextEditingController();
  bool _isCreating = false;

  void _saveToCollection(String? collectionId) {
    ref.read(toggleFavoriteControllerProvider.notifier).toggle(
      widget.listingId,
      widget.listingType,
      false, // Assumes it wasn't favorited if this sheet opens
      collectionId: collectionId,
    );
    context.pop();
  }

  Future<void> _createNewCollection() async {
    final name = _newCollectionController.text.trim();
    if (name.isEmpty) return;

    final newCollection = await ref.read(collectionControllerProvider.notifier).createCollection(name);
    if (newCollection != null && mounted) {
      _saveToCollection(newCollection.id);
    }
  }

  @override
  void dispose() {
    _newCollectionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final collectionsState = ref.watch(userCollectionsProvider);

    return SafeArea(
      child: Container(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.lg,
          bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.xl,
        ),
        decoration: BoxDecoration(
          color: plaza.surfaceColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: AppSpacing.lg),
              decoration: BoxDecoration(
                color: plaza.textSecondary.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Text(
            'Save to Collection',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
          
          if (_isCreating) ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newCollectionController,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'Collection Name',
                      filled: true,
                      fillColor: plaza.bg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    ),
                    onSubmitted: (_) => _createNewCollection(),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                IconButton(
                  onPressed: _createNewCollection,
                  icon: const Icon(Icons.check_circle_rounded, color: Colors.blue, size: 32),
                )
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
          ] else ...[
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.add_rounded, color: Colors.blue),
              ),
              title: const Text('Create New Collection', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
              onTap: () => setState(() => _isCreating = true),
              contentPadding: EdgeInsets.zero,
            ),
          ],
          
          ListTile(
            leading: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: plaza.accent.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.favorite_rounded, color: plaza.accent),
            ),
            title: const Text('All Saves (Default)', style: TextStyle(fontWeight: FontWeight.bold)),
            onTap: () => _saveToCollection(null),
            contentPadding: EdgeInsets.zero,
          ),

          collectionsState.when(
            data: (collections) => Column(
              children: collections.map((c) => ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.folder_rounded, color: Colors.grey),
                ),
                title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                onTap: () => _saveToCollection(c.id),
                contentPadding: EdgeInsets.zero,
              )).toList(),
            ),
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Error: $e'),
          ),
        ],
      ),
    ),
  ),
);
  }
}
