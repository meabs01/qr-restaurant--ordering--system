import 'package:flutter/foundation.dart';

import '../models/people.dart';
import '../repositories/http_waiter_repository.dart';

class WaiterProvider extends ChangeNotifier {
  WaiterProvider(this._repo);
  final HttpWaiterRepository _repo;

  List<WaiterInfo> _free = [];
  bool _isLoading = false;
  String? _error;

  List<WaiterInfo> get free => List.unmodifiable(_free);
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadFree() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _free = await _repo.listFree();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<WaiterInfo> setMyStatus(String waiterId, String status) async {
    final w = await _repo.setMyStatus(waiterId, status);
    notifyListeners();
    return w;
  }
}