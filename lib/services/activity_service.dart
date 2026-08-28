import '../config/api_config.dart';
import '../models/activity.dart';
import 'api_client.dart';

class ActivityService {
  final ApiClient _client;

  ActivityService(this._client);

  /// GET /api/activities — every page, with the server-side filters the
  /// API actually supports (status/type/contact_id/lead_id). There's no
  /// company_id filter, so "activities for this customer" is built by the
  /// caller unioning contact_id/lead_id results across that customer's
  /// contacts and leads.
  Future<List<Activity>> getActivities({String? status, String? type, int? contactId, int? leadId}) async {
    final params = <String, String>{};
    if (status != null) params['status'] = status;
    if (type != null) params['type'] = type;
    if (contactId != null) params['contact_id'] = '$contactId';
    if (leadId != null) params['lead_id'] = '$leadId';

    final query = params.isEmpty ? '' : '?${Uri(queryParameters: params).query}';
    final data = await _client.getAllPages('${ApiConfig.activities}$query');
    return data.map((json) => Activity.fromJson(Map<String, dynamic>.from(json))).toList();
  }

  Future<Activity> getActivity(int id) async {
    final response = await _client.get('${ApiConfig.activities}/$id');
    return Activity.fromJson(Map<String, dynamic>.from(response['data']));
  }

  /// POST /api/activities — must include contactId or leadId, or the
  /// server rejects with a 422 ("An activity must be linked to a Lead or
  /// a Contact."). Company_ID is not accepted here even though it's part
  /// of the model — creation only supports linking via Lead or Contact.
  Future<Activity> createActivity({
    required String type,
    required String subject,
    String? detail,
    DateTime? deadline,
    int? contactId,
    int? leadId,
    int? assignedTo,
  }) async {
    final response = await _client.post(ApiConfig.activities, {
      'Activity_Type': type,
      'Subject': subject,
      'Activity_Detail': detail,
      'Dead_Line': deadline?.toIso8601String(),
      'Contact_ID': contactId,
      'Lead_ID': leadId,
      'Assigned_To': assignedTo,
    });
    return Activity.fromJson(Map<String, dynamic>.from(response['data']));
  }

  Future<Activity> updateActivity(
    int id, {
    String? type,
    String? subject,
    String? detail,
    DateTime? deadline,
    String? status,
  }) async {
    final body = <String, dynamic>{};
    if (type != null) body['Activity_Type'] = type;
    if (subject != null) body['Subject'] = subject;
    if (detail != null) body['Activity_Detail'] = detail;
    if (deadline != null) body['Dead_Line'] = deadline.toIso8601String();
    if (status != null) body['Status'] = status;

    final response = await _client.put('${ApiConfig.activities}/$id', body);
    return Activity.fromJson(Map<String, dynamic>.from(response['data']));
  }

  Future<Activity> completeActivity(int id) => updateActivity(id, status: 'Completed');

  Future<Activity> cancelActivity(int id) => updateActivity(id, status: 'Cancelled');

  Future<void> deleteActivity(int id) async {
    await _client.delete('${ApiConfig.activities}/$id');
  }
}
