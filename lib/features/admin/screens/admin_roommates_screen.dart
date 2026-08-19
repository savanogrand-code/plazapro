import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import '../providers/admin_roommates_provider.dart';

class AdminRoommatesScreen extends ConsumerWidget {
  const AdminRoommatesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plaza = context.plaza;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final roommatesAsync = ref.watch(adminRoommatesListProvider);
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        title: const Text('Roommate Requests Moderation', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: roommatesAsync.when(
        data: (requests) {
          if (requests.isEmpty) {
            return const Center(child: Text('No roommate requests found.'));
          }

          return ListView.builder(
            padding: const EdgeInsets.all(AppSpacing.lg),
            itemCount: requests.length,
            itemBuilder: (context, index) {
              final req = requests[index];
              final isClosed = req.status == 'closed';

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.teal.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            (req.hasRoom ? 'Has Room' : 'Room Hunter').toUpperCase(),
                            style: const TextStyle(
                              color: Colors.teal,
                              fontWeight: FontWeight.w900,
                              fontSize: 10,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Budget: ${currencyFormatter.format(req.budgetMax)}',
                          style: TextStyle(color: plaza.accent, fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: (isClosed ? Colors.redAccent : Colors.green).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            req.status.toUpperCase(),
                            style: TextStyle(
                              color: isClosed ? Colors.redAccent : Colors.green,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      req.bioNote.isNotEmpty ? req.bioNote : 'Roommate share request',
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Preferred Area: ${req.preferredLocation} • By ${req.userName}',
                      style: TextStyle(color: plaza.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => context.push('/roommate/${req.id}', extra: req),
                            icon: const Icon(Icons.visibility_outlined, size: 16),
                            label: const Text('View Post', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: isDark ? Colors.white24 : Colors.black12),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          icon: Icon(
                            isClosed ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                            color: isClosed ? Colors.green : Colors.orange,
                            size: 20,
                          ),
                          tooltip: isClosed ? 'Reopen Post' : 'Close Post',
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            ref.read(adminRoommatesControllerProvider.notifier).toggleRequestStatus(req.id, req.status);
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                          tooltip: 'Delete Post',
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            ref.read(adminRoommatesControllerProvider.notifier).deleteRequest(req.id);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error loading roommate requests: $e')),
      ),
    );
  }
}
