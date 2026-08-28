import '../config/api_config.dart';
import 'api_client.dart';

class EmailService {
  final ApiClient _client;

  EmailService(this._client);

  /// POST /api/emails/send — sends via the server's Resend mailer and
  /// logs a completed Email-type Activity automatically. Requires either
  /// contactId or companyId (the recipient's on-file email address);
  /// leadId is optional and just tags the resulting Activity.
  Future<String> sendEmail({
    int? contactId,
    int? companyId,
    int? leadId,
    required String subject,
    required String body,
  }) async {
    final response = await _client.post(ApiConfig.emailsSend, {
      'Contact_ID': contactId,
      'Company_ID': companyId,
      'Lead_ID': leadId,
      'Subject': subject,
      'Body': body,
    });
    return response['message'] as String? ?? 'Email sent.';
  }
}
