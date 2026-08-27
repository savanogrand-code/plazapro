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
import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/features/auth/providers/auth_provider.dart';
import 'package:plaza/features/chat/widgets/audio_bubble.dart';
import 'package:plaza/shared/widgets/report_bottom_sheet.dart';
import 'package:go_router/go_router.dart';
import 'package:plaza/core/services/cloudinary_service.dart';
import 'package:image_picker/image_picker.dart';
import '../providers/chat_provider.dart';
import '../repositories/chat_repository.dart';
import '../widgets/deal_banner_card.dart';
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
        ref.read(chatRepositoryProvider).markMessagesAsRead(widget.conversationId, user.id);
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
              content: Text('Microphone permission is required to send voice notes.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      String filePath = '';
      if (!kIsWeb) {
        final dir = await getTemporaryDirectory();
        filePath = '${dir.path}/audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
      }
      await _audioRecorder.start(
        const RecordConfig(encoder: kIsWeb ? AudioEncoder.opus : AudioEncoder.aacLc),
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
        if (mounted) setState(() => _recordDuration = Duration(seconds: timer.tick));
      });
    } catch (e) {
      debugPrint("Error starting record: $e");
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not start recording: $e')));
      }
    }
  }

  Future<void> _pickAndSendImage(ImageSource source) async {
    try {
      final XFile? xfile = await _picker.pickImage(source: source, imageQuality: 80, maxWidth: 1600);
      if (xfile == null) return;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Uploading image...')),
        );
      }

      final url = await ref.read(chatRepositoryProvider).uploadChatMedia(widget.conversationId, xfile);
      _sendMessage('[MEDIA:$url]');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload image: $e')),
        );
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
    Navigator.of(context).push(MaterialPageRoute(
      builder: (ctx) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: Center(
          child: InteractiveViewer(
            child: Image.network(url),
          ),
        ),
      ),
    ));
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
      final fileName = 'audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
      final client = Supabase.instance.client;
      String? publicUrl;

      // 1. Try Supabase storage first
      try {
        if (kIsWeb) {
          final response = await http.get(Uri.parse(filePath));
          final bytes = response.bodyBytes;
          await client.storage.from('chat-media').uploadBinary(
            fileName,
            bytes,
            fileOptions: const FileOptions(contentType: 'audio/webm'),
          );
        } else {
          final file = File(filePath);
          await client.storage.from('chat-media').upload(fileName, file);
        }
        publicUrl = client.storage.from('chat-media').getPublicUrl(fileName);
      } catch (storageError) {
        debugPrint('Supabase storage upload failed, attempting Cloudinary fallback: $storageError');
        // 2. Seamless fallback to Cloudinary
        publicUrl = await CloudinaryService.uploadAudioFile(filePath);
      }

      if (publicUrl != null) {
        _sendMessage('[AUDIO:$publicUrl]');
      } else {
        throw Exception('Could not upload voice note to storage or Cloudinary.');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to send audio: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _sendMessage([String? textOverride]) async {
    if (_isSending) return;
    String text = textOverride ?? _messageController.text.trim();
    if (text.isEmpty) return;

    final lowerText = text.toLowerCase();
    if (lowerText.contains('opay') || lowerText.contains('transfer') || lowerText.contains('bank') || lowerText.contains('account')) {
      if (!text.startsWith('[SAFETY_FLAG]')) {
        text = '[SAFETY_FLAG] $text';
      }
    }

    final user = ref.read(authUserProvider).value;
    if (user == null) return;

    setState(() => _isSending = true);
    if (textOverride == null) _messageController.clear();

    try {
      await ref
          .read(chatRepositoryProvider)
          .sendMessage(widget.conversationId, user.id, text);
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Make an Offer', style: TextStyle(fontWeight: FontWeight.bold)),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              labelText: 'Offer Amount',
              prefixText: '₦ ',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Send Offer'),
            ),
          ],
        );
      },
    );

    if (amount != null && amount.isNotEmpty && double.tryParse(amount) != null) {
      final parsedAmount = double.parse(amount);
      final user = ref.read(authUserProvider).value;
      final conv = ref.read(conversationByIdProvider(widget.conversationId)).value;
      final sellerId = ref.read(conversationSellerIdProvider(widget.conversationId)).value;
      
      if (user != null && conv != null && sellerId != null) {
        try {
          await ref.read(dealRepositoryProvider).createOffer(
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
    final location = await showDialog<String>(
      context: context,
      builder: (context) {
        return SimpleDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Propose Campus Meetup Location', style: TextStyle(fontWeight: FontWeight.bold)),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, 'Main Library Gate'),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text('📍 Main Library Gate', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, 'Senate Building'),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text('📍 Senate Building', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, 'Main Campus Gate'),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text('📍 Main Campus Gate', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, 'Faculty of Science'),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text('📍 Faculty of Science Complex', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        );
      },
    );

    if (location != null) {
      _sendMessage('[MEETUP:$location]');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plaza = context.plaza;
    final isDark = theme.brightness == Brightness.dark;
    final currencyFormatter = NumberFormat.currency(symbol: '₦', decimalDigits: 0);

    final messagesStream = ref.watch(chatMessagesStreamProvider(widget.conversationId));
    final currentUser = ref.watch(authUserProvider).value;
    final sellerIdAsync = ref.watch(conversationSellerIdProvider(widget.conversationId));
    final isSeller = currentUser != null && sellerIdAsync.value == currentUser.id;

    final conversationAsync = ref.watch(conversationByIdProvider(widget.conversationId));
    final conversation = conversationAsync.value;
    final otherUserId = conversation != null && currentUser != null
        ? (conversation.participant1 == currentUser.id ? conversation.participant2 : conversation.participant1)
        : null;

    final listingInfoAsync = ref.watch(conversationListingInfoProvider(widget.conversationId));

    return Scaffold(
      backgroundColor: plaza.bg,
      appBar: AppBar(
        titleSpacing: 0,
        backgroundColor: plaza.bg,
        elevation: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.15),
              child: Text(
                widget.title.isNotEmpty ? widget.title.substring(0, 1).toUpperCase() : 'U',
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
                  Text(
                    widget.title,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Text(
                    'Online on Plaza',
                    style: TextStyle(fontSize: 11, color: Colors.green, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (otherUserId != null)
            IconButton(
              icon: const Icon(Icons.report_gmailerrorred_rounded, color: Colors.redAccent),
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
              icon: Icon(_isChatSold ? Icons.lock_rounded : Icons.lock_open_rounded),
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
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                    border: Border(
                      bottom: BorderSide(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06)),
                    ),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 48,
                          height: 48,
                          color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
                          child: info.photoUrl != null
                              ? Image.network(info.photoUrl!, fit: BoxFit.cover)
                              : Icon(
                                  info.type == 'housing' ? Icons.house_rounded : Icons.shopping_bag_rounded,
                                  color: Colors.grey,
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
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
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
              final offerAsync = ref.watch(conversationOfferStreamProvider(widget.conversationId));
              return offerAsync.when(
                data: (offer) {
                  if (offer == null || currentUser == null) return const SizedBox.shrink();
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.amber.shade100,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.shade300),
            ),
            child: Row(
              children: [
                Icon(Icons.shield_rounded, color: Colors.orange.shade900, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Plaza Campus Protection: Transact within campus & verify item in person before payment.',
                    style: TextStyle(
                      color: Colors.orange.shade900,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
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
                        Icon(Icons.chat_bubble_outline_rounded, size: 48, color: plaza.textSecondary),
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
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: sortedMessages.length,
                  itemBuilder: (context, index) {
                    final msg = sortedMessages[index];
                    final isMe = msg.senderId == currentUser?.id;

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
                                    onPressed: () => _sendMessage('Offer Accepted! 🎉 Let\'s finalize meetup.'),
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
                                    onPressed: () => _sendMessage('Sorry, I cannot accept this offer.'),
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
                        onTap: () => _showFullScreenImage(mediaUrl),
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
                          width: 240,
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white12 : Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (inqPhoto != null && inqPhoto.isNotEmpty && inqPhoto != 'null')
                                ClipRRect(
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
                                  child: Image.network(
                                    inqPhoto,
                                    height: 120,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              else
                                Container(
                                  height: 120,
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
                                  ),
                                  child: Icon(
                                    inqType == 'housing' ? Icons.house_rounded : Icons.shopping_bag_rounded,
                                    size: 40,
                                    color: Colors.grey,
                                  ),
                                ),
                              Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          inqType == 'housing' ? Icons.house_rounded : Icons.shopping_bag_rounded,
                                          size: 14,
                                          color: plaza.textSecondary,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          'Inquiry on ${inqType == 'housing' ? 'Housing' : 'Item'}',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: plaza.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      inqTitle,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      inqPrice,
                                      style: TextStyle(
                                        color: plaza.accent,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 14,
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
                      // Standard text bubble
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
                if (!isSeller) ...[
                  _buildChip('Is this available?', isDark),
                  _buildChip('Can I inspect today?', isDark),
                  _buildChip('Make an Offer', isDark, isSpecial: true, onTap: _showOfferDialog),
                ] else ...[
                  _buildChip('Yes, still available!', isDark),
                  _buildChip('When would you like to inspect/meet?', isDark),
                ],
                _buildChip('Propose Meetup', isDark, isSpecial: true, onTap: _showMeetupDialog),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // ── Input Area ──
          if (_isChatSold)
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              color: isDark ? Colors.black26 : Colors.grey.shade200,
              child: const SafeArea(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_rounded, color: Colors.grey),
                    SizedBox(width: 8),
                    Text(
                      'This listing has been marked as sold.',
                      style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              decoration: BoxDecoration(
                color: plaza.bg,
                border: Border(
                  top: BorderSide(
                    color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.06),
                  ),
                ),
              ),
              child: SafeArea(
                child: Row(
                  children: [
                    if (!_isRecording) ...[
                      IconButton(
                        icon: Icon(Icons.add_circle_outline_rounded, color: plaza.textSecondary),
                        onPressed: _showAttachmentSheet,
                      ),
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          style: const TextStyle(fontSize: 15),
                          decoration: InputDecoration(
                            hintText: 'Type a message...',
                            hintStyle: TextStyle(color: isDark ? Colors.white38 : Colors.black38),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                            filled: true,
                            fillColor: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                          ),
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendMessage(),
                        ),
                      ),
                    ] else ...[
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  color: Colors.redAccent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(Icons.mic, color: Colors.redAccent, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                "${_recordDuration.inMinutes}:${(_recordDuration.inSeconds % 60).toString().padLeft(2, '0')}",
                                style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.redAccent, fontSize: 15),
                              ),
                              const Spacer(),
                              if (_isRecordingLocked) ...[
                                TextButton.icon(
                                  onPressed: () {
                                    HapticFeedback.mediumImpact();
                                    _cancelRecording();
                                  },
                                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 18),
                                  label: const Text('Cancel', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold, fontSize: 13)),
                                ),
                              ] else ...[
                                const Row(
                                  children: [
                                    Icon(Icons.chevron_left_rounded, size: 16, color: Colors.grey),
                                    Text('Slide to cancel', style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.w500)),
                                  ],
                                ),
                                const SizedBox(width: 4),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),

                    // Action Button (Send when typing, Mic when empty, or Send when locked)
                    if (_isRecording && _isRecordingLocked)
                      CircleAvatar(
                        backgroundColor: plaza.accent,
                        radius: 22,
                        child: IconButton(
                          icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                          onPressed: () {
                            HapticFeedback.mediumImpact();
                            _stopRecording();
                          },
                          tooltip: 'Send voice note',
                        ),
                      )
                    else if (_messageController.text.trim().isNotEmpty)
                      CircleAvatar(
                        backgroundColor: plaza.accent,
                        radius: 22,
                        child: _isSending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : IconButton(
                                icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                                onPressed: _isSending ? null : () => _sendMessage(),
                                tooltip: 'Send message',
                              ),
                      )
                    else
                      Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          // Floating "Slide up to lock" pill when holding
                          if (_isRecording && !_isRecordingLocked)
                            Positioned(
                              bottom: 54,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.grey.shade900 : Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.15),
                                      blurRadius: 10,
                                      offset: const Offset(0, -2),
                                    ),
                                  ],
                                ),
                                child: const Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.lock_outline_rounded, size: 16, color: Colors.redAccent),
                                    SizedBox(height: 2),
                                    Icon(Icons.keyboard_arrow_up_rounded, size: 16, color: Colors.grey),
                                  ],
                                ),
                              ),
                            ),

                          Transform.translate(
                            offset: Offset(_dragOffset, 0),
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                if (_isRecording) {
                                  _stopRecording();
                                } else {
                                  _startRecording();
                                }
                              },
                              onLongPress: _startRecording,
                              onLongPressUp: () {
                                if (_isRecording && !_isRecordingLocked) {
                                  _stopRecording();
                                }
                              },
                              onPanUpdate: (details) {
                                if (_isRecordingLocked) return;
                                // Slide left to cancel
                                if (details.delta.dx < 0) {
                                  setState(() => _dragOffset += details.delta.dx);
                                  if (_dragOffset < -80) {
                                    HapticFeedback.heavyImpact();
                                    _cancelRecording();
                                  }
                                }
                                // Slide up to lock
                                if (details.localPosition.dy < -30) {
                                  HapticFeedback.mediumImpact();
                                  setState(() {
                                    _isRecordingLocked = true;
                                    _dragOffset = 0.0;
                                  });
                                }
                              },
                              child: CircleAvatar(
                                backgroundColor: _isRecording ? Colors.redAccent : Colors.orange.shade600,
                                radius: 22,
                                child: Icon(
                                  _isRecording ? Icons.stop_rounded : Icons.mic_rounded,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildChip(String text, bool isDark, {bool isSpecial = false, VoidCallback? onTap}) {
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
                ? context.plaza.accent.withValues(alpha: 0.15)
                : (isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04)),
            borderRadius: BorderRadius.circular(16),
            border: isSpecial ? Border.all(color: context.plaza.accent.withValues(alpha: 0.3)) : null,
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isSpecial
                  ? context.plaza.accent
                  : (isDark ? Colors.white70 : Colors.black87),
            ),
          ),
        ),
      ),
    );
  }
}
