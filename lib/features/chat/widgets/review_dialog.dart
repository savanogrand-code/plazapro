import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:plaza/core/theme/app_theme.dart';
import '../repositories/deal_repository.dart';

class ReviewDialog extends ConsumerStatefulWidget {
  final String dealId;
  final String? listingId;
  final String? listingType;
  final String reviewerId;
  final String revieweeId;
  final String revieweeName;

  const ReviewDialog({
    super.key,
    required this.dealId,
    this.listingId,
    this.listingType = 'marketplace',
    required this.reviewerId,
    required this.revieweeId,
    required this.revieweeName,
  });

  static Future<void> show(
    BuildContext context, {
    required String dealId,
    String? listingId,
    String? listingType,
    required String reviewerId,
    required String revieweeId,
    required String revieweeName,
  }) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => ReviewDialog(
        dealId: dealId,
        listingId: listingId,
        listingType: listingType,
        reviewerId: reviewerId,
        revieweeId: revieweeId,
        revieweeName: revieweeName,
      ),
    );
  }

  @override
  ConsumerState<ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends ConsumerState<ReviewDialog> {
  int _rating = 5;
  final _commentController = TextEditingController();
  bool _isSubmitting = false;
  final List<String> _selectedTags = [];

  static const _quickTags = [
    '✨ Item as described',
    '⚡ Fast responder',
    '🤝 Friendly & polite',
    '⏱️ On time meetup',
    '🏷️ Fair price',
  ];

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submitReview() async {
    setState(() => _isSubmitting = true);
    try {
      final tagsText = _selectedTags.isNotEmpty ? '\n\nTags: ${_selectedTags.join(', ')}' : '';
      final fullComment = '${_commentController.text.trim()}$tagsText'.trim();

      await ref.read(dealRepositoryProvider).submitReview(
        dealId: widget.dealId,
        listingId: widget.listingId,
        listingType: widget.listingType,
        reviewerId: widget.reviewerId,
        revieweeId: widget.revieweeId,
        rating: _rating,
        comment: fullComment.isNotEmpty ? fullComment : null,
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🎉 Thank you for rating! Review submitted.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to submit review: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final plaza = context.plaza;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: plaza.bg,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.star_rounded, size: 36, color: Colors.amber),
            ),
            const SizedBox(height: 16),
            Text(
              'Rate ${widget.revieweeName}',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              'How was your campus transaction experience?',
              style: TextStyle(fontSize: 13, color: plaza.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),

            // Star Selector
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (index) {
                final starNum = index + 1;
                final isSelected = starNum <= _rating;
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _rating = starNum);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(
                      isSelected ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 38,
                      color: isSelected ? Colors.amber : Colors.grey.shade400,
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 16),

            // Quick tags
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _quickTags.map((tag) {
                final isChosen = _selectedTags.contains(tag);
                return ChoiceChip(
                  label: Text(tag, style: TextStyle(fontSize: 11, fontWeight: isChosen ? FontWeight.bold : FontWeight.normal)),
                  selected: isChosen,
                  onSelected: (selected) {
                    HapticFeedback.lightImpact();
                    setState(() {
                      if (selected) {
                        _selectedTags.add(tag);
                      } else {
                        _selectedTags.remove(tag);
                      }
                    });
                  },
                  selectedColor: plaza.accent.withValues(alpha: 0.2),
                  backgroundColor: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                  labelStyle: TextStyle(color: isChosen ? plaza.accent : (isDark ? Colors.white70 : Colors.black87)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Comment textfield
            TextField(
              controller: _commentController,
              maxLines: 3,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: 'Add an optional comment...',
                hintStyle: TextStyle(color: plaza.textSecondary, fontSize: 13),
                filled: true,
                fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.all(14),
              ),
            ),
            const SizedBox(height: 24),

            // Submit & Skip Actions
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                    child: Text('Maybe Later', style: TextStyle(color: plaza.textSecondary)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submitReview,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: plaza.accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    child: _isSubmitting
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Text('Submit Rating ⭐', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
