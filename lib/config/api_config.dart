/// Central place for API configuration. Only this file should ever need
/// editing when your Laravel server's address changes.
class ApiConfig {
  /// Flip this one flag to switch every URL in the app between your local
  /// Laragon server and the live VPS — no more manually editing baseUrl
  /// back and forth. true = minicrm.it.com, false = local Laragon.
  static const bool useProduction = true;

  /// Android emulator only. "localhost" from the emulator's own point of
  /// view means the emulator itself, not your host PC — 10.0.2.2 is a
  /// special alias Android provides that routes back to the host.
  ///
  /// Confirmed from your local browser URL: http://localhost/Mini%20CRM/public/login
  /// The %20 is just an encoded space from the "Mini CRM" folder name.
  ///
  /// For a REAL physical phone instead of the emulator, neither localhost
  /// nor 10.0.2.2 will work — swap this to your PC's LAN IP instead (e.g.
  /// http://192.168.1.50/Mini%20CRM/public/api), with both devices on the
  /// same WiFi network and Windows Firewall allowing inbound connections
  /// to Apache/Laragon.
  static const String _localBaseUrl = 'http://10.0.2.2/Mini%20CRM/public/api';

  static const String _productionBaseUrl = 'https://minicrm.it.com/api';

  static const String baseUrl = useProduction ? _productionBaseUrl : _localBaseUrl;

  static const String login = '$baseUrl/login';
  static const String logout = '$baseUrl/logout';
  static const String user = '$baseUrl/user';

  /// Profile + user administration. These routes don't exist on the
  /// Laravel side yet — see docs/mobile_api_contract.md for the shapes the
  /// Flutter client expects. Until they're deployed, the Profile screen's
  /// "My Work" section still works (it's derived from /leads + /activities)
  /// but Save / Change password / Manage Users will surface an error.
  static const String profile = '$baseUrl/profile';
  static const String profilePassword = '$baseUrl/profile/password';
  static const String users = '$baseUrl/users';

  static const String customers = '$baseUrl/customers';
  static const String leads = '$baseUrl/leads';
  static const String contacts = '$baseUrl/contacts';
  static const String activities = '$baseUrl/activities';
  static const String emailsSend = '$baseUrl/emails/send';

  /// File attachments. Served by Api\AttachmentController on the Laravel
  /// side — see docs/mobile_api_contract.md. The server writes every upload
  /// to both the VPS disk and Google Drive; the mobile client just uploads
  /// here and the server handles both copies.
  static const String attachments = '$baseUrl/attachments';

  /// How long to wait before giving up on a request. Prevents the app
  /// hanging forever if the server is unreachable.
  static const Duration timeout = Duration(seconds: 10);
}