import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config/api_config.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/menu_provider.dart';
import 'providers/restaurant_provider.dart';
import 'providers/waiter_provider.dart';
import 'repositories/contracts.dart';
import 'repositories/http_menu_repository.dart';
import 'repositories/http_order_repository.dart';
import 'repositories/http_restaurant_repository.dart';
import 'repositories/http_table_repository.dart';
import 'repositories/http_waiter_repository.dart';
import 'routes/app_router.dart';
import 'services/api_client.dart';
import 'services/auth_api.dart';
import 'services/secure_token_storage_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (!ApiConfig.isConfigured) {
    throw StateError(
      'API_BASE_URL is not set. Run with '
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
  late final AuthProvider _authProvider;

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
    _authProvider = AuthProvider(
      api: _authApi,
      storage: _storage,
      apiClient: _apiClient,
    );
    _authProvider.initialize();
  }

  @override
  void dispose() {
    _authProvider.dispose();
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
          );
        },
      ),
    );
  }
}