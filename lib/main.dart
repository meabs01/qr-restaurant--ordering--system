import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';

import 'config/api_config.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/dispatcher_provider.dart';
import 'providers/menu_provider.dart';
import 'providers/order_provider.dart';
import 'providers/restaurant_provider.dart';
import 'providers/waiter_provider.dart';
import 'repositories/contracts.dart';
import 'repositories/http_dispatcher_repository.dart';
import 'repositories/http_menu_repository.dart';
import 'repositories/http_order_lookup_repository.dart';
import 'repositories/http_order_repository.dart';
import 'repositories/http_payment_repository.dart';
import 'repositories/http_remote_order_repository.dart';
import 'repositories/http_restaurant_repository.dart';
import 'repositories/http_table_repository.dart';
import 'repositories/http_waiter_order_repository.dart';
import 'repositories/http_waiter_repository.dart';
import 'routes/app_router.dart';
import 'services/api_client.dart';
import 'services/app_lock_service.dart';
import 'services/auth_api.dart';
import 'services/secure_token_storage_service.dart';
import 'widgets/app_lock_root.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Load .env before any ApiConfig.* read so baseUrl is available during the
  // widget tree build. Missing/invalid file is tolerated: ApiConfig falls back
  // to --dart-define and (if neither is set) throws a clear error below.
  try {
    await dotenv.load(fileName: 'assets/.env');
  } catch (_) {
    // .env not bundled or unreadable — only fatal if no override either.
  }
  if (!ApiConfig.isConfigured) {
    throw StateError(
      'API_BASE_URL is not set. Add it to assets/.env or pass '
      '--dart-define=API_BASE_URL=https://your-backend.onrender.com',
    );
  }
  runApp(const MelodianApp());
}

class MelodianApp extends StatefulWidget {
  const MelodianApp({super.key});

  @override
  State<MelodianApp> createState() => _MelodianAppState();
}

class _MelodianAppState extends State<MelodianApp> {
  late final SecureTokenStorageService _storage;
  late final ApiClient _apiClient;
  late final AuthApi _authApi;
  late final RestaurantRepository _restaurantRepository;
  late final HttpTableRepository _tableRepository;
  late final HttpMenuRepository _menuRepository;
  late final HttpWaiterRepository _waiterRepository;
  late final HttpOrderRepository _orderRepository;
  late final HttpPaymentRepository _paymentRepository;
  late final HttpWaiterOrderRepository _waiterOrderRepository;
  late final HttpOrderLookupRepository _orderLookupRepository;
  late final HttpDispatcherRepository _dispatcherRepository;
  late final HttpRemoteOrderRepository _remoteOrderRepository;
  late final AuthProvider _authProvider;
  late final AppLockService _appLockService;

  @override
  void initState() {
    super.initState();
    _storage = const SecureTokenStorageService();
    _apiClient = ApiClient(tokenProvider: () => _storage.readAccessToken());
    _authApi = AuthApi(_apiClient);
    _restaurantRepository = HttpRestaurantRepository(_apiClient);
    _tableRepository = HttpTableRepository(_apiClient);
    _menuRepository = HttpMenuRepository(_apiClient);
    _waiterRepository = HttpWaiterRepository(_apiClient);
    _orderRepository = HttpOrderRepository(_apiClient);
    _paymentRepository = HttpPaymentRepository(_apiClient);
    _waiterOrderRepository = HttpWaiterOrderRepository(_apiClient);
    _orderLookupRepository = HttpOrderLookupRepository(_apiClient);
    _dispatcherRepository = HttpDispatcherRepository(_apiClient);
    _remoteOrderRepository = HttpRemoteOrderRepository(_apiClient);
    _authProvider = AuthProvider(
      api: _authApi,
      storage: _storage,
      apiClient: _apiClient,
    );
    _authProvider.initialize();
    _appLockService = AppLockService(_storage);
    _appLockService.load();
  }

  @override
  void dispose() {
    _authProvider.dispose();
    _appLockService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: _authProvider),
        ChangeNotifierProvider<RestaurantProvider>(
          create: (_) => RestaurantProvider(_restaurantRepository, _tableRepository),
        ),
        ChangeNotifierProvider<MenuProvider>(
          create: (_) => MenuProvider(_menuRepository),
        ),
        ChangeNotifierProvider<WaiterProvider>(
          create: (_) => WaiterProvider(_waiterRepository),
        ),
        ChangeNotifierProvider<CartProvider>(
          create: (_) => CartProvider(_orderRepository),
        ),
        ChangeNotifierProvider<OrderProvider>(
          create: (_) => OrderProvider(_paymentRepository),
        ),
        ChangeNotifierProvider<WaiterOrderProvider>(
          create: (_) => WaiterOrderProvider(_waiterOrderRepository),
        ),
        // Repositories + the HTTP client, exposed for screens that read them
        // directly (admin tables/staff/analytics/orders, tracker, dispatcher).
        Provider<ApiClient>.value(value: _apiClient),
        Provider<HttpTableRepository>.value(value: _tableRepository),
        Provider<HttpMenuRepository>.value(value: _menuRepository),
        Provider<HttpWaiterRepository>.value(value: _waiterRepository),
        Provider<HttpOrderRepository>.value(value: _orderRepository),
        Provider<HttpPaymentRepository>.value(value: _paymentRepository),
        Provider<HttpOrderLookupRepository>.value(value: _orderLookupRepository),
        Provider<HttpDispatcherRepository>.value(value: _dispatcherRepository),
        Provider<HttpRemoteOrderRepository>.value(value: _remoteOrderRepository),
        ChangeNotifierProvider<DispatcherProvider>(
          create: (_) => DispatcherProvider(_dispatcherRepository),
        ),
        ChangeNotifierProvider<AppLockService>.value(value: _appLockService),
      ],
      child: Builder(
        builder: (context) {
          final router = AppRouter(_authProvider).router;
          return MaterialApp.router(
            title: 'Melodian',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              useMaterial3: true,
              colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF6600)),
              appBarTheme: const AppBarTheme(centerTitle: true),
            ),
            routerConfig: router,
            builder: (context, child) => AppLockRoot(child: child ?? const SizedBox.shrink()),
          );
        },
      ),
    );
  }
}