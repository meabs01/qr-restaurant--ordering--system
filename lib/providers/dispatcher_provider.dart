import 'package:flutter/foundation.dart';

import '../models/people.dart';
import '../repositories/http_dispatcher_repository.dart';

class DispatcherProvider extends ChangeNotifier {
  DispatcherProvider(this._repo);
  final HttpDispatcherRepository _repo;

  List<DispatcherInfo> _available = [];
  bool _isLoading = false;
  String? _error;

  List<DispatcherInfo> get available => List.unmodifiable(_available);
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadAvailable() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _available = await _repo.listAvailable();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}