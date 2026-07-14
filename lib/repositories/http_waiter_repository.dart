import '../models/people.dart';
import '../services/api_client.dart';

abstract class WaiterRepository {
  Future<List<WaiterInfo>> listFree();
  Future<WaiterInfo> setMyStatus(String waiterId, String status);
}

class HttpWaiterRepository implements WaiterRepository {
  HttpWaiterRepository(this._api);
  final ApiClient _api;

  @override
  Future<List<WaiterInfo>> listFree() async {
    final res = await _api.get('/api/waiters/free');
    final rows = (res['waiters'] as List).cast<Map<String, dynamic>>();
    return rows.map(WaiterInfo.fromJson).toList();
  }

  @override
  Future<WaiterInfo> setMyStatus(String waiterId, String status) async {
    final res = await _api.post('/api/waiters/me/status', body: {'status': status});
    return WaiterInfo.fromJson(Map<String, dynamic>.from(res['waiter']));
  }
}