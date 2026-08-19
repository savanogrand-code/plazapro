import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/core/theme/app_theme.dart';
import '../providers/roommate_provider.dart';

class MyRoommateRequestsScreen extends ConsumerWidget {
  const MyRoommateRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    final myRequestsAsync = ref.watch(myRoommatesProvider);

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
          'My Roommate Posts 🤝',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'New Roommate Request',
            onPressed: () {
              HapticFeedback.lightImpact();
              context.push('/create-roommate');
            },
          ),
        ],
      ),
      body: myRequestsAsync.when(
        data: (requests) {
          if (requests.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.people_alt_outlined, size: 64, color: plaza.textSecondary),
                    const SizedBox(height: 16),
                    const Text(
                      'No roommate posts yet',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Post an accommodation share or find a study partner to rent a lodge together.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: plaza.textSecondary, fontSize: 14),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: () => context.push('/create-roommate'),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Post Roommate Request'),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: requests.length,
            itemBuilder: (context, idx) {
              final req = requests[idx];
              final isPaired = req.status == 'paired';

              return Container(
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isPaired
                        ? Colors.green.withValues(alpha: 0.4)
                        : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Status Bar & Accommodation Type
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isPaired
                                  ? Colors.green.withValues(alpha: 0.15)
                                  : Colors.blue.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isPaired ? '🤝 Roommate Found / Paired' : '🟢 Active Search',
                              style: TextStyle(
                                color: isPaired ? Colors.green : Colors.blue,
                                fontWeight: FontWeight.w900,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            req.hasRoom ? 'Has Room' : 'Needs Room',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: plaza.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Location & Budget
                      Text(
                        req.preferredLocation,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        req.hasRoom
                            ? 'Rent Share: ${currencyFormatter.format(req.rentSplit)}/yr'
                            : 'Budget: ≤ ${currencyFormatter.format(req.budgetMax)}',
                        style: TextStyle(
                          fontSize: 13,
                          color: plaza.accent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),

                      if (req.bioNote.isNotEmpty) ...[
                        Text(
                          req.bioNote,
                          style: TextStyle(fontSize: 12, color: plaza.textSecondary),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 12),
                      ],

                      const Divider(height: 20),

                      // Actions Row: Toggle Paired / Delete
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                HapticFeedback.lightImpact();
                                final newStatus = isPaired ? 'active' : 'paired';
                                await ref
                                    .read(updateRoommateStatusControllerProvider.notifier)
                                    .updateStatus(req.id, newStatus);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(isPaired
                                          ? 'Search reactivated! 🟢'
                                          : 'Marked as Roommate Found! 🤝'),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              },
                              icon: Icon(
                                isPaired ? Icons.refresh_rounded : Icons.handshake_rounded,
                                size: 16,
                              ),
                              label: Text(
                                isPaired ? 'Reactivate Search' : 'Mark as Paired 🤝',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: isPaired ? null : Colors.green,
                                side: isPaired
                                    ? null
                                    : const BorderSide(color: Colors.green),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20),
                            tooltip: 'Delete Request',
                            onPressed: () {
                              showDialog(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('Delete Roommate Request?'),
                                  content: const Text(
                                      'Are you sure you want to permanently remove this request from the campus feed?'),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text('Cancel'),
                                    ),
                                    TextButton(
                                      onPressed: () async {
                                        Navigator.pop(ctx);
                                        await ref
                                            .read(deleteRoommateRequestControllerProvider.notifier)
                                            .deleteRequest(req.id);
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            const SnackBar(content: Text('Roommate post deleted')),
                                          );
                                        }
                                      },
                                      child: const Text('Delete', style: TextStyle(color: Colors.red)),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
    );
  }
}
