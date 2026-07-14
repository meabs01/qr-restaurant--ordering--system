/// Repository contracts for the Melodian backend. Concrete HTTP-backed
/// implementations live alongside this file (`http_*_repository.dart`). They
/// talk to the Node + Express backend on Render; Supabase is used only as
/// managed Postgres.
///
/// Per build plan §0 ("Single restaurant only"), the restaurant repo returns
/// the single row; no listing/selection. Other repos scope queries to that
/// restaurant via `restaurantId` passed in by the caller — the calling provider
/// resolves it from app state.
library;

import '../models/app_user.dart';
import '../models/menu_item.dart';
import '../models/order.dart';
import '../models/qr_token.dart';
import '../models/restaurant.dart';
import '../models/user_role.dart';

abstract class AuthRepository {
  Future<AppUser?> restoreSession();
  Future<AppUser> login({required String email, required String password});
  Future<AppUser> register({
    required String email,
    required String password,
    required UserRole role,
    required String fullName,
    String? phone,
  });
  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  });
  Future<void> logout();
}

abstract class RestaurantRepository {
  /// Fetches the single restaurant row. Throws if zero or more than one row
  /// is present (per §0 invariant).
  Future<Restaurant> getSingle();

  /// Regenerates the static menu-discovery QR token for the restaurant.
  /// Used by the admin's "Print QR" screen (Touchpoint 1).
  Future<Restaurant> regenerateMenuQrToken();
}

abstract class MenuRepository {
  Future<List<MenuItem>> listAvailable(String restaurantId);
  Future<List<MenuItem>> listAll(String restaurantId);
  Future<MenuItem> create(MenuItem item);
  Future<MenuItem> update(MenuItem item);
  Future<void> delete(String id);
}

class OrderInput {
  const OrderInput({
    required this.restaurantId,
    required this.deliveryAddress,
    required this.items,
  });

  final String restaurantId;
  final String deliveryAddress;
  final List<OrderLineInput> items;
}

class OrderLineInput {
  const OrderLineInput({required this.menuItemId, required this.quantity});
  final String menuItemId;
  final int quantity;
}

abstract class OrderRepository {
  /// Customer: places a new order. Order starts at `placed`.
  Future<Order> place(String customerId, OrderInput input);

  /// Read a single order by id.
  Future<Order> getById(String orderId);

  /// Dispatch agent: list orders assigned to me.
  /// Admin: list orders for the restaurant.
  Future<List<Order>> listForDispatchAgent(String agentId);
  Future<List<Order>> listForRestaurant(String restaurantId);

  /// Subscribes to status changes for one order. Self-healing per §2 item 7:
  /// the provider also calls getById() on subscription to catch missed events.
  Stream<Order> watchStatus(String orderId);

  /// Assigns an order to a dispatch agent. Admin-only transition.
  Future<Order> assignDispatchAgent(String orderId, String agentId);

  /// Dispatch agent: marks an order as `out_for_delivery`. Issues a delivery
  /// QR token via the atomic consume pattern.
  Future<QrToken> markOutForDelivery(String orderId);

  /// Admin: cancel an order. Allowed only from `placed` or `payment_confirmed`.
  Future<Order> cancel(String orderId);
}

abstract class QrTokenRepository {
  /// Customer calls this after `payment_confirmed` to get the dispatch token.
  Future<QrToken> issueDispatchToken(String orderId, {Duration ttl});

  /// Dispatch agent calls this when accepting an order to get the delivery token.
  Future<QrToken> issueDeliveryToken(String orderId, {Duration ttl});

  /// Atomic consume per §2 items 2 and 3. Single round-trip to the
  /// `consume_qr_token(token_text)` Postgres function. Returns a typed result
  /// with distinct error codes for the UI per build plan §4.
  Future<ConsumeQrTokenResult> consume(String tokenText);
}

class ConsumeQrTokenResult {
  const ConsumeQrTokenResult({
    required this.valid,
    required this.errorCode,
    this.purpose,
    this.orderId,
    this.consumedAt,
  });

  final bool valid;
  final ConsumeQrError? errorCode;
  final QrTokenPurpose? purpose;
  final String? orderId;
  final DateTime? consumedAt;
}

enum ConsumeQrError {
  tokenNotFound,
  tokenAlreadyUsed,
  tokenExpired,
  unknown,
}