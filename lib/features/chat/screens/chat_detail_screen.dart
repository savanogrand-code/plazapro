import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'dart:io';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/core/config/campus_config.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/shared/widgets/report_bottom_sheet.dart';
import 'package:plaza/shared/widgets/plaza_image.dart';
import 'package:go_router/go_router.dart';
import 'package:plaza/core/services/cloudinary_service.dart';
import 'package:image_picker/image_picker.dart';
import '../providers/chat_provider.dart';
import '../repositories/chat_repository.dart';
import '../widgets/deal_banner_card.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/chat_input_area.dart';
import '../widgets/meetup_proposal_sheet.dart';
import '../providers/deal_provider.dart';
import '../repositories/deal_repository.dart';

class ChatDetailScreen extends ConsumerStatefulWidget {
  final String conversationId;
  final String title;

  const ChatDetailScreen({
    super.key,
    required this.conversationId,
    required this.title,
  });

  @override
  ConsumerState<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends ConsumerState<ChatDetailScreen> {
  final _messageController = TextEditingController();
  late ScrollController _scrollController;
  late final AudioRecorder _audioRecorder;
  bool _isRecording = false;
  bool _isRecordingLocked = false;
  bool _isChatSold = false;
  bool _isSending = false;
  Duration _recordDuration = Duration.zero;
  Timer? _recordTimer;
  double _dragOffset = 0.0;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _audioRecorder = AudioRecorder();
    _messageController.addListener(() {
      if (mounted) setState(() {});
    });

    // Mark messages as read when opening the screen
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final user = ref.read(authUserProvider).value;
      if (user != null) {
        ref
            .read(chatRepositoryProvider)
            .markMessagesAsRead(widget.conversationId, user.id);
      }
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _audioRecorder.dispose();
    _recordTimer?.cancel();
    super.dispose();
  }

  Future<void> _startRecording() async {
    try {
      final hasPerm = await _audioRecorder.hasPermission();
      if (!hasPerm) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Microphone permission is required to send voice notes.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      String filePath = '';
      if (!kIsWeb) {
        final dir = await getTemporaryDirectory();
        filePath =
            '${dir.path}/audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
      }
      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
        ),
        path: filePath,
      );
      setState(() {
        _isRecording = true;
        _isRecordingLocked = false;
        _dragOffset = 0.0;
        _recordDuration = Duration.zero;
      });
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (mounted) {
          setState(() => _recordDuration = Duration(seconds: timer.tick));
        }
      });
    } catch (e) {
      debugPrint("Error starting record: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start recording: $e')),
        );
      }
    }
  }

  Future<void> _pickAndSendImage(ImageSource source) async {
    try {
      final XFile? xfile = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (xfile == null) return;

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Uploading image...')));
      }

      final url = await ref
          .read(chatRepositoryProvider)
          .uploadChatMedia(widget.conversationId, xfile);
      _sendMessage('[MEDIA:$url]', url, 'image');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to upload image: $e')));
      }
    }
  }

  void _showAttachmentSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: const Text('Take Photo'),
              onTap: () {
                Navigator.pop(context);
                _pickAndSendImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Photo Library'),
              onTap: () {
                Navigator.pop(context);
                _pickAndSendImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.location_on_rounded),
              title: const Text('Propose Meetup'),
              onTap: () {
                Navigator.pop(context);
                _showMeetupDialog();
              },
            ),
            ListTile(
              leading: const Icon(Icons.local_offer_rounded),
              title: const Text('Make an Offer'),
              onTap: () {
                Navigator.pop(context);
                _showOfferDialog();
              },
            ),
            ListTile(
              leading: const Icon(Icons.calendar_today_rounded),
              title: const Text('Book Inspection'),
              onTap: () {
                Navigator.pop(context);
                _sendMessage('[INSPECTION_REQUEST]');
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showFullScreenImage(String url) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            iconTheme: const IconThemeData(color: Colors.white),
          ),
          body: Center(
            child: InteractiveViewer(
              child: PlazaImage(
                imageUrl: url,
                fit: BoxFit.contain,
                memCacheWidth: 1200,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _cancelRecording() async {
    try {
      _recordTimer?.cancel();
      await _audioRecorder.stop();
      setState(() {
        _isRecording = false;
        _isRecordingLocked = false;
        _dragOffset = 0.0;
        _recordDuration = Duration.zero;
      });
    } catch (e) {
      debugPrint("Error canceling record: $e");
    }
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) return;
    try {
      _recordTimer?.cancel();
      final path = await _audioRecorder.stop();
      setState(() {
        _isRecording = false;
        _isRecordingLocked = false;
        _dragOffset = 0.0;
      });

      if (path != null) {
        _uploadAndSendAudio(path);
      }
    } catch (e) {
      debugPrint("Error stopping record: $e");
    }
  }

  Future<void> _uploadAndSendAudio(String filePath) async {
    try {
      final ext = kIsWeb ? (filePath.endsWith('.webm') ? 'webm' : 'm4a') : 'm4a';
      final mime = ext == 'webm' ? 'audio/webm' : 'audio/mp4';
      // The folder decides who can open it (storage_privacy.sql)
      final fileName = '${widget.conversationId}/audio_${DateTime.now().millisecondsSinceEpoch}.$ext';
      final client = Supabase.instance.client;
      String? publicUrl;

      // 1. Try Supabase storage first
      try {
        if (kIsWeb) {
          final response = await http.get(Uri.parse(filePath));
          final bytes = response.bodyBytes;
          await client.storage
              .from('chat-media')
              .uploadBinary(
                fileName,
                bytes,
                fileOptions: FileOptions(contentType: mime),
              );
        } else {
          final file = File(filePath);
          await client.storage.from('chat-media').upload(
                fileName,
                file,
                fileOptions: FileOptions(contentType: mime),
              );
        }
        publicUrl = client.storage.from('chat-media').getPublicUrl(fileName);
      } catch (storageError) {
        debugPrint(
          'Supabase storage upload failed, attempting Cloudinary fallback: $storageError',
        );
        // 2. Seamless fallback to Cloudinary
        publicUrl = await CloudinaryService.uploadAudioFile(filePath);
      }

      if (publicUrl != null) {
        _sendMessage('[AUDIO:$publicUrl]');
      } else {
        throw Exception(
          'Could not upload voice note to storage or Cloudinary.',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to send audio: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _sendMessage([
    String? textOverride,
    String? mediaUrl,
    String? mediaType,
  ]) async {
    if (_isSending) return;
    String text = textOverride ?? _messageController.text.trim();
    if (text.isEmpty) return;

    final lowerText = text.toLowerCase();
    if (lowerText.contains('opay') ||
        lowerText.contains('transfer') ||
        lowerText.contains('bank') ||
        lowerText.contains('account')) {
      if (!text.startsWith('[SAFETY_FLAG]')) {
        text = '[SAFETY_FLAG] $text';
      }
    }

    final user = ref.read(authUserProvider).value;
    if (user == null) return;

    setState(() => _isSending = true);
    if (textOverride == null) _messageController.clear();

    try {
      await ref.read(chatRepositoryProvider).sendMessage(
            widget.conversationId,
            user.id,
            text,
            mediaUrl: mediaUrl,
            mediaType: mediaType,
          );
    } catch (e) {
      if (textOverride == null && _messageController.text.isEmpty) {
        _messageController.text = text.replaceFirst('[SAFETY_FLAG] ', '');
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to send message: $e')));
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _showOfferDialog() async {
    final controller = TextEditingController();
    final amount = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Make an Offer',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              labelText: 'Offer Amount',
              prefixText: '₦ ',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            autofocus: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.plaza.accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Send Offer'),
            ),
          ],
        );
      },
    );

    if (amount != null &&
        amount.isNotEmpty &&
        double.tryParse(amount) != null) {
      final parsedAmount = double.parse(amount);
      final user = ref.read(authUserProvider).value;
      final conv = ref
          .read(conversationByIdProvider(widget.conversationId))
          .value;
      final sellerId = ref
          .read(conversationSellerIdProvider(widget.conversationId))
          .value;

      if (user != null && conv != null && sellerId != null) {
        try {
          await ref
              .read(dealRepositoryProvider)
              .createOffer(
                conversationId: widget.conversationId,
                listingId: conv.listingId,
                listingType: conv.listingType,
                buyerId: user.id,
                sellerId: sellerId,
                amount: parsedAmount,
              );
        } catch (e) {
          debugPrint('Error creating structured offer: $e');
        }
      }
      _sendMessage('[OFFER:$amount]');
    }
  }

  Future<void> _showMeetupDialog() async {
    final location = await MeetupProposalSheet.show(context);
    if (location != null) {
      _sendMessage('[MEETUP:$location]');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final activeCampus = ref.watch(activeCampusProvider);
    final spots = CampusConfig.getMeetupSpotsForCampus(activeCampus);
    final currencyFormatter = NumberFormat.currency(
      symbol: '₦',
      decimalDigits: 0,
    );

    final messagesStream = ref.watch(
      chatMessagesStreamProvider(widget.conversationId),
    );
    final currentUser = ref.watch(authUserProvider).value;
    final sellerIdAsync = ref.watch(
      conversationSellerIdProvider(widget.conversationId),
    );
    final isSeller =
        currentUser != null && sellerIdAsync.value == currentUser.id;

    final conversationAsync = ref.watch(
      conversationByIdProvider(widget.conversationId),
    );
    final conversation = conversationAsync.value;
    final otherUserId = conversation != null && currentUser != null
        ? (conversation.participant1 == currentUser.id
              ? conversation.participant2
              : conversation.participant1)
        : null;

    final listingInfoAsync = ref.watch(
      conversationListingInfoProvider(widget.conversationId),
    );

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => context.canPop() ? context.pop() : context.go('/chat'),
        ),
        titleSpacing: 0,
        backgroundColor: plaza.bg,
        elevation: 0,
        title: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (otherUserId != null) {
              HapticFeedback.lightImpact();
              context.push('/public-profile/$otherUserId');
            }
          },
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: theme.colorScheme.primary.withValues(
                  alpha: 0.15,
                ),
                child: Text(
                  widget.title.isNotEmpty
                      ? widget.title.substring(0, 1).toUpperCase()
                      : 'U',
                  style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            widget.title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.verified_rounded,
                          size: 14,
                          color: plaza.accent,
                        ),
                      ],
                    ),
                    const Text(
                      'Tap to view profile • Online',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: Colors.green,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (otherUserId != null)
            IconButton(
              icon: const Icon(
                Icons.report_gmailerrorred_rounded,
                color: Colors.redAccent,
              ),
              onPressed: () {
                ReportBottomSheet.show(
                  context,
                  targetId: otherUserId,
                  targetType: 'user',
                  reportedUserId: otherUserId,
                );
              },
              tooltip: 'Report User',
            ),
          if (isSeller)
            IconButton(
              icon: Icon(
                _isChatSold ? Icons.lock_rounded : Icons.lock_open_rounded,
              ),
              onPressed: () {
                setState(() => _isChatSold = !_isChatSold);
              },
              tooltip: 'Toggle Sold State',
            ),
        ],
      ),
      body: Column(
        children: [
          // ── Pinned Listing Card Header ──
          listingInfoAsync.when(
            data: (info) {
              if (info == null) return const SizedBox.shrink();
              return GestureDetector(
                onTap: () {
                  if (info.type == 'housing') {
                    context.push('/listing/${info.id}');
                  } else {
                    context.push('/marketplace/${info.id}');
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : Colors.white,
                    border: Border(
                      bottom: BorderSide(
                        color: isDark
                            ? Colors.white10
                            : Colors.black.withValues(alpha: 0.06),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: info.photoUrl != null
                              ? PlazaImage(
                                  imageUrl: info.photoUrl,
                                  width: 48,
                                  height: 48,
                                  fit: BoxFit.cover,
                                  memCacheWidth: 120,
                                  category: info.type == 'housing'
                                      ? PlazaImageCategory.housing
                                      : PlazaImageCategory.marketplace,
                                )
                              : Container(
                                  color: isDark
                                      ? Colors.grey.shade900
                                      : Colors.grey.shade200,
                                  child: Icon(
                                    info.type == 'housing'
                                        ? Icons.house_rounded
                                        : Icons.shopping_bag_rounded,
                                    color: Colors.grey,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              info.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              info.priceUnit != null
                                  ? '${currencyFormatter.format(info.price)} / ${info.priceUnit}'
                                  : currencyFormatter.format(info.price),
                              style: TextStyle(
                                color: plaza.accent,
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: isDark ? Colors.white54 : Colors.black45,
                      ),
                    ],
                  ),
                ),
              );
            },
            loading: () => const SizedBox.shrink(),
            error: (_, stack) => const SizedBox.shrink(),
          ),

          // ── Real-Time Structured Deal & Offer Banner ──
          Consumer(
            builder: (context, ref, _) {
              final offerAsync = ref.watch(
                conversationOfferStreamProvider(widget.conversationId),
              );
              return offerAsync.when(
                data: (offer) {
                  if (offer == null || currentUser == null) {
                    return const SizedBox.shrink();
                  }
                  return DealBannerCard(
                    offer: offer,
                    currentUserId: currentUser.id,
                    otherUserName: widget.title,
                  );
                },
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
              );
            },
          ),

          // ── Campus Safety Banner ──
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF231808) : const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isDark ? Colors.amber.shade900.withValues(alpha: 0.5) : const Color(0xFFFDE68A),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark ? Colors.amber.shade900.withValues(alpha: 0.5) : Colors.amber.shade200,
                  ),
                  child: Icon(
                    Icons.shield_rounded,
                    color: isDark ? Colors.amber.shade200 : Colors.orange.shade900,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${activeCampus.shortName} Safe Trading: Meet at verified landmarks and inspect item before payment.',
                    style: TextStyle(
                      color: isDark ? Colors.amber.shade200 : Colors.orange.shade900,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    _showMeetupDialog();
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: (isDark ? Colors.amber.shade900 : Colors.amber.shade300).withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Landmarks',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.amber.shade100 : Colors.orange.shade900,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Messages Feed ──
          Expanded(
            child: messagesStream.when(
              data: (messages) {
                if (messages.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 48,
                          color: plaza.textSecondary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No messages yet. Say hello!',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: plaza.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                final sortedMessages = List.of(messages)
                  ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

                return ListView.builder(
                  controller: _scrollController,
                  reverse: true,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  itemCount: sortedMessages.length,
                  itemBuilder: (context, index) {
                    final msg = sortedMessages[index];
                    final isMe = msg.senderId == currentUser?.id;

                    return ChatBubble(
                      msg: msg,
                      isMe: isMe,
                      onSendMessage: (text) => _sendMessage(text),
                      onShowImage: _showFullScreenImage,
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
            ),
          ),

          // ── Quick Suggestions ──
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                ...spots.take(2).map(
                  (spot) => _buildChip(
                    'Meet at $spot',
                    isDark,
                    isSpecial: true,
                    icon: Icons.place_rounded,
                    onTap: () => _sendMessage('[MEETUP:$spot]'),
                  ),
                ),
                _buildChip(
                  'Choose Landmark',
                  isDark,
                  isSpecial: true,
                  icon: Icons.shield_outlined,
                  onTap: _showMeetupDialog,
                ),
                if (!isSeller) ...[
                  _buildChip(
                    'Make Offer',
                    isDark,
                    isSpecial: true,
                    icon: Icons.local_offer_outlined,
                    onTap: _showOfferDialog,
                  ),
                  _buildChip('Is this available?', isDark),
                  _buildChip('Can I inspect today?', isDark, icon: Icons.schedule_rounded),
                ] else ...[
                  _buildChip('Yes, still available!', isDark),
                  _buildChip('When would you like to inspect/meet?', isDark, icon: Icons.schedule_rounded),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),

          ChatInputArea(
            isChatSold: _isChatSold,
            isRecording: _isRecording,
            isRecordingLocked: _isRecordingLocked,
            isSending: _isSending,
            recordDuration: _recordDuration,
            dragOffset: _dragOffset,
            messageController: _messageController,
            onShowAttachmentSheet: _showAttachmentSheet,
            onSendMessage: () => _sendMessage(),
            onStartRecording: _startRecording,
            onStopRecording: _stopRecording,
            onCancelRecording: _cancelRecording,
            onDragOffsetChanged: (offset) {
              setState(() => _dragOffset = offset);
            },
            onLockRecording: () {
              setState(() {
                _isRecordingLocked = true;
                _dragOffset = 0.0;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildChip(
    String text,
    bool isDark, {
    bool isSpecial = false,
    IconData? icon,
    VoidCallback? onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          if (onTap != null) {
            onTap();
          } else {
            _sendMessage(text);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isSpecial
                ? context.plaza.accent.withValues(alpha: isDark ? 0.2 : 0.12)
                : (isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.white),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSpecial
                  ? context.plaza.accent.withValues(alpha: 0.4)
                  : (isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.08)),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 13,
                  color: isSpecial ? context.plaza.accent : (isDark ? Colors.white70 : Colors.black87),
                ),
                const SizedBox(width: 4),
              ],
              Text(
                text,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: isSpecial
                      ? context.plaza.accent
                      : (isDark ? Colors.white70 : Colors.black87),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
