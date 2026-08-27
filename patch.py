import re

file_path = r'C:\Users\HP\Desktop\pk2\plazapro\lib\features\chat\screens\chat_detail_screen.dart'
with open(file_path, 'r', encoding='utf-8') as f:
    content = f.read()

# 1. Add imports
imports = '''import '../widgets/deal_banner_card.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/chat_input_area.dart';
import '../widgets/meetup_proposal_sheet.dart';'''
content = content.replace("import '../widgets/deal_banner_card.dart';", imports)

# 2. Replace _showMeetupDialog
meetup_dialog_pattern = r'Future<void> _showMeetupDialog\(\) async \{.*?if \(location != null\) \{\s*_sendMessage\(\'\[MEETUP:\$location\]\'\);\s*\}\s*\}'
new_meetup_dialog = '''Future<void> _showMeetupDialog() async {
    final location = await MeetupProposalSheet.show(context);
    if (location != null) {
      _sendMessage('[MEETUP:$location]');
    }
  }'''
content = re.sub(meetup_dialog_pattern, new_meetup_dialog, content, flags=re.DOTALL)

# 3. Replace the ListView.builder content
# We want to replace the `final isOffer = ...` down to the `return Padding(...)` inside the ListView.builder.
listview_pattern = r'final isOffer = msg\.content\.startsWith.*?return Padding\([\s\S]*?child: bubbleContent,\s*\),\s*\),\s*\);'
new_listview = '''return ChatBubble(
                      msg: msg,
                      isMe: isMe,
                      onSendMessage: (text) => _sendMessage(text),
                      onShowImage: _showFullScreenImage,
                    );'''
content = re.sub(listview_pattern, new_listview, content, flags=re.DOTALL)

# 4. Replace Input Area
input_area_pattern = r'// ── Input Area ──.*?if \(_isChatSold\).*?\]\s*,\s*\)\s*,\s*\)\s*,\s*\],?\s*\)\s*,\s*\);'
new_input_area = '''// ── Input Area ──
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
    );'''
content = re.sub(input_area_pattern, new_input_area, content, flags=re.DOTALL)

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(content)
