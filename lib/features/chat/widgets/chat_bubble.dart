import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:plaza/core/utils/cloudinary_url_helper.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/features/chat/widgets/audio_bubble.dart';
import 'package:plaza/features/chat/models/chat_model.dart';

class ChatBubble extends StatelessWidget {
  final ChatMessage msg;
  final bool isMe;
  final Function(String) onSendMessage;
  final Function(String) onShowImage;

  const ChatBubble({
    super.key,
    required this.msg,
    required this.isMe,
    required this.onSendMessage,
    required this.onShowImage,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final plaza = context.plaza;

    final isOffer = msg.content.startsWith('[OFFER:') && msg.content.endsWith(']');
    final offerAmount = isOffer ? msg.content.substring(7, msg.content.length - 1) : null;

    final isMeetup = msg.content.startsWith('[MEETUP:') && msg.content.endsWith(']');
    final meetupLoc = isMeetup ? msg.content.substring(8, msg.content.length - 1) : null;

    final isAudio = msg.content.startsWith('[AUDIO:http') && msg.content.endsWith(']');
    final audioUrl = isAudio ? msg.content.substring(7, msg.content.length - 1) : null;

    final isMedia = msg.content.startsWith('[MEDIA:') && msg.content.endsWith(']');
    final mediaUrl = isMedia ? msg.content.substring(7, msg.content.length - 1) : null;

    final isInquiry = msg.content.startsWith('[INQUIRY:') && msg.content.endsWith(']');
    final inquiryParts = isInquiry ? msg.content.substring(9, msg.content.length - 1).split('|') : null;

    final isSafetyFlagged = msg.content.startsWith('[SAFETY_FLAG] ');
    final cleanContent = isSafetyFlagged ? msg.content.substring(14) : msg.content;

    Widget bubbleContent;

    if (isOffer) {
      bubbleContent = Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isMe ? plaza.accent : (isDark ? Colors.white12 : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.local_offer_rounded, color: isMe ? Colors.white : plaza.accent, size: 18),
                const SizedBox(width: 6),
                Text(
                  isMe ? 'You made an offer' : 'Offer received',
                  style: TextStyle(
                    color: isMe ? Colors.white70 : plaza.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '₦$offerAmount',
              style: TextStyle(
                color: isMe ? Colors.white : (isDark ? Colors.white : Colors.black),
                fontSize: 24,
                fontWeight: FontWeight.w900,
              ),
            ),
            if (!isMe) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ElevatedButton(
                    onPressed: () => onSendMessage('Offer Accepted! 🎉 Let\'s finalize meetup.'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Accept', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () => onSendMessage('Sorry, I cannot accept this offer.'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      side: const BorderSide(color: Colors.redAccent),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Decline'),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    } else if (isMeetup) {
      bubbleContent = Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isMe ? plaza.accent : (isDark ? Colors.white12 : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isMe ? Colors.white24 : Colors.blue.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.location_on_rounded, color: isMe ? Colors.white : Colors.blue, size: 20),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Proposed Campus Meetup',
                  style: TextStyle(
                    color: isMe ? Colors.white70 : plaza.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  meetupLoc!,
                  style: TextStyle(
                    color: isMe ? Colors.white : (isDark ? Colors.white : Colors.black87),
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    } else if (isAudio && audioUrl != null) {
      bubbleContent = AudioBubble(url: audioUrl, isMe: isMe);
    } else if (isMedia && mediaUrl != null) {
      bubbleContent = GestureDetector(
        onTap: () => onShowImage(mediaUrl),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Image.network(mediaUrl, height: 180, width: 220, fit: BoxFit.cover),
        ),
      );
    } else if (isInquiry && inquiryParts != null && inquiryParts.length >= 4) {
      final inqType = inquiryParts[0];
      final inqId = inquiryParts[1];
      final inqTitle = inquiryParts[2];
      final inqPrice = inquiryParts[3];
      final inqPhoto = inquiryParts.length > 4 ? inquiryParts[4] : null;

      bubbleContent = GestureDetector(
        onTap: () {
          if (inqType == 'housing') {
            context.push('/listing/$inqId');
          } else {
            context.push('/marketplace/$inqId');
          }
        },
        child: Container(
          width: 250,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark
                  ? Colors.white12
                  : Colors.black.withValues(alpha: 0.08),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (inqPhoto != null && inqPhoto.isNotEmpty && inqPhoto != 'null')
                CachedNetworkImage(
                  imageUrl: CloudinaryUrl.thumbnail(inqPhoto),
                  memCacheWidth: 400,
                  height: 125,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    height: 125,
                    color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
                    child: const Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                  errorWidget: (context, url, error) => Container(
                    height: 125,
                    color: isDark ? Colors.grey.shade900 : Colors.grey.shade300,
                    child: const Center(
                      child: Icon(Icons.broken_image_rounded, color: Colors.grey),
                    ),
                  ),
                )
              else
                Container(
                  height: 100,
                  width: double.infinity,
                  color: plaza.accent.withValues(alpha: 0.1),
                  child: Icon(
                    inqType == 'housing'
                        ? Icons.apartment_rounded
                        : Icons.shopping_bag_rounded,
                    size: 38,
                    color: plaza.accent,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: plaza.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            inqType == 'housing'
                                ? Icons.home_rounded
                                : Icons.storefront_rounded,
                            size: 12,
                            color: plaza.accent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            inqType == 'housing'
                                ? 'Housing Inquiry'
                                : 'Marketplace Item',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: plaza.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      inqTitle,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      inqPrice,
                      style: TextStyle(
                        color: plaza.accent,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : const Color(0xFFF6EFE6),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'View Listing',
                            style: TextStyle(
                              color: isDark ? Colors.white : const Color(0xFF2C2219),
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 13,
                            color: isDark ? Colors.white : const Color(0xFF2C2219),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      bubbleContent = Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          color: isMe
              ? plaza.accent
              : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.grey.shade100),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(20),
            topRight: const Radius.circular(20),
            bottomLeft: Radius.circular(isMe ? 20 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 20),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isSafetyFlagged) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.shield_rounded, color: Colors.orange.shade900, size: 12),
                    const SizedBox(width: 4),
                    Text(
                      'Pay on Plaza for safety',
                      style: TextStyle(
                        color: Colors.orange.shade900,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Text(
              cleanContent,
              style: TextStyle(
                color: isMe ? Colors.white : (isDark ? Colors.white : Colors.black87),
                fontSize: 15,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  DateFormat.jm().format(msg.createdAt.toLocal()),
                  style: TextStyle(
                    color: isMe ? Colors.white60 : plaza.textSecondary,
                    fontSize: 10,
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  Icon(
                    Icons.done_all_rounded,
                    size: 13,
                    color: msg.isRead ? Colors.lightBlueAccent : Colors.white60,
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          child: bubbleContent,
        ),
      ),
    );
  }
}
