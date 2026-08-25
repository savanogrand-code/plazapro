import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/app_constants.dart';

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
/// Handles transactional email sending via Resend REST API with automatic domain fallback
class ResendService {
  static const String _baseUrl = 'https://api.resend.com/emails';

  /// Primary send method with error handling and sandbox fallback
  static Future<ResendEmailResult> sendEmail({
    required String to,
    required String subject,
    required String html,
    String? text,
    String? from,
    String? replyTo,
    List<Map<String, dynamic>>? attachments,
  }) async {
    // 1. Try Supabase Edge Function (Zero-Trust Server Execution)
    try {
      final res = await Supabase.instance.client.functions.invoke(
        'send-email',
        body: {
          'to': to.trim(),
          'subject': subject,
          'html': html,
          if (text != null && text.isNotEmpty) 'text': text,
          'from': ?from,
          'reply_to': ?replyTo,
        },
      );
      if (res.status == 200 && res.data is Map) {
        final data = res.data as Map;
        return ResendEmailResult(
          isSuccess: true,
          emailId: data['id']?.toString(),
          message: 'Dispatched securely via Supabase Edge Function',
          statusCode: 200,
        );
      }
    } catch (_) {
      // Fallback to client-side direct call if Edge Function not deployed
    }

    final apiKey = AppConstants.resendApiKey;
    if (apiKey.isEmpty || apiKey == 're_123456789_placeholder') {
      debugPrint('ResendService: Placeholder or empty API key. Email simulated to: $to (Subject: $subject)');
      return ResendEmailResult(
        isSuccess: true,
        emailId: 'simulated-${DateTime.now().millisecondsSinceEpoch}',
        message: 'Email simulated (Configure AppConstants.resendApiKey for live delivery)',
        statusCode: 200,
      );
    }

    final defaultFrom = '${AppConstants.resendSenderName} <${AppConstants.resendSenderEmail}>';
    final sender = from ?? defaultFrom;

    final payload = <String, dynamic>{
      'from': sender,
      'to': [to.trim()],
      'subject': subject,
      'html': html,
      if (text != null && text.isNotEmpty) 'text': text,
      'reply_to': ?replyTo,
      if (attachments != null && attachments.isNotEmpty) 'attachments': attachments,
    };

    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {
          'Authorization': 'Bearer $apiKey',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(payload),
      ).timeout(const Duration(seconds: 8));

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      debugPrint('Resend sendEmail response (${response.statusCode}): ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        return ResendEmailResult(
          isSuccess: true,
          emailId: data['id'] as String?,
          message: 'Email delivered successfully',
          statusCode: response.statusCode,
        );
      }

      // Handle unverified custom domain error by automatically retrying with sandbox fallback
      final errorMessage = data['message']?.toString() ?? 'Failed to send email';
      if ((response.statusCode == 403 || response.statusCode == 422) &&
          (errorMessage.contains('domain') || errorMessage.contains('verify'))) {
        debugPrint('Resend: Retrying with sandbox fallback address ${AppConstants.resendFallbackSender}...');
        payload['from'] = '${AppConstants.resendSenderName} <${AppConstants.resendFallbackSender}>';

        final fallbackResponse = await http.post(
          Uri.parse(_baseUrl),
          headers: {
            'Authorization': 'Bearer $apiKey',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(payload),
        ).timeout(const Duration(seconds: 8));

        final fallbackData = jsonDecode(fallbackResponse.body) as Map<String, dynamic>;
        if (fallbackResponse.statusCode == 200 || fallbackResponse.statusCode == 201) {
          return ResendEmailResult(
            isSuccess: true,
            emailId: fallbackData['id'] as String?,
            message: 'Email delivered via sandbox fallback',
            statusCode: fallbackResponse.statusCode,
          );
        }
      }

      return ResendEmailResult(
        isSuccess: false,
        message: errorMessage,
        statusCode: response.statusCode,
      );
    } catch (e) {
      debugPrint('ResendService Exception: $e');
      return ResendEmailResult(
        isSuccess: false,
        message: 'Network error contacting Resend API: $e',
      );
    }
  }

  // ===========================================================================
  // 1. WELCOME & ONBOARDING EMAIL
  // ===========================================================================
  static Future<ResendEmailResult> sendWelcomeEmail({
    required String toEmail,
    required String name,
    required String role,
  }) async {
    final roleLabel = role == 'landlord'
        ? 'Verified Landlord'
        : role == 'both'
            ? 'Campus Host & Student'
            : 'FULAFIA Student';

    final html = _buildBaseTemplate(
      preheader: 'Welcome to Plaza — FULAFIA Campus Super-App',
      badgeText: 'WELCOME TO PLAZA',
      title: 'Welcome to the Verified Campus Ecosystem, $name! 🎓',
      bodyHtml: '''
        <p style="margin: 0 0 16px; font-size: 15px; line-height: 1.6; color: #d4d4d8;">
          Your account has been successfully initialized as a <strong style="color: #D4A574;">$roleLabel</strong>.
        </p>
        <p style="margin: 0 0 16px; font-size: 15px; line-height: 1.6; color: #d4d4d8;">
          Plaza is designed exclusively for the Federal University of Lafia community to guarantee safe hostel rentals, transparent peer-to-peer marketplace deals, roommate matching, and campus academic resources.
        </p>
        <div style="background-color: #18181b; border: 1px solid #27272a; border-radius: 12px; padding: 20px; margin: 24px 0;">
          <h3 style="margin: 0 0 12px; font-size: 15px; font-weight: 700; color: #ffffff;">Quick Start Steps:</h3>
          <ul style="margin: 0; padding-left: 20px; font-size: 14px; line-height: 1.8; color: #a1a1aa;">
            <li>🛡️ <strong>Get Verified:</strong> Upload your Student ID or NIN to unlock full badge privileges.</li>
            <li>🏡 <strong>Browse Verified Lodges:</strong> Explore verified student hostels with real video tours.</li>
            <li>🤝 <strong>Trade Safely:</strong> Negotiate campus deals with real-time in-app offers.</li>
          </ul>
        </div>
      ''',
      ctaUrl: '${AppConstants.webAppUrl}/home',
      ctaLabel: 'Explore Plaza Campus',
      footerNote: 'You received this email because you signed up on Plaza at plazapro.shop.',
    );

    return sendEmail(
      to: toEmail,
      subject: 'Welcome to Plaza FULAFIA, $name! 🎉',
      html: html,
      text: 'Welcome to Plaza, $name! Your account as $roleLabel is ready. Visit ${AppConstants.webAppUrl} to get started.',
    );
  }

  // ===========================================================================
  // 2. VERIFICATION STATUS EMAIL
  // ===========================================================================
  static Future<ResendEmailResult> sendVerificationStatusEmail({
    required String toEmail,
    required String name,
    required bool isApproved,
    String? rejectionReason,
    String? role,
  }) async {
    if (isApproved) {
      final html = _buildBaseTemplate(
        preheader: 'Your Plaza Campus Verification has been Approved',
        badgeText: 'VERIFICATION APPROVED',
        badgeColor: '#10B981',
        title: 'Congratulations! You are now Verified ✅',
        bodyHtml: '''
          <p style="margin: 0 0 16px; font-size: 15px; line-height: 1.6; color: #d4d4d8;">
            Hello <strong>$name</strong>, our compliance team has verified your credentials for FULAFIA.
          </p>
          <div style="background-color: #064e3b22; border: 1px solid #10b98155; border-radius: 12px; padding: 20px; margin: 20px 0;">
            <div style="font-size: 14px; font-weight: 700; color: #10B981; margin-bottom: 8px;">VERIFIED PERKS UNLOCKED:</div>
            <ul style="margin: 0; padding-left: 20px; font-size: 14px; line-height: 1.7; color: #d1fae5;">
              <li>Official Blue Checkmark on your profile and listings</li>
              <li>High-priority listing ranking in search and category feeds</li>
              <li>Hostel and Marketplace direct contact trust badge</li>
            </ul>
          </div>
        ''',
        ctaUrl: '${AppConstants.webAppUrl}/profile',
        ctaLabel: 'View Verified Profile',
      );

      return sendEmail(
        to: toEmail,
        subject: 'Verified Badge Approved — Welcome to Verified Plaza! 🛡️',
        html: html,
      );
    } else {
      final reason = rejectionReason ?? 'Document photo was unreadable or credentials did not match matriculation records.';
      final html = _buildBaseTemplate(
        preheader: 'Action Required: Plaza Verification Update',
        badgeText: 'VERIFICATION UPDATE',
        badgeColor: '#EF4444',
        title: 'Verification Requires Update ⚠️',
        bodyHtml: '''
          <p style="margin: 0 0 16px; font-size: 15px; line-height: 1.6; color: #d4d4d8;">
            Hello <strong>$name</strong>, we reviewed your verification submission but were unable to approve it at this time.
          </p>
          <div style="background-color: #7f1d1d22; border: 1px solid #ef444455; border-radius: 12px; padding: 18px; margin: 20px 0;">
            <strong style="color: #ef4444; font-size: 14px; display: block; margin-bottom: 6px;">Reason provided by moderation:</strong>
            <p style="margin: 0; font-size: 14px; color: #fca5a5; line-height: 1.5;">$reason</p>
          </div>
          <p style="margin: 0 0 16px; font-size: 14px; line-height: 1.6; color: #a1a1aa;">
            Don't worry! You can easily take a clear, well-lit photo of your valid Student ID or NIN slip and re-submit for instant review.
          </p>
        ''',
        ctaUrl: '${AppConstants.webAppUrl}/verification',
        ctaLabel: 'Re-submit Verification',
      );

      return sendEmail(
        to: toEmail,
        subject: 'Plaza Verification Notice — Re-submission needed',
        html: html,
      );
    }
  }

  // ===========================================================================
  // 3. EVENT TICKET & QR CONFIRMATION EMAIL
  // ===========================================================================
  static Future<ResendEmailResult> sendEventTicketEmail({
    required String toEmail,
    required String userName,
    required String eventTitle,
    required String venue,
    required DateTime eventDate,
    required String timeString,
    required String ticketCode,
    required String ticketType,
    required int pricePaid,
  }) async {
    final formattedDate = DateFormat('EEE, MMM d, yyyy').format(eventDate);
    final isFree = pricePaid == 0;
    final priceLabel = isFree ? 'FREE RSVP' : '₦${NumberFormat('#,###').format(pricePaid)}';

    final html = _buildBaseTemplate(
      preheader: 'Your Ticket for $eventTitle is confirmed',
      badgeText: 'EVENT TICKET CONFIRMATION',
      badgeColor: '#2563EB',
      title: 'You are all set for $eventTitle! 🎟️',
      bodyHtml: '''
        <p style="margin: 0 0 16px; font-size: 15px; line-height: 1.6; color: #d4d4d8;">
          Hey <strong>$userName</strong>, your admission ticket has been confirmed. Present your ticket code or app ticket at the entrance gate.
        </p>
        <div style="background-color: #18181b; border: 2px dashed #D4A574; border-radius: 14px; padding: 24px; margin: 24px 0; text-align: center;">
          <div style="font-size: 12px; font-weight: 800; letter-spacing: 2px; color: #D4A574; margin-bottom: 8px;">OFFICIAL TICKET CODE</div>
          <div style="font-family: 'Courier New', monospace; font-size: 26px; font-weight: 900; letter-spacing: 4px; color: #ffffff; margin-bottom: 16px; background: #27272a; padding: 10px 16px; border-radius: 8px; display: inline-block;">
            $ticketCode
          </div>
          <table style="width: 100%; border-collapse: collapse; text-align: left; margin-top: 16px; font-size: 14px;">
            <tr>
              <td style="padding: 6px 0; color: #71717a;">Event:</td>
              <td style="padding: 6px 0; color: #ffffff; font-weight: 600; text-align: right;">$eventTitle</td>
            </tr>
            <tr>
              <td style="padding: 6px 0; color: #71717a;">Date & Time:</td>
              <td style="padding: 6px 0; color: #ffffff; font-weight: 600; text-align: right;">$formattedDate at $timeString</td>
            </tr>
            <tr>
              <td style="padding: 6px 0; color: #71717a;">Venue:</td>
              <td style="padding: 6px 0; color: #ffffff; font-weight: 600; text-align: right;">$venue</td>
            </tr>
            <tr>
              <td style="padding: 6px 0; color: #71717a;">Tier:</td>
              <td style="padding: 6px 0; color: #D4A574; font-weight: 700; text-align: right;">$ticketType ($priceLabel)</td>
            </tr>
          </table>
        </div>
      ''',
      ctaUrl: '${AppConstants.webAppUrl}/my-tickets',
      ctaLabel: 'View Ticket in Plaza App',
    );

    return sendEmail(
      to: toEmail,
      subject: '🎟️ Ticket Confirmed: $eventTitle [$ticketCode]',
      html: html,
    );
  }

  // ===========================================================================
  // 4. DEAL & RECEIPT CONFIRMATION EMAIL
  // ===========================================================================
  static Future<ResendEmailResult> sendDealReceiptEmail({
    required String toEmail,
    required String userName,
    required String itemTitle,
    required int amount,
    required String otherPartyName,
    required bool isBuyer,
    required String dealId,
  }) async {
    final formattedPrice = '₦${NumberFormat('#,###').format(amount)}';
    final roleTag = isBuyer ? 'Buyer Receipt' : 'Seller Confirmation';

    final html = _buildBaseTemplate(
      preheader: 'Deal Completed: $itemTitle on Plaza',
      badgeText: roleTag.toUpperCase(),
      badgeColor: '#10B981',
      title: 'Deal Completed Successfully! 🎉',
      bodyHtml: '''
        <p style="margin: 0 0 16px; font-size: 15px; line-height: 1.6; color: #d4d4d8;">
          Hello <strong>$userName</strong>, the transaction for <strong>$itemTitle</strong> with <strong>$otherPartyName</strong> has been marked as confirmed and completed.
        </p>
        <div style="background-color: #18181b; border: 1px solid #27272a; border-radius: 12px; padding: 20px; margin: 20px 0;">
          <table style="width: 100%; border-collapse: collapse; font-size: 14px;">
            <tr>
              <td style="padding: 8px 0; color: #71717a;">Item:</td>
              <td style="padding: 8px 0; color: #ffffff; font-weight: 600; text-align: right;">$itemTitle</td>
            </tr>
            <tr>
              <td style="padding: 8px 0; color: #71717a;">Agreed Amount:</td>
              <td style="padding: 8px 0; color: #D4A574; font-weight: 800; font-size: 16px; text-align: right;">$formattedPrice</td>
            </tr>
            <tr>
              <td style="padding: 8px 0; color: #71717a;">${isBuyer ? 'Seller' : 'Buyer'}:</td>
              <td style="padding: 8px 0; color: #ffffff; font-weight: 600; text-align: right;">$otherPartyName</td>
            </tr>
            <tr>
              <td style="padding: 8px 0; color: #71717a;">Date:</td>
              <td style="padding: 8px 0; color: #a1a1aa; text-align: right;">${DateFormat('MMM d, yyyy · h:mm a').format(DateTime.now())}</td>
            </tr>
          </table>
        </div>
        <p style="margin: 0 0 16px; font-size: 14px; line-height: 1.6; color: #d4d4d8;">
          Help build campus trust by leaving a rating and review for <strong>$otherPartyName</strong>.
        </p>
      ''',
      ctaUrl: '${AppConstants.webAppUrl}/chat',
      ctaLabel: 'Rate & Leave Review',
    );

    return sendEmail(
      to: toEmail,
      subject: '🤝 Transaction Receipt: $itemTitle ($formattedPrice)',
      html: html,
    );
  }

  // ===========================================================================
  // 5. CAMPUS BROADCAST & ANNOUNCEMENT EMAIL
  // ===========================================================================
  static Future<ResendEmailResult> sendBroadcastAnnouncementEmail({
    required String toEmail,
    required String userName,
    required String title,
    required String message,
    String? category,
    String? actionUrl,
    String? actionLabel,
  }) async {
    final html = _buildBaseTemplate(
      preheader: title,
      badgeText: category?.toUpperCase() ?? 'CAMPUS ADVISORY',
      badgeColor: '#D4A574',
      title: title,
      bodyHtml: '''
        <p style="margin: 0 0 16px; font-size: 15px; line-height: 1.6; color: #d4d4d8;">
          Hello <strong>$userName</strong>,
        </p>
        <div style="background-color: #18181b; border-left: 4px solid #D4A574; border-radius: 4px 12px 12px 4px; padding: 18px; margin: 20px 0;">
          <p style="margin: 0; font-size: 15px; line-height: 1.7; color: #f4f4f5;">
            $message
          </p>
        </div>
      ''',
      ctaUrl: actionUrl != null ? '${AppConstants.webAppUrl}$actionUrl' : '${AppConstants.webAppUrl}/home',
      ctaLabel: actionLabel ?? 'Open Plaza App',
    );

    return sendEmail(
      to: toEmail,
      subject: '📢 Plaza Campus Update: $title',
      html: html,
    );
  }

  // ===========================================================================
  // LUXURY RESPONSIVE HTML EMAIL TEMPLATE BUILDER
  // ===========================================================================
  static String _buildBaseTemplate({
    required String preheader,
    required String title,
    required String bodyHtml,
    String? badgeText,
    String badgeColor = '#D4A574',
    String? ctaUrl,
    String? ctaLabel,
    String? footerNote,
  }) {
    final badgeHtml = badgeText != null
        ? '<td align="right"><span style="background-color: ${badgeColor}22; border: 1px solid ${badgeColor}55; color: $badgeColor; font-size: 11px; font-weight: 800; letter-spacing: 1px; padding: 4px 10px; border-radius: 999px; text-transform: uppercase;">$badgeText</span></td>'
        : '';

    final ctaHtml = (ctaUrl != null && ctaLabel != null)
        ? '<div style="margin-top: 24px; text-align: left;"><a href="$ctaUrl" class="btn" target="_blank">$ctaLabel &rarr;</a></div>'
        : '';

    final note = footerNote ?? 'Plaza · Federal University of Lafia (FULAFIA) Campus Super-App';

    return '''
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>$title</title>
  <style>
    body {
      margin: 0;
      padding: 0;
      background-color: #0C0B0A;
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif;
      color: #FFFFFF;
      -webkit-font-smoothing: antialiased;
    }
    .wrapper {
      width: 100%;
      background-color: #0C0B0A;
      padding: 40px 16px;
    }
    .container {
      max-width: 580px;
      margin: 0 auto;
      background-color: #121110;
      border: 1px solid #262422;
      border-radius: 18px;
      overflow: hidden;
      box-shadow: 0 20px 40px rgba(0, 0, 0, 0.6);
    }
    .header {
      padding: 32px 32px 24px;
      background: linear-gradient(180deg, #1A1918 0%, #121110 100%);
      border-bottom: 1px solid #262422;
      text-align: left;
    }
    .content {
      padding: 32px;
    }
    .footer {
      padding: 24px 32px;
      background-color: #0E0D0C;
      border-top: 1px solid #201E1C;
      text-align: center;
      font-size: 12px;
      color: #71717a;
    }
    .btn {
      display: inline-block;
      background-color: #D4A574;
      color: #0C0B0A !important;
      font-weight: 700;
      font-size: 15px;
      padding: 14px 28px;
      border-radius: 10px;
      text-decoration: none;
      margin: 16px 0 8px;
      letter-spacing: 0.2px;
    }
  </style>
</head>
<body>
  <div style="display: none; font-size: 1px; color: #0C0B0A; line-height: 1px; max-height: 0px; max-width: 0px; opacity: 0; overflow: hidden;">
    $preheader
  </div>
  <table role="presentation" class="wrapper" width="100%" border="0" cellspacing="0" cellpadding="0">
    <tr>
      <td align="center">
        <table role="presentation" class="container" width="100%" border="0" cellspacing="0" cellpadding="0">
          <!-- Header -->
          <tr>
            <td class="header">
              <table role="presentation" width="100%" border="0" cellspacing="0" cellpadding="0">
                <tr>
                  <td>
                    <div style="font-size: 22px; font-weight: 900; letter-spacing: -0.5px; color: #FFFFFF;">
                      <span style="color: #D4A574;">P</span>LAZA
                    </div>
                    <div style="font-size: 11px; font-weight: 600; letter-spacing: 1.5px; color: #a1a1aa; text-transform: uppercase; margin-top: 2px;">
                      FULAFIA CAMPUS ECOSYSTEM
                    </div>
                  </td>
                  $badgeHtml
                </tr>
              </table>
            </td>
          </tr>

          <!-- Main Content -->
          <tr>
            <td class="content">
              <h1 style="margin: 0 0 16px; font-size: 22px; font-weight: 800; line-height: 1.3; color: #FFFFFF;">
                $title
              </h1>
              $bodyHtml

              $ctaHtml
            </td>
          </tr>

          <!-- Footer -->
          <tr>
            <td class="footer">
              <p style="margin: 0 0 8px; color: #a1a1aa; font-size: 12px;">
                $note
              </p>
              <p style="margin: 0; color: #52525b; font-size: 11px;">
                Find housing · Trade safely · Only verified · <a href="${AppConstants.webAppUrl}" style="color: #D4A574; text-decoration: none;">plazapro.shop</a>
              </p>
            </td>
          </tr>
        </table>
      </td>
    </tr>
  </table>
</body>
</html>
''';
  }
}
