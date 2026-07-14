import 'package:flutter/foundation.dart';

import '../models/restaurant.dart';
import '../repositories/contracts.dart';

/// App-state holder for the single restaurant row (build plan §0 — there is
/// exactly one restaurant and no selector UI). Other providers (cart,
/// order-tracking, admin) read `restaurant?.id` from here to scope queries.
class RestaurantProvider extends ChangeNotifier {
  RestaurantProvider(this._repo);

  final RestaurantRepository _repo;

  Restaurant? _restaurant;
  bool _isLoading = false;
  String? _error;

  Restaurant? get restaurant => _restaurant;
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

  Future<void> regenerateMenuQrToken() async {
    try {
      _restaurant = await _repo.regenerateMenuQrToken();
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }
}