import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import '../models/sama_models.dart';
import 'embedded_json_server.dart';

/// Store centralisé Sama Sagnsé Mobile v2.
/// Par défaut, fonctionne 100 % en autonomie grâce à `EmbeddedJsonServer`
/// (fichier JSON persistant sur la mémoire du téléphone, sans besoin du PC).
/// Passer `--dart-define=USE_REMOTE_API=true` pour se connecter à un serveur distant.
class SamaAppStore extends ChangeNotifier {
  SamaAppStore({
    String? apiBaseUrl,
    bool? useEmbeddedJson,
  })  : apiBaseUrl = apiBaseUrl ?? _resolveDefaultApiBaseUrl(),
        useEmbeddedJson = useEmbeddedJson ??
            !const bool.fromEnvironment('USE_REMOTE_API', defaultValue: false) {
    refreshCatalog();
  }

  static String _resolveDefaultApiBaseUrl() {
    const envUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');
    if (envUrl.isNotEmpty) return envUrl;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8008/api/v1';
    }
    return 'http://localhost:8008/api/v1';
  }

  final String apiBaseUrl;
  final bool useEmbeddedJson;
  final EmbeddedJsonServer _jsonServer = EmbeddedJsonServer();

  AppUser? currentUser;
  String? authToken;

  int currentTabIndex = 0;
  bool isLoading = false;
  String selectedCategorySlug = '';

  List<FabricCategory> categories = [];
  List<FabricProduct> products = [];
  List<DeliveryZone> deliveryZones = [];
  final List<CartItem> cart = [];
  List<CustomerOrder> myOrders = [];
  List<CustomerOrder> courierOrders = [];
  List<CustomerOrder> adminOrders = [];
  List<AppUser> adminCouriers = [];
  AdminStatsSummary? adminStats;

  String selectedColorFilter = '';

  void setTab(int index, {String? categorySlug}) {
    currentTabIndex = index;
    if (categorySlug != null) selectedCategorySlug = categorySlug;
    notifyListeners();
  }

  void setCategoryFilter(String slug) {
    selectedCategorySlug = slug;
    notifyListeners();
  }

  void setColorFilter(String color) {
    selectedColorFilter = color;
    notifyListeners();
  }

  List<String> get availableColors {
    final set = <String>{};
    for (final p in products) {
      for (final c in p.colors) {
        if (c.trim().isNotEmpty) set.add(c.trim());
      }
    }
    final list = set.toList()..sort();
    return list;
  }

  Future<dynamic> _httpRequest(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    if (useEmbeddedJson) {
      return _jsonServer.handleRequest(
        method,
        path,
        body: body,
        currentUserId: currentUser?.id,
      );
    }

    final uri = Uri.parse('$apiBaseUrl$path');
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (authToken != null) {
      headers['Authorization'] = 'Bearer $authToken';
    }
    http.Response response;
    if (method == 'POST') {
      response = await http
          .post(uri, headers: headers, body: body != null ? jsonEncode(body) : null)
          .timeout(const Duration(seconds: 6));
    } else if (method == 'PATCH') {
      response = await http
          .patch(uri, headers: headers, body: body != null ? jsonEncode(body) : null)
          .timeout(const Duration(seconds: 6));
    } else if (method == 'DELETE') {
      response = await http
          .delete(uri, headers: headers)
          .timeout(const Duration(seconds: 6));
    } else {
      response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 6));
    }

    if (response.statusCode == 204) return null;
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }
    final detail = (decoded is Map<String, dynamic>)
        ? (decoded['detail']?.toString() ?? 'Erreur serveur')
        : 'Erreur HTTP ${response.statusCode}';
    throw Exception(detail);
  }

  Future<void> login({
    required String phone,
    required String password,
    required UserRole role,
    String? specialAdminId,
    bool preserveTab = false,
  }) async {
    final data = await _httpRequest(
      'POST',
      '/auth/login',
      body: {
        'phone': phone.trim(),
        'password': password,
        'role': role.apiValue,
        if (role == UserRole.admin) 'special_admin_id': specialAdminId?.trim(),
      },
    ) as Map<String, dynamic>;

    authToken = data['access_token'] as String;
    currentUser = AppUser.fromJson(data['user'] as Map<String, dynamic>);
    if (!preserveTab) currentTabIndex = 0;
    await refreshRoleData();
    notifyListeners();
  }

  Future<String?> register({
    required String firstName,
    required String lastName,
    required String phone,
    required String password,
    String? email,
    required UserRole role,
    bool preserveTab = false,
  }) async {
    final data = await _httpRequest(
      'POST',
      '/auth/register',
      body: {
        'first_name': firstName.trim(),
        'last_name': lastName.trim(),
        'phone': phone.trim(),
        'password': password,
        if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        'role': role.apiValue,
      },
    ) as Map<String, dynamic>;

    if (data['pending_activation'] == true) {
      return (data['message'] as String?) ??
          "Votre compte livreur est en attente d'activation par l'administrateur.";
    }

    authToken = data['access_token'] as String;
    currentUser = AppUser.fromJson(data['user'] as Map<String, dynamic>);
    if (!preserveTab) currentTabIndex = 0;
    await refreshRoleData();
    notifyListeners();
    return null;
  }

  void logout() {
    authToken = null;
    currentUser = null;
    cart.clear();
    myOrders = [];
    courierOrders = [];
    adminOrders = [];
    adminCouriers = [];
    adminStats = null;
    currentTabIndex = 0;
    notifyListeners();
  }

  Future<void> refreshCatalog() async {
    isLoading = true;
    notifyListeners();
    try {
      final catsJson = await _httpRequest('GET', '/catalog/categories');
      final prodsJson = await _httpRequest('GET', '/catalog/products');
      final zonesJson = await _httpRequest('GET', '/delivery/zones');

      if (catsJson is List) {
        categories = catsJson
            .map((e) => FabricCategory.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      if (prodsJson is Map<String, dynamic> && prodsJson['items'] is List) {
        products = (prodsJson['items'] as List)
            .map((e) => FabricProduct.fromJson(e as Map<String, dynamic>))
            .toList();
      }
      if (zonesJson is List) {
        deliveryZones = zonesJson
            .map((e) => DeliveryZone.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      // keep existing state if backend temporarily unreachable
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshRoleData() async {
    await refreshCatalog();
    if (currentUser == null) return;
    if (currentUser!.role == UserRole.client) {
      await loadMyOrders();
    } else if (currentUser!.role == UserRole.courier) {
      await loadCourierOrders();
    } else if (currentUser!.role == UserRole.admin) {
      await Future.wait([
        loadAdminStats(),
        loadAdminOrders(),
        loadAdminCouriers(),
      ]);
    }
  }

  Future<void> recordProductView(FabricProduct product) async {
    try {
      final res = await _httpRequest(
        'POST',
        '/catalog/products/${product.id}/view',
      ) as Map<String, dynamic>;
      product.viewsCount = (res['views_count'] as num).toInt();
      notifyListeners();
    } catch (_) {}
  }

  List<FabricProduct> filteredProducts({
    String search = '',
    bool inStockOnly = false,
  }) {
    return products.where((p) {
      if (selectedCategorySlug.isNotEmpty &&
          p.categorySlug != selectedCategorySlug) {
        return false;
      }
      if (selectedColorFilter.isNotEmpty) {
        final cLower = selectedColorFilter.toLowerCase();
        if (!p.colors.any((c) => c.toLowerCase().contains(cLower))) {
          return false;
        }
      }
      if (inStockOnly && !p.inStock) return false;
      if (search.trim().isNotEmpty) {
        final q = search.toLowerCase();
        return p.name.toLowerCase().contains(q) ||
            p.material.toLowerCase().contains(q) ||
            p.categoryName.toLowerCase().contains(q) ||
            p.colors.any((c) => c.toLowerCase().contains(q));
      }
      return true;
    }).toList();
  }

  int get cartSubtotalFcfa =>
      cart.fold(0, (sum, item) => sum + item.lineTotalFcfa);

  void addToCart(FabricProduct product, double quantity) {
    final idx = cart.indexWhere((i) => i.product.id == product.id);
    if (idx >= 0) {
      final next = (cart[idx].quantity + quantity)
          .clamp(product.minOrderQty, product.stockQuantity);
      cart[idx].quantity = double.parse(next.toStringAsFixed(2));
    } else {
      final clamped = quantity.clamp(product.minOrderQty, product.stockQuantity);
      cart.add(
        CartItem(
          product: product,
          quantity: double.parse(clamped.toStringAsFixed(2)),
        ),
      );
    }
    notifyListeners();
  }

  void removeFromCart(String productId) {
    cart.removeWhere((i) => i.product.id == productId);
    notifyListeners();
  }

  Future<CustomerOrder> placeOrder({
    required DeliveryMethod deliveryMethod,
    DeliveryZone? zone,
    required String address,
    double? lat,
    double? lng,
    String? tailorWorkshopName,
    String? tailorPhone,
    required SimulatedPaymentMethod paymentMethod,
  }) async {
    final needsZone = deliveryMethod == DeliveryMethod.homeDelivery ||
        deliveryMethod == DeliveryMethod.tailorDelivery;
    final data = await _httpRequest(
      'POST',
      '/orders',
      body: {
        'delivery_method': deliveryMethod.apiValue,
        'delivery_zone_id': needsZone ? zone?.id : null,
        'delivery_address': address,
        'customer_lat': deliveryMethod == DeliveryMethod.tailorDelivery
            ? null
            : lat,
        'customer_lng': deliveryMethod == DeliveryMethod.tailorDelivery
            ? null
            : lng,
        if (tailorWorkshopName != null && tailorWorkshopName.trim().isNotEmpty)
          'tailor_workshop_name': tailorWorkshopName.trim(),
        if (tailorPhone != null && tailorPhone.trim().isNotEmpty)
          'tailor_phone': tailorPhone.trim(),
        'payment_method': paymentMethod.apiValue,
        'items': cart
            .map((c) => {'product_id': c.product.id, 'quantity': c.quantity})
            .toList(),
      },
    ) as Map<String, dynamic>;

    final created = CustomerOrder.fromJson(data);
    cart.clear();
    await refreshCatalog();
    await loadMyOrders();
    return created;
  }

  Future<void> loadMyOrders() async {
    final list = await _httpRequest('GET', '/orders/my');
    if (list is List) {
      myOrders = list
          .map((e) => CustomerOrder.fromJson(e as Map<String, dynamic>))
          .toList();
      notifyListeners();
    }
  }

  Future<void> cancelOrder(String orderId) async {
    await _httpRequest('POST', '/orders/$orderId/cancel');
    await refreshCatalog();
    await loadMyOrders();
  }

  Future<void> requestOrderCancellation(String orderId, String reason) async {
    await _httpRequest(
      'POST',
      '/orders/$orderId/cancel-request',
      body: {'reason': reason.trim()},
    );
    await loadMyOrders();
  }

  Future<void> submitOrderReview(
    String orderId, {
    required int deliveryRating,
    required int productRating,
    String? comment,
  }) async {
    await _httpRequest(
      'POST',
      '/orders/$orderId/review',
      body: {
        'delivery_rating': deliveryRating,
        'product_rating': productRating,
        if (comment != null && comment.trim().isNotEmpty)
          'comment': comment.trim(),
      },
    );
    await loadMyOrders();
  }

  static const MethodChannel _phoneChannel =
      MethodChannel('com.samasagnse.mobile/phone');

  static Future<bool> dialPhone(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (cleaned.isEmpty) return false;
    try {
      final ok = await _phoneChannel.invokeMethod<bool>(
        'dialPhone',
        {'phone': cleaned},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> loadCourierOrders() async {
    final list = await _httpRequest('GET', '/courier/orders');
    if (list is List) {
      courierOrders = list
          .map((e) => CustomerOrder.fromJson(e as Map<String, dynamic>))
          .toList();
      notifyListeners();
    }
  }

  Future<void> startCourierCourse(String orderId) async {
    await _httpRequest(
      'POST',
      '/courier/orders/$orderId/start',
      body: {'courier_lat': kStoreLat, 'courier_lng': kStoreLng},
    );
    await loadCourierOrders();
  }

  Future<void> completeCourierCourse(String orderId) async {
    await _httpRequest('POST', '/courier/orders/$orderId/complete');
    await loadCourierOrders();
  }

  Future<void> loadAdminStats() async {
    final data = await _httpRequest('GET', '/admin/stats');
    if (data is Map<String, dynamic>) {
      adminStats = AdminStatsSummary.fromJson(data);
      notifyListeners();
    }
  }

  Future<void> loadAdminOrders() async {
    final list = await _httpRequest('GET', '/admin/orders');
    if (list is List) {
      adminOrders = list
          .map((e) => CustomerOrder.fromJson(e as Map<String, dynamic>))
          .toList();
      notifyListeners();
    }
  }

  Future<void> loadAdminCouriers() async {
    final list = await _httpRequest('GET', '/admin/users?role=COURIER');
    if (list is List) {
      adminCouriers = list
          .map((e) => AppUser.fromJson(e as Map<String, dynamic>))
          .toList();
      notifyListeners();
    }
  }

  Future<void> adminSaveProduct({
    String? productId,
    required String categoryId,
    required String sku,
    required String name,
    required int priceFcfa,
    required double minOrderQty,
    required double qtyStep,
    required double stockQuantity,
    List<String> imageUrls = const [],
    String? imageUrl,
    List<String> colors = const [],
    List<String> videos = const [],
    String? description,
  }) async {
    final resolvedImages = imageUrls.isNotEmpty
        ? imageUrls
        : [
            if (imageUrl != null && imageUrl.trim().isNotEmpty) imageUrl.trim(),
          ];

    final payload = {
      'category_id': categoryId,
      'sku': sku.trim(),
      'name': name.trim(),
      'price_fcfa': priceFcfa,
      'min_order_qty': minOrderQty,
      'qty_step': qtyStep,
      'stock_quantity': stockQuantity,
      'unit_label': 'mètre',
      'colors': colors,
      'videos': videos,
      'description': description?.trim() ?? '',
      'images': [
        for (int i = 0; i < resolvedImages.length; i++)
          {
            'image_url': resolvedImages[i],
            'alt_text': '$name — ${i + 1}',
            'aspect_type': i == 0 ? 'WORN_4_5' : 'TEXTURE_1_1',
            'is_primary': i == 0,
            'display_order': i,
          },
      ],
    };

    if (productId == null) {
      await _httpRequest('POST', '/catalog/admin/products', body: payload);
    } else {
      await _httpRequest(
        'PATCH',
        '/catalog/admin/products/$productId',
        body: payload,
      );
    }
    await refreshCatalog();
    await loadAdminStats();
  }

  Future<void> adminUpdateOrderStatus(
    String orderId, {
    OrderStatus? status,
    String? courierId,
    String? cancellationDecision,
  }) async {
    final body = <String, dynamic>{};
    if (status != null) body['status'] = status.apiValue;
    if (courierId != null) {
      body['courier_id'] = courierId.isEmpty ? null : courierId;
    }
    if (cancellationDecision != null) {
      body['cancellation_decision'] = cancellationDecision;
    }
    await _httpRequest('PATCH', '/admin/orders/$orderId', body: body);
    await refreshCatalog();
    await loadAdminOrders();
    await loadAdminStats();
  }

  Future<void> adminCreateCourier({
    required String firstName,
    required String lastName,
    required String phone,
    required String password,
  }) async {
    await _httpRequest(
      'POST',
      '/admin/users',
      body: {
        'first_name': firstName.trim(),
        'last_name': lastName.trim(),
        'phone': phone.trim(),
        'password': password,
        'role': 'COURIER',
        'is_active': true,
      },
    );
    await loadAdminCouriers();
    await loadAdminStats();
  }

  Future<void> adminSetUserActive(String userId, bool isActive) async {
    await _httpRequest(
      'PATCH',
      '/admin/users/$userId/status',
      body: {'is_active': isActive},
    );
    await loadAdminCouriers();
  }

  Future<void> adminUpdateZoneFee(String zoneId, int feeFcfa) async {
    await _httpRequest(
      'PATCH',
      '/delivery/admin/zones/$zoneId',
      body: {'fee_fcfa': feeFcfa},
    );
    await refreshCatalog();
  }

  Future<void> resetDemoDatabase() async {
    await _httpRequest('POST', '/admin/reset-demo');
    await refreshRoleData();
  }

  Future<void> adminUpdateProduct(
    String productId, {
    double? stockQuantity,
    double? minOrderQty,
    int? priceFcfa,
  }) async {
    await _httpRequest(
      'PATCH',
      '/catalog/admin/products/$productId',
      body: {
        if (stockQuantity != null) 'stock_quantity': stockQuantity,
        if (minOrderQty != null) 'min_order_qty': minOrderQty,
        if (priceFcfa != null) 'price_fcfa': priceFcfa,
      },
    );
    await refreshCatalog();
    await loadAdminStats();
  }

  Future<void> adminDeleteProduct(String productId) async {
    await _httpRequest('DELETE', '/catalog/admin/products/$productId');
    await refreshCatalog();
    await loadAdminStats();
  }

  static double distanceKm(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * pi / 180.0;
    final dLng = (lng2 - lng1) * pi / 180.0;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180.0) *
            cos(lat2 * pi / 180.0) *
            sin(dLng / 2) *
            sin(dLng / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }
}
