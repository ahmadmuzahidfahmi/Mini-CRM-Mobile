import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shared visual constants/helpers so the many list/detail/board screens
/// (Customers, Leads, Contacts, Activities, Kanban, Calendar, Dashboard)
/// don't each redefine the same colors and formatting.
const kPrimaryColor = Color(0xFF0891B2);
const kBackgroundColor = Color(0xFFF3F4F6);
const kErrorBg = Color(0xFFFEF2F2);
const kErrorBorder = Color(0xFFFECACA);
const kErrorText = Color(0xFFB91C1C);

Color leadStatusColor(String status) {
  switch (status) {
    case 'Won':
      return const Color(0xFF059669);
    case 'Lost':
      return const Color(0xFFDC2626);
    case 'Qualified':
      return const Color(0xFF2563EB);
    case 'Contacted':
      return const Color(0xFFCA8A04);
    default: // New
      return const Color(0xFF6B7280);
  }
}

Color activityStatusColor(String status) {
  switch (status) {
    case 'Completed':
      return const Color(0xFF059669);
    case 'Cancelled':
      return const Color(0xFF6B7280);
    default: // Pending
      return const Color(0xFFCA8A04);
  }
}

Color customerStatusColor(String status) {
  switch (status) {
    case 'Active':
      return const Color(0xFF059669);
    case 'Inactive':
      return const Color(0xFF6B7280);
    default: // Lead
      return const Color(0xFF2563EB);
  }
}

Color userRoleColor(String role) {
  switch (role) {
    case 'Admin':
      return const Color(0xFF4F46E5);
    case 'Guest':
      return const Color(0xFF6B7280);
    default: // Staff
      return kPrimaryColor;
  }
}

Color userStatusColor(String status) =>
    status == 'Active' ? const Color(0xFF059669) : const Color(0xFFDC2626);

IconData activityTypeIcon(String type) {
  switch (type) {
    case 'Call':
      return Icons.call_outlined;
    case 'Email':
      return Icons.email_outlined;
    case 'Meeting':
      return Icons.groups_outlined;
    case 'Follow-Up':
      return Icons.replay_outlined;
    default:
      return Icons.task_outlined;
  }
}

String formatDate(DateTime? date) {
  if (date == null) return '—';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}

String formatDateTime(DateTime? date) {
  if (date == null) return '—';
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour >= 12 ? 'PM' : 'AM';
  return '${formatDate(date)}, $hour:$minute $period';
}

String formatCurrency(double? value) {
  if (value == null) return '—';
  return 'RM ${value.toStringAsFixed(2)}';
}

/// Coarse "time ago" for the user-admin list's Last Login column, matching
/// the web app's `->diffForHumans()` / "Never".
String formatRelative(DateTime? date) {
  if (date == null) return 'Never';
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  if (diff.inDays < 30) return '${diff.inDays}d ago';
  if (diff.inDays < 365) return '${(diff.inDays / 30).floor()}mo ago';
  return '${(diff.inDays / 365).floor()}y ago';
}

/// Default country code prepended to local numbers (those starting with a
/// single 0) when building a WhatsApp link. '60' = Malaysia — change here
/// if the CRM's contacts are mostly elsewhere.
const kDefaultCountryCode = '60';

/// Turns a stored phone string ("012-345 6789", "+60 12 345 6789",
/// "0060123456789") into the bare international digits wa.me expects
/// ("60123456789"). Best-effort: a number already in an odd format is
/// passed through as digits and WhatsApp decides what to do with it.
String normalizePhoneForWhatsApp(String raw, {String defaultCountryCode = kDefaultCountryCode}) {
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('00')) digits = digits.substring(2); // 00<cc> -> <cc>
  if (digits.startsWith('0')) digits = '$defaultCountryCode${digits.substring(1)}';
  return digits;
}

/// Opens a chat with [phone] in WhatsApp (or the browser fallback if it
/// isn't installed). Shows a SnackBar if nothing can handle the link.
Future<void> openWhatsApp(BuildContext context, String phone) async {
  final uri = Uri.parse('https://wa.me/${normalizePhoneForWhatsApp(phone)}');
  final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!launched && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open WhatsApp.')),
    );
  }
}

/// Opens the device's mail app with a blank message to [email]. Shows a
/// SnackBar if nothing can handle the link. This is the quick "open in my
/// mail app" shortcut — distinct from the in-app compose dialog, which
/// sends through the CRM and logs the email.
Future<void> openEmail(BuildContext context, String email) async {
  final uri = Uri(scheme: 'mailto', path: email.trim());
  final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!launched && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open a mail app.')),
    );
  }
}

/// The email line for a detail screen: envelope icon, the address, and —
/// when there's an address — a button that opens it in the mail app.
Widget emailInfoRow(BuildContext context, String? email) {
  final trimmed = email?.trim() ?? '';
  final hasEmail = trimmed.isNotEmpty;

  return Row(
    children: [
      const Icon(Icons.email_outlined, size: 18, color: Colors.grey),
      const SizedBox(width: 8),
      Expanded(child: Text(hasEmail ? trimmed : 'No email')),
      if (hasEmail)
        IconButton(
          onPressed: () => openEmail(context, trimmed),
          icon: const Icon(Icons.open_in_new, size: 18, color: kPrimaryColor),
          tooltip: 'Open in mail app',
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
    ],
  );
}

/// The phone line for a detail screen: phone icon, the number, and — when
/// there's a number — a WhatsApp button that opens a chat with it.
Widget phoneInfoRow(BuildContext context, String? phone) {
  final trimmed = phone?.trim() ?? '';
  final hasPhone = trimmed.isNotEmpty;

  return Row(
    children: [
      const Icon(Icons.phone_outlined, size: 18, color: Colors.grey),
      const SizedBox(width: 8),
      Expanded(child: Text(hasPhone ? trimmed : 'No phone')),
      if (hasPhone)
        IconButton(
          onPressed: () => openWhatsApp(context, trimmed),
          icon: const Icon(Icons.chat, size: 20, color: Color(0xFF25D366)),
          tooltip: 'Message on WhatsApp',
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
    ],
  );
}

/// A dismissible red banner for provider errorMessage fields — the same
/// box every screen in this app already builds by hand.
Widget errorBanner(String message) {
  return Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: kErrorBg,
      border: Border.all(color: kErrorBorder),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(message, style: const TextStyle(color: kErrorText, fontSize: 13)),
  );
}
