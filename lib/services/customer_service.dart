import '../config/api_config.dart';
import '../models/customer.dart';
import 'api_client.dart';

class CustomerService {
  final ApiClient _client;

  CustomerService(this._client);

  /// GET /api/customers — a single page. Response shape:
  /// { "data": [...], "links": {...}, "meta": {...} }
  Future<List<Customer>> getCustomers({int page = 1}) async {
    final response = await _client.get('${ApiConfig.customers}?page=$page');
    final List<dynamic> data = response['data'] as List<dynamic>;
    return data.map((json) => Customer.fromJson(Map<String, dynamic>.from(json))).toList();
  }

  /// GET /api/customers — every page. The API has no server-side search
  /// or status filter for customers, so screens that need it (the
  /// Customers tab, Dashboard stats, create-screen pickers) pull
  /// everything client-side.
  Future<List<Customer>> getAllCustomers() async {
    final data = await _client.getAllPages(ApiConfig.customers);
    return data.map((json) => Customer.fromJson(Map<String, dynamic>.from(json))).toList();
  }

  /// GET /api/customers/{id} — Laravel auto-wraps a single JsonResource
  /// returned directly from a controller in a top-level "data" key, same
  /// as it does for collections. So this needs unwrapping too, not just
  /// the list endpoint.
  Future<Customer> getCustomer(int id) async {
    final response = await _client.get('${ApiConfig.customers}/$id');
    return Customer.fromJson(Map<String, dynamic>.from(response['data']));
  }

  /// POST /api/customers — wrapped in { success, data, message }.
  Future<Customer> createCustomer(Customer customer) async {
    final response = await _client.post(ApiConfig.customers, customer.toJson());
    return Customer.fromJson(Map<String, dynamic>.from(response['data']));
  }

  /// PUT /api/customers/{id} — wrapped in { success, data, message }.
  Future<Customer> updateCustomer(int id, Customer customer) async {
    final response = await _client.put('${ApiConfig.customers}/$id', customer.toJson());
    return Customer.fromJson(Map<String, dynamic>.from(response['data']));
  }

  /// DELETE /api/customers/{id} — { success, message }, no data to parse.
  Future<void> deleteCustomer(int id) async {
    await _client.delete('${ApiConfig.customers}/$id');
  }
}
