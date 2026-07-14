import 'package:flutter/foundation.dart';

import '../models/people.dart';
import '../models/restaurant.dart';
import '../repositories/contracts.dart';
import '../repositories/http_table_repository.dart';

/// Holds the single restaurant row + the customer's currently-scanned
/// table (if they opened the app via a table QR).
class RestaurantProvider extends ChangeNotifier {
  RestaurantProvider(this._repo, this._tables);

  final RestaurantRepository _repo;
  final HttpTableRepository _tables;

  Restaurant? _restaurant;
  RestaurantTable? _scannedTable;
  bool _isLoading = false;
  String? _error;

  Restaurant? get restaurant => _restaurant;
  RestaurantTable? get scannedTable => _scannedTable;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _restaurant = await _repo.getSingle();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> resolveScannedTable(String token) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _scannedTable = await _tables.lookupByToken(token);
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void clearScannedTable() {
    _scannedTable = null;
    notifyListeners();
  }
}