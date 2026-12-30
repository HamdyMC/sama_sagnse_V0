import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

enum UserRole {
  client('CLIENT'),
  courier('COURIER'),
  admin('ADMIN');

  const UserRole(this.apiValue);
  final String apiValue;

  static UserRole fromApi(String? raw) {
    for (final r in UserRole.values) {
      if (r.apiValue == raw) return r;
    }
    return UserRole.client;
  }
}

enum DeliveryMethod {
  pickup('PICKUP', 'Retrait en boutique'),
  homeDelivery('HOME_DELIVERY', 'Livraison à domicile'),
  tailorDelivery('TAILOR_DELIVERY', 'Chez mon tailleur');

  const DeliveryMethod(this.apiValue, this.labelFr);
  final String apiValue;
  final String labelFr;

  static DeliveryMethod fromApi(String? raw) {
    for (final m in DeliveryMethod.values) {
      if (m.apiValue == raw) return m;
    }
    return DeliveryMethod.homeDelivery;
  }
}

enum SimulatedPaymentMethod {
  wave('WAVE', 'Wave Mobile Money'),
  maxit('MAXIT', 'Max It (Orange Money)'),
  card('CARD', 'Carte bancaire');

  const SimulatedPaymentMethod(this.apiValue, this.labelFr);
  final String apiValue;
  final String labelFr;

  static SimulatedPaymentMethod fromApi(String? raw) {
    for (final p in SimulatedPaymentMethod.values) {
      if (p.apiValue == raw) return p;
    }
    return SimulatedPaymentMethod.wave;
  }
}

enum OrderStatus {
  validated('VALIDATED', 'Validé'),
  prepared('PREPARED', 'Préparé par la boutique'),
  inTransit('IN_TRANSIT', "En cours d'expédition"),
  completed('COMPLETED', 'Terminé'),
  cancelled('CANCELLED', 'Annulé');

  const OrderStatus(this.apiValue, this.labelFr);
  final String apiValue;
  final String labelFr;

  static OrderStatus fromApi(String? raw) {
    for (final s in OrderStatus.values) {
      if (s.apiValue == raw) return s;
    }
    return OrderStatus.validated;
  }

  Color get color {
    switch (this) {
      case OrderStatus.validated:
        return SamaSagnsePalette.satinGold;
      case OrderStatus.prepared:
        return const Color(0xFFB8862E);
      case OrderStatus.inTransit:
        return SamaSagnsePalette.statusWarning;
      case OrderStatus.completed:
        return SamaSagnsePalette.statusSuccess;
      case OrderStatus.cancelled:
        return SamaSagnsePalette.statusDanger;
    }
  }
}

class AppUser {
  const AppUser({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.phone,
    required this.role,
    this.email,
    this.specialAdminId,
    this.isActive = true,
  });

  final String id;
  final String firstName;
  final String lastName;
  final String phone;
  final UserRole role;
  final String? email;
  final String? specialAdminId;
  final bool isActive;

  String get fullName => '$firstName $lastName'.trim();

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'].toString(),
      firstName: (json['first_name'] as String?) ?? '',
      lastName: (json['last_name'] as String?) ?? '',
      phone: (json['phone'] as String?) ?? '',
      role: UserRole.fromApi(json['role'] as String?),
      email: json['email'] as String?,
      specialAdminId: json['special_admin_id'] as String?,
      isActive: json['is_active'] != false,
    );
  }
}

class FabricCategory {
  const FabricCategory({
    required this.id,
    required this.name,
    required this.slug,
  });

  final String id;
  final String name;
  final String slug;

  factory FabricCategory.fromJson(Map<String, dynamic> json) {
    return FabricCategory(
      id: json['id'].toString(),
      name: json['name'] as String,
      slug: json['slug'] as String,
    );
  }
}

class FabricImage {
  const FabricImage({
    required this.id,
    required this.imageUrl,
    required this.aspectType,
    required this.isPrimary,
  });

  final String id;
  final String imageUrl;
  final String aspectType;
  final bool isPrimary;

  factory FabricImage.fromJson(Map<String, dynamic> json) {
    return FabricImage(
      id: json['id'].toString(),
      imageUrl: json['image_url'] as String,
      aspectType: (json['aspect_type'] as String?) ?? 'WORN_4_5',
      isPrimary: (json['is_primary'] as bool?) ?? false,
    );
  }
}

class FabricProduct {
  FabricProduct({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.categorySlug,
    required this.sku,
    required this.name,
    required this.slug,
    required this.description,
    required this.material,
    required this.widthCm,
    required this.origin,
    required this.priceFcfa,
    required this.unitLabel,
    required this.minOrderQty,
    required this.qtyStep,
    required this.stockQuantity,
    required this.lowStockThreshold,
    required this.viewsCount,
    required this.isNewArrival,
    required this.isFeatured,
    required this.images,
    this.colors = const [],
    this.videos = const [],
  });

  final String id;
  final String categoryId;
  final String categoryName;
  final String categorySlug;
  final String sku;
  final String name;
  final String slug;
  final String description;
  final String material;
  final int widthCm;
  final String origin;
  final int priceFcfa;
  final String unitLabel;
  double minOrderQty;
  final double qtyStep;
  double stockQuantity;
  final double lowStockThreshold;
  int viewsCount;
  final bool isNewArrival;
  final bool isFeatured;
  final List<FabricImage> images;
  final List<String> colors;
  final List<String> videos;

  bool get inStock => stockQuantity >= minOrderQty;
  bool get isLowStock => stockQuantity > 0 && stockQuantity <= lowStockThreshold;

  String get primaryImageUrl {
    for (final img in images) {
      if (img.isPrimary) return img.imageUrl;
    }
    return images.isNotEmpty ? images.first.imageUrl : '';
  }

  String get textureImageUrl {
    for (final img in images) {
      if (img.aspectType == 'TEXTURE_1_1') return img.imageUrl;
    }
    return primaryImageUrl;
  }

  factory FabricProduct.fromJson(Map<String, dynamic> json) {
    final cat = json['category'] as Map<String, dynamic>?;
    final rawImages = (json['images'] as List<dynamic>?) ?? const [];
    return FabricProduct(
      id: json['id'].toString(),
      categoryId: json['category_id'].toString(),
      categoryName: (cat?['name'] as String?) ?? 'Collection Sama Sagnsé',
      categorySlug: (cat?['slug'] as String?) ?? '',
      sku: json['sku'] as String,
      name: json['name'] as String,
      slug: json['slug'] as String,
      description: (json['description'] as String?) ??
          (json['short_description'] as String?) ??
          '',
      material: (json['material'] as String?) ?? 'Sélection Sama Sagnsé',
      widthCm: (json['width_cm'] as int?) ?? 140,
      origin: (json['origin'] as String?) ?? 'Dakar / Import',
      priceFcfa: (json['price_fcfa'] as num).toInt(),
      unitLabel: (json['unit_label'] as String?) ?? 'mètre',
      minOrderQty: double.parse((json['min_order_qty'] ?? '1').toString()),
      qtyStep: double.parse((json['qty_step'] ?? '0.5').toString()),
      stockQuantity: double.parse((json['stock_quantity'] ?? '0').toString()),
      lowStockThreshold: double.parse(
        (json['low_stock_threshold'] ?? '5').toString(),
      ),
      viewsCount: ((json['views_count'] ?? 0) as num).toInt(),
      isNewArrival: (json['is_new_arrival'] as bool?) ?? false,
      isFeatured: (json['is_featured'] as bool?) ?? false,
      colors: ((json['colors'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      videos: ((json['videos'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      images: rawImages
          .map((e) => FabricImage.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class DeliveryZone {
  const DeliveryZone({
    required this.id,
    required this.name,
    this.slug = '',
    required this.areasCovered,
    required this.feeFcfa,
    required this.estimatedDelay,
  });

  final String id;
  final String name;
  final String slug;
  final String areasCovered;
  final int feeFcfa;
  final String estimatedDelay;

  factory DeliveryZone.fromJson(Map<String, dynamic> json) {
    return DeliveryZone(
      id: json['id'].toString(),
      name: json['name'] as String,
      slug: (json['slug'] as String?) ?? '',
      areasCovered: json['areas_covered'] as String,
      feeFcfa: (json['fee_fcfa'] as num).toInt(),
      estimatedDelay: (json['estimated_delay'] as String?) ?? '24h à 48h',
    );
  }
}

class CartItem {
  CartItem({required this.product, required this.quantity});
  final FabricProduct product;
  double quantity;
  int get lineTotalFcfa => (quantity * product.priceFcfa).round();
}

class OrderLineSummary {
  const OrderLineSummary({
    required this.productName,
    required this.unitLabel,
    required this.quantity,
    required this.unitPriceFcfa,
    required this.lineTotalFcfa,
  });

  final String productName;
  final String unitLabel;
  final double quantity;
  final int unitPriceFcfa;
  final int lineTotalFcfa;

  factory OrderLineSummary.fromJson(Map<String, dynamic> json) {
    return OrderLineSummary(
      productName: json['product_name'] as String,
      unitLabel: json['unit_label'] as String,
      quantity: double.parse(json['quantity'].toString()),
      unitPriceFcfa: (json['unit_price_fcfa'] as num).toInt(),
      lineTotalFcfa: (json['line_total_fcfa'] as num).toInt(),
    );
  }
}

class OrderReview {
  const OrderReview({
    required this.deliveryRating,
    required this.productRating,
    this.comment,
    this.createdAt,
  });

  final int deliveryRating;
  final int productRating;
  final String? comment;
  final DateTime? createdAt;

  factory OrderReview.fromJson(Map<String, dynamic> json) {
    return OrderReview(
      deliveryRating: ((json['delivery_rating'] ?? 5) as num).toInt(),
      productRating: ((json['product_rating'] ?? 5) as num).toInt(),
      comment: json['comment'] as String?,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class CancellationRequest {
  const CancellationRequest({
    required this.status,
    required this.reason,
    this.requestedAt,
    this.resolvedAt,
  });

  final String status; // PENDING | APPROVED | REJECTED
  final String reason;
  final DateTime? requestedAt;
  final DateTime? resolvedAt;

  factory CancellationRequest.fromJson(Map<String, dynamic> json) {
    return CancellationRequest(
      status: (json['status'] as String?) ?? 'PENDING',
      reason: (json['reason'] as String?) ?? '',
      requestedAt: json['requested_at'] != null
          ? DateTime.tryParse(json['requested_at'].toString())
          : null,
      resolvedAt: json['resolved_at'] != null
          ? DateTime.tryParse(json['resolved_at'].toString())
          : null,
    );
  }
}

class CustomerOrder {
  CustomerOrder({
    required this.id,
    required this.orderNumber,
    required this.status,
    required this.customerFullName,
    required this.customerPhone,
    required this.deliveryMethod,
    required this.deliveryZoneName,
    required this.deliveryAddress,
    required this.paymentMethod,
    required this.subtotalFcfa,
    required this.deliveryFeeFcfa,
    required this.totalFcfa,
    required this.createdAt,
    required this.items,
    this.customerLat,
    this.customerLng,
    this.tailorWorkshopName,
    this.tailorPhone,
    this.estimatedDeliveryDate,
    this.cancellationRequest,
    this.courierName,
    this.courierPhone,
    this.review,
  });

  final String id;
  final String orderNumber;
  OrderStatus status;
  final String customerFullName;
  final String customerPhone;
  final DeliveryMethod deliveryMethod;
  final String deliveryZoneName;
  final String deliveryAddress;
  final SimulatedPaymentMethod paymentMethod;
  final int subtotalFcfa;
  final int deliveryFeeFcfa;
  final int totalFcfa;
  final DateTime createdAt;
  final List<OrderLineSummary> items;
  final double? customerLat;
  final double? customerLng;
  final String? tailorWorkshopName;
  final String? tailorPhone;
  final String? estimatedDeliveryDate;
  final CancellationRequest? cancellationRequest;
  String? courierName;
  String? courierPhone;
  OrderReview? review;

  factory CustomerOrder.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>?) ?? const [];
    final rawReview = json['review'] as Map<String, dynamic>?;
    final rawCancel = json['cancellation_request'] as Map<String, dynamic>?;
    return CustomerOrder(
      id: json['id'].toString(),
      orderNumber: json['order_number'] as String,
      status: OrderStatus.fromApi(json['status'] as String?),
      customerFullName: (json['customer_full_name'] as String?) ?? '',
      customerPhone: (json['customer_phone'] as String?) ?? '',
      deliveryMethod: DeliveryMethod.fromApi(json['delivery_method'] as String?),
      deliveryZoneName: (json['delivery_zone_name'] as String?) ?? '',
      deliveryAddress: (json['delivery_address'] as String?) ?? '',
      paymentMethod: SimulatedPaymentMethod.fromApi(
        json['payment_method'] as String?,
      ),
      subtotalFcfa: ((json['subtotal_fcfa'] ?? 0) as num).toInt(),
      deliveryFeeFcfa: ((json['delivery_fee_fcfa'] ?? 0) as num).toInt(),
      totalFcfa: ((json['total_fcfa'] ?? 0) as num).toInt(),
      createdAt:
          DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now(),
      customerLat: (json['customer_lat'] as num?)?.toDouble(),
      customerLng: (json['customer_lng'] as num?)?.toDouble(),
      tailorWorkshopName: json['tailor_workshop_name'] as String?,
      tailorPhone: json['tailor_phone'] as String?,
      estimatedDeliveryDate: json['estimated_delivery_date'] as String?,
      cancellationRequest: rawCancel != null
          ? CancellationRequest.fromJson(rawCancel)
          : null,
      courierName: json['courier_name'] as String?,
      courierPhone: json['courier_phone'] as String?,
      review: rawReview != null ? OrderReview.fromJson(rawReview) : null,
      items: rawItems
          .map((e) => OrderLineSummary.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class AdminStatsSummary {
  const AdminStatsSummary({
    required this.revenueFcfa,
    required this.totalOrders,
    required this.totalViews,
    required this.totalProducts,
    required this.lowStockProducts,
    required this.pendingCancellationsCount,
    required this.reviewsCount,
    required this.avgDeliveryRating,
    required this.avgProductRating,
    required this.satisfactionAvg,
    required this.productStats,
  });

  final int revenueFcfa;
  final int totalOrders;
  final int totalViews;
  final int totalProducts;
  final int lowStockProducts;
  final int pendingCancellationsCount;
  final int reviewsCount;
  final double? avgDeliveryRating;
  final double? avgProductRating;
  final double? satisfactionAvg;
  final List<Map<String, dynamic>> productStats;

  factory AdminStatsSummary.fromJson(Map<String, dynamic> json) {
    return AdminStatsSummary(
      revenueFcfa: ((json['revenue_fcfa'] ?? 0) as num).toInt(),
      totalOrders: ((json['total_orders'] ?? 0) as num).toInt(),
      totalViews: ((json['total_views'] ?? 0) as num).toInt(),
      totalProducts: ((json['total_products'] ?? 0) as num).toInt(),
      lowStockProducts: ((json['low_stock_products'] ?? 0) as num).toInt(),
      pendingCancellationsCount:
          ((json['pending_cancellations_count'] ?? 0) as num).toInt(),
      reviewsCount: ((json['reviews_count'] ?? 0) as num).toInt(),
      avgDeliveryRating: (json['avg_delivery_rating'] as num?)?.toDouble(),
      avgProductRating: (json['avg_product_rating'] as num?)?.toDouble(),
      satisfactionAvg: (json['satisfaction_avg'] as num?)?.toDouble(),
      productStats: ((json['product_stats'] as List<dynamic>?) ?? const [])
          .cast<Map<String, dynamic>>(),
    );
  }
}

const double kStoreLat = 14.6716;
const double kStoreLng = -17.4381;
const String kStoreAddress =
    'Rue Félix Faure × Avenue Lamine Guèye, Dakar Plateau, Sénégal';

String formatFcfa(int amount) {
  final str = amount.toString();
  final buffer = StringBuffer();
  for (int i = 0; i < str.length; i++) {
    final posFromEnd = str.length - i;
    buffer.write(str[i]);
    if (posFromEnd > 1 && posFromEnd % 3 == 1) buffer.write(' ');
  }
  return '${buffer.toString()} FCFA';
}

String formatQuantity(double qty) {
  if (qty == qty.roundToDouble()) return qty.toInt().toString();
  return qty.toStringAsFixed(1);
}

String formatDateFr(String? isoDate) {
  if (isoDate == null || isoDate.trim().isEmpty) return '—';
  final parts = isoDate.split('T').first.split('-');
  if (parts.length == 3) {
    return '${parts[2]}/${parts[1]}/${parts[0]}';
  }
  return isoDate;
}
