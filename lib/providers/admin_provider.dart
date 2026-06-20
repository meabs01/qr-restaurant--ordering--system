import 'package:flutter/foundation.dart';
import '../models/menu_item.dart';
import '../models/order.dart';
import '../models/qr_token_model.dart';
import '../repositories/admin_repository.dart';
import '../repositories/menu_repository.dart';
import '../repositories/order_repository.dart';
import '../services/notification_service.dart';

class AdminProvider extends ChangeNotifier {
  AdminProvider({
    required AdminRepository adminRepository,
    required MenuRepository menuRepository,
    required OrderRepository orderRepository,
    required NotificationService notificationService,
  })  : _adminRepository = adminRepository,
        _menuRepository = menuRepository,
        _orderRepository = orderRepository,
        _notificationService = notificationService;

  final AdminRepository _adminRepository;
  final MenuRepository _menuRepository;
  final OrderRepository _orderRepository;
  final NotificationService _notificationService;

  Map<String, dynamic> _analytics = {};
  List<QrToken> _tables = [];
  List<Order> _activeOrders = [];
  List<MenuItem> _menuItems = [];
  bool _isLoading = false;
  String? _error;

  Map<String, dynamic> get analytics => _analytics;
  List<QrToken> get tables => _tables;
  List<Order> get activeOrders => _activeOrders;
  List<MenuItem> get menuItems => _menuItems;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadDashboardData(String restaurantId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final analyticsData = await _adminRepository.getAnalytics(restaurantId);
      final tablesList = await _adminRepository.getRestaurantTables(restaurantId);
      final ordersList = await _orderRepository.getActiveOrders(restaurantId);
      final menuItemsList = await _menuRepository.getMenuItems(restaurantId);

      _analytics = analyticsData;
      _tables = tablesList;
      _activeOrders = ordersList;
      _menuItems = menuItemsList;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> createTable({required String restaurantId, required String tableLabel}) async {
    _error = null;
    notifyListeners();

    try {
      final newTable = await _adminRepository.generateTableQr(
        restaurantId: restaurantId,
        tableLabel: tableLabel,
      );
      _tables.add(newTable);
      
      if (_analytics.containsKey('active_tables')) {
        _analytics['active_tables'] = (_analytics['active_tables'] as int) + 1;
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      notifyListeners();
    }
  }

  Future<void> updateOrderStatus(String orderId, OrderStatus status) async {
    _error = null;
    notifyListeners();

    try {
      final updatedOrder = await _orderRepository.updateOrderStatus(orderId, status);
      
      final index = _activeOrders.indexWhere((o) => o.id == orderId);
      if (index != -1) {
        _activeOrders[index] = updatedOrder;
      }

      if (status == OrderStatus.confirmed) {
        _notificationService.triggerMockNotification(
          'Order Accepted',
          'Order #${orderId.substring(orderId.length - 4)} has been accepted by the kitchen.',
        );
      } else if (status == OrderStatus.ready) {
        _notificationService.triggerMockNotification(
          'Food is Ready!',
          'Order #${orderId.substring(orderId.length - 4)} is ready for pickup or delivery.',
        );
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      notifyListeners();
    }
  }

  Future<void> addMenuItem(MenuItem item) async {
    _error = null;
    notifyListeners();

    try {
      final created = await _menuRepository.createMenuItem(item);
      _menuItems.add(created);
    } catch (e) {
      _error = e.toString();
    } finally {
      notifyListeners();
    }
  }

  Future<void> updateMenuItem(MenuItem item) async {
    _error = null;
    notifyListeners();

    try {
      final updated = await _menuRepository.updateMenuItem(item);
      final index = _menuItems.indexWhere((x) => x.id == item.id);
      if (index != -1) {
        _menuItems[index] = updated;
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      notifyListeners();
    }
  }

  Future<void> removeMenuItem(String itemId) async {
    _error = null;
    notifyListeners();

    try {
      await _menuRepository.deleteMenuItem(itemId);
      _menuItems.removeWhere((x) => x.id == itemId);
    } catch (e) {
      _error = e.toString();
    } finally {
      notifyListeners();
    }
  }
}
