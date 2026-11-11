import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../shared/widgets/plaza_avatar.dart';
import '../../shared/widgets/plaza_empty_state.dart';

import 'package:google_fonts/google_fonts.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/app_colors.dart';
import '../../core/theme/campus_colors.dart';
import '../../core/theme/campus_typography.dart';
import '../../core/theme/campus_spacing.dart';
import '../../core/theme/campus_shadows.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'providers/chat_provider.dart';
import 'repositories/chat_repository.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  String _searchQuery = '';
  String _filterType = 'All'; // All, housing, marketplace
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _showSupportSheet(BuildContext context, PlazaThemeExtension plaza, bool isDark, String campusShortName) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: plaza.accent.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.headset_mic_rounded, color: plaza.accent, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Plaza Campus Help Desk',
                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
                      ),
                      Text(
                        '$campusShortName Student & Host Assistance',
                        style: TextStyle(fontSize: 12, color: plaza.textSecondary),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.chat_bubble_outline_rounded, color: Colors.green),
                ),
                title: const Text('Direct WhatsApp Hotline', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: Text('Chat with a $campusShortName student ambassador for urgent support', style: const TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                onTap: () async {
                  Navigator.pop(ctx);
                  final text = Uri.encodeComponent(
                    'Hello Plaza Support Team ($campusShortName), I need assistance regarding my campus account/chats on Plaza.',
                  );
                  final uri = Uri.parse('https://wa.me/2348140007529?text=$text');
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.blue.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.shield_outlined, color: Colors.blue),
                ),
                title: const Text('Safety & Anti-Scam Guide', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                subtitle: const Text('Read our campus safe-trading rules & tips', style: TextStyle(fontSize: 12)),
                trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
                onTap: () {
                  Navigator.pop(ctx);
                  _showSafetyGuideDialog(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSafetyGuideDialog(BuildContext context) {
    final plaza = context.plaza;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: plaza.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.shield_rounded, color: Colors.blue),
            SizedBox(width: 8),
            Text('Campus Safety Rules', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _safetyTip('1. No Advance Inspection Fees', 'Never send money to "book an inspection" before viewing a hostel in person.'),
            const SizedBox(height: 10),
            _safetyTip('2. Meet at Campus Landmarks', 'Always meet buyers & sellers during daylight at public locations (Main Gate, Library, Student Union).'),
            const SizedBox(height: 10),
            _safetyTip('3. Inspect Items First', 'Test electronics and thoroughly inspect items before making any payment.'),
            const SizedBox(height: 10),
            _safetyTip('4. Report Suspicious Activity', 'Use the in-app Report button immediately if an account behaves suspiciously.'),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: plaza.accent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Understood'),
          ),
        ],
      ),
    );
  }

  Widget _safetyTip(String title, String body) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        const SizedBox(height: 2),
        Text(body, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final user = ref.watch(authUserProvider).value;
    final activeCampus = ref.watch(activeCampusProvider);

    if (user == null) {
      return Scaffold(
        backgroundColor: plaza.bg,
        appBar: AppBar(
          title: Text(
            'Chats',
            style: GoogleFonts.instrumentSerif(
              fontSize: 32,
              fontWeight: FontWeight.w400,
              color: isDark ? Colors.white : const Color(0xFF1C1917),
            ),
          ),
          backgroundColor: plaza.bg,
          elevation: 0,
        ),
        body: Center(
          child: PlazaEmptyState(
            icon: Icons.chat_bubble_outline_rounded,
            title: 'Sign in to access Chats',
            subtitle: 'Log in to securely message hostel caretakers, student sellers, and campus peers.',
            actionLabel: 'Sign In',
            actionIcon: Icons.login_rounded,
            onAction: () => context.push('/signin'),
          ),
        ),
      );
    }

    final conversationsState = ref.watch(enrichedConversationsProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        title: Text(
          'Chats',
          style: GoogleFonts.instrumentSerif(
            fontSize: 32,
            fontWeight: FontWeight.w400,
            color: isDark ? Colors.white : const Color(0xFF1C1917),
          ),
        ),
        elevation: 0,
        backgroundColor: plaza.bg,
        scrolledUnderElevation: 0,
        centerTitle: false,
        actions: [
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: plaza.borderColor),
              ),
              child: Icon(
                Icons.mode_edit_outline_rounded,
                size: 18,
                color: isDark ? Colors.white : const Color(0xFF1C1917),
              ),
            ),
            tooltip: 'New Message',
            onPressed: () {
              HapticFeedback.lightImpact();
              _showSupportSheet(context, plaza, isDark, activeCampus.shortName);
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // ── Search Bar ──
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? CampusColors.surfaceDark : CampusColors.surface,
                borderRadius: BorderRadius.circular(CampusRadius.xl),
                border: Border.all(
                  color: isDark ? CampusColors.borderDark : CampusColors.border,
                ),
                boxShadow: isDark ? CampusShadows.none : CampusShadows.cardLight,
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded, size: 20, color: CampusColors.amber),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      onChanged: (val) {
                        _debounce?.cancel();
                        _debounce = Timer(const Duration(milliseconds: 300), () {
                          setState(() => _searchQuery = val.trim().toLowerCase());
                        });
                      },
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Search conversations...',
                        hintStyle: TextStyle(
                          color: plaza.textSecondary,
                          fontSize: 13,
                        ),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  if (_searchQuery.isNotEmpty)
                    GestureDetector(
                      onTap: () => setState(() => _searchQuery = ''),
                      child: Icon(Icons.close_rounded, size: 16, color: plaza.textSecondary),
                    ),
                ],
              ),
            ),
          ),

          // ── Pill Filter Chips (Verdant spec: All, Marketplace, Housing) ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Row(
              children: [
                _buildVerdantChip('All', 'All', isDark, plaza),
                const SizedBox(width: 8),
                _buildVerdantChip('Marketplace', 'marketplace', isDark, plaza),
                const SizedBox(width: 8),
                _buildVerdantChip('Housing', 'housing', isDark, plaza),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // ── Pinned Plaza Support Row (Verdant Spec) ──
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                HapticFeedback.lightImpact();
                _showSupportSheet(context, plaza, isDark, activeCampus.shortName);
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFBF3),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: plaza.accent.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.push_pin_rounded, size: 12, color: plaza.accent),
                        const SizedBox(width: 4),
                        Text(
                          'Pinned',
                          style: TextStyle(
                            color: plaza.accent,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Stack(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: plaza.accent.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                                border: Border.all(color: plaza.accent.withValues(alpha: 0.4)),
                              ),
                              child: Center(
                                child: Text(
                                  'P',
                                  style: TextStyle(
                                    color: plaza.accent,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    fontFamily: GoogleFonts.instrumentSerif().fontFamily,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF16A34A),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: plaza.bg, width: 2),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Plaza Support',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                  Text(
                                    'Online',
                                    style: TextStyle(fontSize: 11, color: plaza.accent, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Hi there! How can we help you today?',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: plaza.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // ── Conversations List ──
          Expanded(
            child: conversationsState.when(
              data: (conversations) {
                final filtered = conversations.where((enrichedConv) {
                  final conv = enrichedConv.conversation;
                  final matchesFilter = _filterType == 'All' || conv.listingType == _filterType;
                  return matchesFilter;
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(AppSpacing.xxl),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 56,
                            color: plaza.textSecondary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'No messages yet',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Inquire on a house or item to start chatting.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: plaza.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(0, AppSpacing.sm, 0, 100),
                  itemCount: filtered.length,
                  separatorBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.only(left: 88.0, right: 20.0),
                    child: Divider(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                      height: 1,
                    ),
                  ),
                  itemBuilder: (context, index) {
                    final enrichedConv = filtered[index];
                    return _ModernConversationTile(enrichedConversation: enrichedConv, searchQuery: _searchQuery);
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(
                child: Text('Error: $err', style: TextStyle(color: theme.colorScheme.error)),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          HapticFeedback.lightImpact();
          _showSupportSheet(context, plaza, isDark, activeCampus.shortName);
        },
        backgroundColor: plaza.accent,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        elevation: 3,
        child: const Icon(Icons.chat_bubble_outline_rounded, size: 24),
      ),
    );
  }

  Widget _buildVerdantChip(String label, String type, bool isDark, PlazaThemeExtension plaza) {
    final isSelected = _filterType == type;
    final border = isDark ? CampusColors.borderDark : CampusColors.border;
    final surface = isDark ? CampusColors.surfaceDark : CampusColors.surface;
    final textSecondary = isDark ? CampusColors.textSecondaryDark : CampusColors.textSecondary;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _filterType = type);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? CampusColors.amber : surface,
          borderRadius: BorderRadius.circular(CampusRadius.full),
          border: Border.all(
            color: isSelected ? CampusColors.amber : border,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: CampusTextStyles.labelMD(
            color: isSelected ? CampusColors.onAmber : textSecondary,
          ),
        ),
      ),
    );
  }
}

class _ModernConversationTile extends ConsumerWidget {
  final EnrichedConversation enrichedConversation;
  final String searchQuery;

  const _ModernConversationTile({
    required this.enrichedConversation,
    required this.searchQuery,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;

    final conversation = enrichedConversation.conversation;
    final otherUserProfile = enrichedConversation.otherUser;
    final listingInfo = enrichedConversation.listingInfo;
    final lastMessage = enrichedConversation.lastMessage;

    String timeText = '';
    if (conversation.lastMessageAt != null) {
      final now = DateTime.now();
      final localTime = conversation.lastMessageAt!.toLocal();
      if (now.difference(localTime).inDays == 0 && now.day == localTime.day) {
        timeText = DateFormat.jm().format(localTime);
      } else if (now.difference(localTime).inDays < 7) {
        timeText = DateFormat.E().format(localTime);
      } else {
        timeText = DateFormat.MMMd().format(localTime);
      }
    }

    final otherName = otherUserProfile != null ? (otherUserProfile['full_name'] as String? ?? 'Plaza User') : 'Plaza User';

    // Search query match
    if (searchQuery.isNotEmpty &&
        !otherName.toLowerCase().contains(searchQuery) &&
        !(listingInfo?.title.toLowerCase().contains(searchQuery) ?? false)) {
      return const SizedBox.shrink();
    }

    final isHousing = conversation.listingType == 'housing';

    Widget lastMsgSnippetWidget = Text(
      'New conversation started',
      style: TextStyle(color: plaza.textSecondary, fontSize: 13),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    if (lastMessage != null) {
      final msg = lastMessage;
      String text = msg.content;
      IconData? icon;

      if (msg.content.startsWith('[AUDIO:')) {
        icon = Icons.mic_rounded;
        text = 'Voice note';
      } else if (msg.content.startsWith('[OFFER:')) {
        icon = Icons.local_offer_rounded;
        text = 'Offer made';
      } else if (msg.content.startsWith('[COUNTER:')) {
        icon = Icons.swap_horiz_rounded;
        text = 'Counter offer';
      } else if (msg.content.startsWith('[ACCEPT:')) {
        icon = Icons.check_circle_rounded;
        text = 'Offer accepted';
      } else if (msg.content.startsWith('[DECLINE:')) {
        icon = Icons.cancel_rounded;
        text = 'Offer declined';
      } else if (msg.content.startsWith('[IMAGE:')) {
        icon = Icons.photo_camera_rounded;
        text = 'Photo attachment';
      } else if (msg.content.startsWith('[MEETUP:')) {
        icon = Icons.location_on_rounded;
        text = 'Meetup proposed';
      }

      final isUnread = !msg.isRead;
      final color = plaza.textSecondary;

      if (icon != null) {
        lastMsgSnippetWidget = Row(
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: color,
                  fontSize: 13,
                  fontWeight: isUnread ? FontWeight.w700 : FontWeight.normal,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );
      } else {
        lastMsgSnippetWidget = Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: isUnread ? FontWeight.w700 : FontWeight.normal,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      }
    } else if (conversation.lastMessageAt != null) {
      lastMsgSnippetWidget = Text(
        'Tap to view messages',
        style: TextStyle(color: plaza.textSecondary, fontSize: 13),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    return Dismissible(
      key: ValueKey(conversation.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: AppSpacing.xxl),
        color: Colors.red.shade400,
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 28),
      ),
      confirmDismiss: (direction) async {
        return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete Conversation'),
            content: const Text('Are you sure you want to delete this chat thread?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
      },
      onDismissed: (_) async {
        await ref.read(chatRepositoryProvider).deleteConversation(conversation.id);
        ref.invalidate(userConversationsStreamProvider);
      },
      child: InkWell(
        onTap: () => context.push('/chat/${conversation.id}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.md),
          child: Row(
            children: [
              // ── Avatar & Listing type micro-badge ──
              Stack(
                children: [
                  PlazaAvatar(
                    avatarUrl: otherUserProfile != null ? otherUserProfile['avatar_url'] as String? : null,
                    name: otherName,
                    radius: 26,
                    isVerified: (otherUserProfile != null && otherUserProfile['is_verified'] == true),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: isHousing ? Colors.blue.shade600 : Colors.orange.shade600,
                        shape: BoxShape.circle,
                        border: Border.all(color: plaza.bg, width: 2),
                      ),
                      child: Icon(
                        isHousing ? Icons.house_rounded : Icons.shopping_bag_rounded,
                        size: 10,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: AppSpacing.lg),

              // ── User name, Listing subtitle & snippet ──
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            otherName,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (timeText.isNotEmpty)
                          Text(
                            timeText,
                            style: TextStyle(
                              color: plaza.textSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),

                    // Attached listing pill
                    if (listingInfo != null) ...[
                      Row(
                        children: [
                          Icon(
                            isHousing ? Icons.apartment_rounded : Icons.inventory_2_rounded,
                            size: 13,
                            color: isHousing ? AppColors.info : AppColors.warning,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              listingInfo.title,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: isHousing ? Colors.blue.shade400 : Colors.orange.shade400,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                    ],

                    // Real Last message snippet
                    lastMsgSnippetWidget,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
