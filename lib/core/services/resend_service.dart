import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ResendEmailResult {
  final bool isSuccess;
  final String? emailId;
  final String? message;
  final int? statusCode;

  ResendEmailResult({
    required this.isSuccess,
    this.emailId,
    this.message,
    this.statusCode,
  });

  @override
  String toString() =>
      'ResendEmailResult(isSuccess: $isSuccess, emailId: $emailId, message: $message, status: $statusCode)';
}

/// Plaza App — Resend Email Delivery Service
/// Dispatches structured server-side templates and batch broadcasts via `send-email` Edge Function.
class ResendService {
  static const String senderNoreply = 'Plaza Security <security@noreply.plazapro.shop>';
  static const String senderNotification = 'Plaza Notifications <alerts@notifications.plazapro.shop>';
  static const String senderCustomer = 'Plaza Customer Care <support@customer.plazapro.shop>';
  static const String replyToCustomer = 'support@customer.plazapro.shop';

  /// Invokes `send-email` with either a server-side [templateId] + [vars], or custom [subject] + [html].
  static Future<ResendEmailResult> sendTemplate({
    required String to,
    required String templateId,
    required Map<String, dynamic> vars,
    String? subject,
    String? from,
    String? replyTo,
  }) async {
    try {
      final res = await Supabase.instance.client.functions.invoke(
        'send-email',
        body: {
          'to': to.trim(),
          'template_id': templateId,
          'vars': vars,
          if (subject != null && subject.isNotEmpty) 'subject': subject,
          if (from != null && from.isNotEmpty) 'from': from,
          if (replyTo != null && replyTo.isNotEmpty) 'reply_to': replyTo,
        },
      );
      if (res.status == 200 && res.data is Map) {
        final data = res.data as Map;
        return ResendEmailResult(
          isSuccess: true,
          emailId: data['id']?.toString(),
          message: 'Dispatched via Supabase Edge Function',
          statusCode: 200,
        );
      }
      return ResendEmailResult(
        isSuccess: false,
        message: 'Email service error: ${res.data}',
        statusCode: res.status,
      );
    } catch (e) {
      debugPrint('ResendService dispatch error: $e');
      return ResendEmailResult(
        isSuccess: false,
        message: 'Could not deliver email: $e',
      );
    }
  }

  /// Primary custom HTML send method (admin / fallback)
  static Future<ResendEmailResult> sendEmail({
    required String to,
    required String subject,
    required String html,
    String? text,
    String? from,
    String? replyTo,
    List<Map<String, dynamic>>? attachments,
  }) async {
    try {
      final res = await Supabase.instance.client.functions.invoke(
        'send-email',
        body: {
          'to': to.trim(),
          'subject': subject,
          'html': html,
          if (text != null && text.isNotEmpty) 'text': text,
          if (from != null && from.isNotEmpty) 'from': from,
          if (replyTo != null && replyTo.isNotEmpty) 'reply_to': replyTo,
        },
      );
      if (res.status == 200 && res.data is Map) {
        final data = res.data as Map;
        return ResendEmailResult(
          isSuccess: true,
          emailId: data['id']?.toString(),
          message: 'Dispatched via Supabase Edge Function',
          statusCode: 200,
        );
      }
      return ResendEmailResult(
        isSuccess: false,
        message: 'Email service error: ${res.data}',
        statusCode: res.status,
      );
    } catch (e) {
      debugPrint('ResendService Edge Function dispatch error: $e');
      return ResendEmailResult(
        isSuccess: false,
        message: 'Could not deliver email: $e',
      );
    }
  }

  /// 1. Welcome & Onboarding Email
  static Future<ResendEmailResult> sendWelcomeEmail({
    required String toEmail,
    required String name,
    required String role,
  }) {
    return sendTemplate(
      to: toEmail,
      templateId: 'welcome',
      vars: {'name': name, 'role': role},
      from: senderNoreply,
      replyTo: replyToCustomer,
    );
  }

  /// 2. Verification Status Email
  static Future<ResendEmailResult> sendVerificationStatusEmail({
    required String toEmail,
    required String name,
    required bool isApproved,
    String? rejectionReason,
    String? role,
  }) {
    return sendTemplate(
      to: toEmail,
      templateId: isApproved ? 'kyc_approved' : 'kyc_rejected',
      vars: {
        'name': name,
        if (rejectionReason != null) 'reason': rejectionReason,
        if (role != null) 'role': role,
      },
      from: senderNoreply,
      replyTo: replyToCustomer,
    );
  }

  /// 3. Event Ticket Confirmation Email
  static Future<ResendEmailResult> sendEventTicketEmail({
    required String toEmail,
    required String userName,
    required String eventTitle,
    required String ticketCode,
    required String ticketType,
    required String venue,
    required DateTime eventDate,
    String? timeString,
    required int pricePaid,
  }) {
    final datePart = DateFormat('EEE, MMM d, yyyy').format(eventDate);
    final timePart = (timeString != null && timeString.isNotEmpty)
        ? timeString
        : DateFormat('h:mm a').format(eventDate);
    return sendTemplate(
      to: toEmail,
      templateId: 'event_ticket',
      vars: {
        'name': userName,
        'event_title': eventTitle,
        'ticket_code': ticketCode,
        'ticket_type': ticketType,
        'venue': venue,
        'event_date': '$datePart • $timePart',
        'price_paid': pricePaid.toString(),
      },
      from: senderCustomer,
      replyTo: replyToCustomer,
    );
  }

  /// 4. Deal Completion Receipt Email
  static Future<ResendEmailResult> sendDealReceiptEmail({
    required String toEmail,
    required String userName,
    required String itemTitle,
    required int amount,
    required String otherPartyName,
    required bool isBuyer,
    required String dealId,
  }) {
    return sendTemplate(
      to: toEmail,
      templateId: 'deal_receipt',
      vars: {
        'name': userName,
        'item_title': itemTitle,
        'amount': amount.toString(),
        'other_party_name': otherPartyName,
        'is_buyer': isBuyer.toString(),
        'deal_id': dealId,
      },
      from: senderCustomer,
      replyTo: replyToCustomer,
    );
  }

  /// 5. Broadcast Announcement Email (single)
  static Future<ResendEmailResult> sendBroadcastAnnouncementEmail({
    required String toEmail,
    required String userName,
    required String title,
    required String message,
    String? category,
    String? actionUrl,
  }) {
    return sendTemplate(
      to: toEmail,
      templateId: 'broadcast_announcement',
      vars: {
        'name': userName,
        'title': title,
        'message': message,
        if (category != null) 'category': category,
        if (actionUrl != null) 'action_url': actionUrl,
      },
      from: senderNotification,
      replyTo: replyToCustomer,
    );
  }

  /// 6. Batch Broadcast Announcement Email (Admin only, up to 100 per call via /emails/batch)
  static Future<ResendEmailResult> sendBroadcastBatch({
    required List<Map<String, String>> recipients,
    required String title,
    required String message,
    String? category,
    String? actionUrl,
  }) async {
    if (recipients.isEmpty) {
      return ResendEmailResult(isSuccess: true, message: 'No recipients');
    }

    try {
      for (var i = 0; i < recipients.length; i += 100) {
        final chunk = recipients.skip(i).take(100).map((r) => {
          'to': (r['email'] ?? '').trim(),
          'vars': {
            'name': r['name'] ?? 'Campus Member',
            'title': title,
            'message': message,
            if (category != null) 'category': category,
            if (actionUrl != null) 'action_url': actionUrl,
          },
        }).where((item) => (item['to'] as String).isNotEmpty).toList();

        if (chunk.isEmpty) continue;

        final res = await Supabase.instance.client.functions.invoke(
          'send-email',
          body: {
            'template_id': 'broadcast_announcement',
            'from': senderNotification,
            'reply_to': replyToCustomer,
            'batch': chunk,
          },
        );
        if (res.status != 200) {
          return ResendEmailResult(
            isSuccess: false,
            message: 'Batch email error: ${res.data}',
            statusCode: res.status,
          );
        }
      }
      return ResendEmailResult(
        isSuccess: true,
        message: 'Batch dispatched via Resend /emails/batch',
        statusCode: 200,
      );
    } catch (e) {
      debugPrint('ResendService batch dispatch error: $e');
      return ResendEmailResult(
        isSuccess: false,
        message: 'Could not deliver batch emails: $e',
      );
    }
  }
}
