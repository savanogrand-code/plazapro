import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:plaza/features/profile/screens/public_profile_screen.dart';
import 'package:plaza/shared/widgets/universal_share_sheet.dart';
import '../../core/utils/cloudinary_url_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'providers/chat_provider.dart';
import 'repositories/chat_repository.dart';
import 'models/chat_model.dart';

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final user = ref.watch(authUserProvider).value;

    if (user == null) {
      return Scaffold(
        backgroundColor: plaza.bg,
        appBar: AppBar(title: const Text('Messages')),
        body: const Center(child: Text('Please log in to view messages.')),
      );
    }

    final conversationsState = ref.watch(userConversationsStreamProvider);

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        title: const Text(
          'Messages',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
        elevation: 0,
        backgroundColor: plaza.bg,
        centerTitle: false,
      ),
      body: Column(
        children: [
          // ── Search & Filter Bar ──
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 20, color: isDark ? Colors.white54 : Colors.black54),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      onChanged: (val) {
                        _debounce?.cancel();
                        _debounce = Timer(const Duration(milliseconds: 300), () {
                          setState(() => _searchQuery = val.trim().toLowerCase());
                        });
                      },
                      style: const TextStyle(fontSize: 15),
                      decoration: InputDecoration(
                        hintText: 'Search conversations...',
                        hintStyle: TextStyle(
                          color: isDark ? Colors.white38 : Colors.black38,
                          fontSize: 14,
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
                      child: Icon(Icons.close_rounded, size: 16, color: isDark ? Colors.white54 : Colors.black54),
                    ),
                ],
              ),
            ),
          ),

          // ── Filter Chips ──
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildFilterChip('All', null, 'All', isDark),
                const SizedBox(width: AppSpacing.sm),
                _buildFilterChip('Housing', Icons.house_rounded, 'housing', isDark),
                const SizedBox(width: AppSpacing.sm),
                _buildFilterChip('Marketplace', Icons.storefront_rounded, 'marketplace', isDark),
                const SizedBox(width: AppSpacing.sm),
                _buildFilterChip('Roommates', Icons.people_rounded, 'roommates', isDark),
                const SizedBox(width: AppSpacing.sm),
                _buildFilterChip('Services', Icons.handyman_rounded, 'services', isDark),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Divider(height: 1, color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),

          // ── Conversations List ──
          Expanded(
            child: conversationsState.when(
              data: (conversations) {
                final filtered = conversations.where((conv) {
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
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  itemCount: filtered.length,
                  separatorBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.only(left: 88.0, right: 20.0),
                    child: Divider(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                      height: 1,
                    ),
                  ),
                  itemBuilder: (context, index) {
                    final conv = filtered[index];
                    return _ModernConversationTile(conversation: conv, searchQuery: _searchQuery);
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
    );
  }

  Widget _buildFilterChip(String label, IconData? icon, String type, bool isDark) {
    final isSelected = _filterType == type;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _filterType = type);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? Colors.white : Colors.black)
              : (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 16,
                color: isSelected
                    ? (isDark ? Colors.black : Colors.white)
                    : (isDark ? Colors.white70 : Colors.black87),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isSelected
                    ? (isDark ? Colors.black : Colors.white)
                    : (isDark ? Colors.white70 : Colors.black87),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModernConversationTile extends ConsumerWidget {
  final Conversation conversation;
  final String searchQuery;

  const _ModernConversationTile({
    required this.conversation,
    required this.searchQuery,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;

    final currentUser = ref.watch(authUserProvider).value;
    final otherUserId = conversation.participant1 == currentUser?.id
        ? conversation.participant2
        : conversation.participant1;

    final otherUserProfileAsync = ref.watch(userProfileByIdProvider(otherUserId));
    final listingInfoAsync = ref.watch(conversationListingInfoProvider(conversation.id));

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

    final otherName = otherUserProfileAsync.value?.fullName ?? 'Plaza User';

    // Search query match
    if (searchQuery.isNotEmpty &&
        !otherName.toLowerCase().contains(searchQuery) &&
        !(listingInfoAsync.value?.title.toLowerCase().contains(searchQuery) ?? false)) {
      return const SizedBox.shrink();
    }

    final isHousing = conversation.listingType == 'housing';
    final lastMsgAsync = ref.watch(conversationLastMessageProvider(conversation.id));

    Widget lastMsgSnippetWidget = Text(
      'New conversation started',
      style: TextStyle(color: plaza.textSecondary, fontSize: 13),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    if (lastMsgAsync.value != null) {
      final msg = lastMsgAsync.value!;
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
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.15),
                    backgroundImage: otherUserProfileAsync.value?.avatarUrl != null
                        ? CachedNetworkImageProvider(CloudinaryUrl.avatar(otherUserProfileAsync.value!.avatarUrl!))
                        : null,
                    child: otherUserProfileAsync.value?.avatarUrl == null
                        ? Text(
                            otherName.isNotEmpty ? otherName.substring(0, 1).toUpperCase() : 'U',
                            style: TextStyle(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w900,
                              fontSize: 20,
                            ),
                          )
                        : null,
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
                    if (listingInfoAsync.value != null) ...[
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
                              listingInfoAsync.value!.title,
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
