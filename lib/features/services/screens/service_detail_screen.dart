import 'package:flutter/material.dart';
import '../../../core/utils/cloudinary_url_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/features/chat/providers/chat_provider.dart';
import 'package:plaza/shared/widgets/universal_share_sheet.dart';
import 'package:plaza/shared/widgets/plaza_button.dart';
import 'package:plaza/shared/widgets/guest_prompt_sheet.dart';
import '../../../core/constants/app_constants.dart';
import '../models/service_model.dart';

class ServiceDetailScreen extends ConsumerStatefulWidget {
  final CampusService service;

  const ServiceDetailScreen({super.key, required this.service});

  @override
  ConsumerState<ServiceDetailScreen> createState() => _ServiceDetailScreenState();
}

class _ServiceDetailScreenState extends ConsumerState<ServiceDetailScreen> {
  int _currentPhotoIndex = 0;
  ServicePackageTier? _selectedTier;

  @override
  void initState() {
    super.initState();
    if (widget.service.packages.isNotEmpty) {
      _selectedTier = widget.service.packages.first;
    }
  }

  Future<void> _launchWhatsApp(String selectedPackage) async {
    final profile = ref.read(userProfileProvider).value;
    final senderName = profile?.fullName ?? 'Campus Student';

    final text = Uri.encodeComponent(
      'Hello ${widget.service.providerName}!\n'
      'I found your service *"${widget.service.title}"* on Plaza App.\n'
      'Package: *$selectedPackage*\n'
      'My Name: $senderName\n\n'
      'Are you available for a booking this week?',
    );

    String cleanPhone = widget.service.whatsapp.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPhone.startsWith('0')) cleanPhone = '234${cleanPhone.substring(1)}';
    if (cleanPhone.isEmpty || cleanPhone == '234000000000' || cleanPhone == '0000000000') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Provider WhatsApp contact number is not yet available.')),
        );
      }
      return;
    }
    final uri = Uri.parse('https://wa.me/$cleanPhone?text=$text');

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not launch WhatsApp for ${widget.service.phone}')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    final photos = widget.service.portfolioPhotos.isNotEmpty
        ? widget.service.portfolioPhotos
        : ['https://images.unsplash.com/photo-1521737604893-d14cc237f11d?w=800'];

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        backgroundColor: plaza.bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.canPop() ? context.pop() : context.go('/services'),
        ),
        title: Text(
          widget.service.title,
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'Share Service',
            onPressed: () {
              HapticFeedback.lightImpact();
              UniversalShareSheet.show(
                context,
                title: widget.service.title,
                subtitle: 'by ${widget.service.providerName} • Starts ₦${NumberFormat("#,##0").format(widget.service.startingPrice)}',
                categoryLabel: 'Freelance Service',
                categoryColor: Colors.teal,
                imageUrl: widget.service.portfolioPhotos.isNotEmpty ? widget.service.portfolioPhotos.first : null,
                deepLink: '${AppConstants.webAppUrl}/services/${widget.service.id}',
                shareText: 'Book "${widget.service.title}" by ${widget.service.providerName} on Plaza Campus Hub: ${AppConstants.webAppUrl}/services/${widget.service.id}',
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          // ── Portfolio Photo Carousel ──
          Stack(
            children: [
              Container(
                height: 220,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: Colors.grey.shade900,
                ),
                clipBehavior: Clip.antiAlias,
                child: PageView.builder(
                  itemCount: photos.length,
                  onPageChanged: (idx) => setState(() => _currentPhotoIndex = idx),
                  itemBuilder: (context, idx) => CachedNetworkImage(
  imageUrl: CloudinaryUrl.detail(photos[idx]),
  memCacheWidth: 800, fit: BoxFit.cover, width: double.infinity,
  placeholder: (context, url) => Container(
    color: Colors.grey.shade200,
    child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
  ),
  errorWidget: (context, url, error) => Container(
    color: Colors.grey.shade300,
    child: const Center(child: Icon(Icons.broken_image_rounded, color: Colors.grey)),
  ),
),
                ),
              ),
              if (photos.length > 1)
                Positioned(
                  bottom: 12,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      photos.length,
                      (idx) => Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _currentPhotoIndex == idx
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                  ),
                ),
              // Category tag
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Icon(widget.service.category.icon, size: 13, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        widget.service.category.displayName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── Title & Price Header ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  widget.service.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                    height: 1.25,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Starts at',
                    style: TextStyle(fontSize: 11, color: plaza.textSecondary),
                  ),
                  Text(
                    currencyFormatter.format(widget.service.startingPrice),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: plaza.accent,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Rating and Delivery Info Row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.star_rounded, size: 16, color: Colors.amber),
                    const SizedBox(width: 4),
                    Text(
                      widget.service.reviewCount > 0
                          ? '${widget.service.rating.toStringAsFixed(1)} (${widget.service.reviewCount} client reviews)'
                          : 'New Campus Provider',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  widget.service.deliveryTypeLabel,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11, color: Colors.blue),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── Student Provider Profile Card ──
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: plaza.accent.withValues(alpha: 0.15),
                  backgroundImage: widget.service.providerAvatar != null
                      ? CachedNetworkImageProvider(CloudinaryUrl.avatar(widget.service.providerAvatar!))
                      : null,
                  child: widget.service.providerAvatar == null
                      ? Text(
                          widget.service.providerName.substring(0, 1).toUpperCase(),
                          style: TextStyle(
                            color: plaza.accent,
                            fontWeight: FontWeight.w900,
                            fontSize: 20,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              widget.service.providerName,
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (widget.service.isProviderVerified) ...[
                            const SizedBox(width: 4),
                            const Icon(Icons.verified_rounded, size: 16, color: Colors.blue),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.service.department ?? widget.service.faculty ?? "Campus Specialist"} • ${widget.service.location}',
                        style: TextStyle(
                          fontSize: 12,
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
          ),
          const SizedBox(height: 20),

          // ── Service Description & Portfolio ──
          Text(
            'About This Service',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: plaza.accent),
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
            child: Text(
              widget.service.description,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.4, fontSize: 14),
            ),
          ),
          const SizedBox(height: 20),

          // ── Package Tiers & Pricing ──
          if (widget.service.packages.isNotEmpty) ...[
            Text(
              'Select Service Package',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: plaza.accent),
            ),
            const SizedBox(height: 10),
            ...widget.service.packages.map((pkg) {
              final isSel = _selectedTier?.title == pkg.title;

              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedTier = pkg);
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isSel
                        ? plaza.accent.withValues(alpha: 0.12)
                        : (isDark ? Colors.white.withValues(alpha: 0.04) : Colors.white),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSel
                          ? plaza.accent
                          : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
                      width: isSel ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isSel ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                        color: isSel ? plaza.accent : Colors.grey,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              pkg.title,
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                            ),
                            if (pkg.description.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                pkg.description,
                                style: TextStyle(fontSize: 12, color: plaza.textSecondary),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Text(
                        currencyFormatter.format(pkg.price),
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 20),
          ],

          // ── Action Buttons: WhatsApp & In-App Chat ──
          PlazaButton(
            label: 'Book via WhatsApp (${_selectedTier != null ? currencyFormatter.format(_selectedTier!.price) : currencyFormatter.format(widget.service.startingPrice)})',
            icon: Icons.chat_bubble_rounded,
            padding: const EdgeInsets.symmetric(vertical: 16),
            onPressed: () {
              HapticFeedback.mediumImpact();
              final pkgTitle = _selectedTier?.title ?? 'Standard Booking';
              _launchWhatsApp(pkgTitle);
            },
          ),
          const SizedBox(height: 12),

          PlazaButton(
            label: 'Message Provider in App',
            icon: Icons.forum_outlined,
            variant: PlazaButtonVariant.secondary,
            padding: const EdgeInsets.symmetric(vertical: 14),
            onPressed: () async {
              HapticFeedback.mediumImpact();
              final currentUserId = ref.read(authUserProvider).value?.id;
              if (currentUserId == null) {
                GuestPromptSheet.show(
                  context,
                  actionTitle: 'Sign in to Message Service Provider',
                  message: 'Sign in or create an account to chat with verified campus service providers.',
                );
                return;
              }

              final convId = await ref
                  .read(startChatControllerProvider.notifier)
                  .startChat(
                    listingId: widget.service.id,
                    listingType: 'service',
                    ownerId: widget.service.providerId,
                  );

              if (convId != null && context.mounted) {
                context.push('/chat/$convId', extra: widget.service.providerName);
              }
            },
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
