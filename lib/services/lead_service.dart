import '../config/api_config.dart';
import '../models/lead.dart';
import 'api_client.dart';

class LeadService {
  final ApiClient _client;

  LeadService(this._client);

  static const String _leadsUrl = '${ApiConfig.baseUrl}/leads';

  /// GET /api/leads — a single page.
  Future<List<Lead>> getLeads({int page = 1}) async {
    final response = await _client.get('$_leadsUrl?page=$page');
    final List<dynamic> data = response['data'] as List<dynamic>;
    return data.map((json) => Lead.fromJson(Map<String, dynamic>.from(json))).toList();
  }

  /// GET /api/leads — every page. Needed for client-side search/status
  /// filter on the main Leads tab and for grouping into Kanban columns
  /// (the API doesn't filter or sort by status server-side).
  Future<List<Lead>> getAllLeads() async {
    final data = await _client.getAllPages(_leadsUrl);
    return data.map((json) => Lead.fromJson(Map<String, dynamic>.from(json))).toList();
  }

  /// GET /api/leads?company_id=X — uses the company_id filter added to
  /// LeadController::index() specifically to support the customer detail screen.
  Future<List<Lead>> getLeadsForCustomer(int companyId) async {
    final response = await _client.get('$_leadsUrl?company_id=$companyId');
    final List<dynamic> data = response['data'] as List<dynamic>;
    return data.map((json) => Lead.fromJson(Map<String, dynamic>.from(json))).toList();
  }

  /// GET /api/leads/{id} — like CustomerController::show(), a single
  /// JsonResource returned directly from a controller is auto-wrapped in
  /// "data" by Laravel, so this unwraps it the same way.
  Future<Lead> getLead(int id) async {
    final response = await _client.get('$_leadsUrl/$id');
    return Lead.fromJson(Map<String, dynamic>.from(response['data']));
  }

  Future<Lead> createLead({
    required String name,
    required int companyId,
    String? source,
    required String status,
    double? estimatedValue,
  }) async {
    final response = await _client.post(_leadsUrl, {
      'Lead_Name': name,
      'Company_ID': companyId,
      'Source': source,
      'Status': status,
      'Estimated_Value': estimatedValue,
    });
    return Lead.fromJson(Map<String, dynamic>.from(response['data']));
  }

  /// PUT /api/leads/{id}. Name and Status always send (the edit form
  /// requires both), but Source and Estimated_Value are always included
  /// too — even when null — rather than only-if-non-null.
  ///
  /// That used to be conditional ("include the key only if the parsed
  /// value isn't null"), which silently broke editing: any input that
  /// didn't parse as a plain double — a stray comma, a currency symbol,
  /// a decimal-comma from a non-"." keyboard locale, or just clearing the
  /// field to remove a value — produced `null` from `double.tryParse`,
  /// which meant the key was dropped from the request entirely. The API
  /// then left the old value untouched, so from the user's side the edit
  /// looked like it silently did nothing. Sending the field unconditionally
  /// makes the request always reflect exactly what's in the form,
  /// including an intentional clear — see also the added form validator
  /// in lead_detail_screen.dart, which now catches unparseable input
  /// before it ever gets here instead of letting it vanish as null.
  Future<Lead> updateLead(
    int id, {
    required String name,
    String? source,
    required String status,
    double? estimatedValue,
  }) async {
    final body = <String, dynamic>{
      'Lead_Name': name,
      'Source': source,
      'Status': status,
      'Estimated_Value': estimatedValue,
    };

    final response = await _client.put('$_leadsUrl/$id', body);
    return Lead.fromJson(Map<String, dynamic>.from(response['data']));
  }

  Future<void> deleteLead(int id) async {
    await _client.delete('$_leadsUrl/$id');
  }
}
