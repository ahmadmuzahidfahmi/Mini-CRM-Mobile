import '../config/api_config.dart';
import '../models/contact.dart';
import 'api_client.dart';

class ContactService {
  final ApiClient _client;

  ContactService(this._client);

  /// GET /api/contacts — every page, unfiltered. Used by the standalone
  /// Contacts tab, which needs client-side search/sort since the API
  /// doesn't support either server-side.
  Future<List<Contact>> getContacts() async {
    final data = await _client.getAllPages(ApiConfig.contacts);
    return data.map((json) => Contact.fromJson(Map<String, dynamic>.from(json))).toList();
  }

  /// GET /api/contacts?company_id=X — uses the company_id filter added to
  /// ContactController::index() specifically to support this screen.
  Future<List<Contact>> getContactsForCustomer(int companyId) async {
    final data = await _client.getAllPages('${ApiConfig.contacts}?company_id=$companyId');
    return data.map((json) => Contact.fromJson(Map<String, dynamic>.from(json))).toList();
  }

  Future<Contact> getContact(int id) async {
    final response = await _client.get('${ApiConfig.contacts}/$id');
    return Contact.fromJson(Map<String, dynamic>.from(response['data']));
  }

  Future<Contact> createContact(Contact contact) async {
    final response = await _client.post(ApiConfig.contacts, contact.toJson());
    return Contact.fromJson(Map<String, dynamic>.from(response['data']));
  }

  Future<Contact> updateContact(int id, Contact contact) async {
    final response = await _client.put('${ApiConfig.contacts}/$id', contact.toJson());
    return Contact.fromJson(Map<String, dynamic>.from(response['data']));
  }

  Future<void> deleteContact(int id) async {
    await _client.delete('${ApiConfig.contacts}/$id');
  }
}
