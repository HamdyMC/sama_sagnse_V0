import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart' show rootBundle;

import '../models/sama_models.dart';
import 'json_storage.dart';

/// Serveur JSON embarqué et persistant dans la mémoire privée du téléphone.
/// Implémente localement toutes les routes REST v2 (Client, Livreur, Admin)
/// pour permettre de débrancher le câble USB et tester l'app hors-ligne.
class EmbeddedJsonServer {
  static const String _dbFileName = 'sama_sagnse_phone_db_v2.json';
  static const int _schemaVersion = 5;

  String _computeEstimatedDeliveryDate(
    String deliveryMethod,
    Map<String, dynamic>? zone,
  ) {
    int days = 2;
    if (deliveryMethod == 'PICKUP') {
      days = 1;
    } else {
      final delay = (zone?['estimated_delay']?.toString() ?? '').toLowerCase();
      if (delay.contains('72')) {
        days = 3;
      } else if (delay.contains('48')) {
        days = 2;
      } else if (delay.contains('24')) {
        days = 1;
      }
    }
    final dt = DateTime.now().add(Duration(days: days));
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic>? _db;
  final Random _rng = Random();

  Future<Map<String, dynamic>> _ensureDb() async {
    if (_db != null) return _db!;
    final savedRaw = await readPersistedJson(_dbFileName);
    if (savedRaw != null && savedRaw.trim().isNotEmpty) {
      try {
        final parsed = jsonDecode(savedRaw) as Map<String, dynamic>;
        if (parsed['schema_version'] == _schemaVersion) {
          _db = parsed;
          return _db!;
        }
      } catch (_) {}
    }
    return resetToInitialSeed();
  }

  Future<Map<String, dynamic>> resetToInitialSeed() async {
    final seedRaw = await rootBundle.loadString('assets/data/initial_db.json');
    _db = jsonDecode(seedRaw) as Map<String, dynamic>;
    await _save();
    return _db!;
  }

  Future<void> _save() async {
    if (_db == null) return;
    await writePersistedJson(_dbFileName, jsonEncode(_db));
  }

  String _normalizePhone(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[\s.\-()]'), '');
    if (RegExp(r'^[73]\d{8}$').hasMatch(cleaned)) return '+221$cleaned';
    if (RegExp(r'^221\d{9}$').hasMatch(cleaned)) return '+$cleaned';
    return cleaned;
  }

  bool _phoneMatches(String input, String stored) {
    final n1 = _normalizePhone(input);
    final n2 = _normalizePhone(stored);
    if (n1.isNotEmpty && n2.isNotEmpty && n1 == n2) return true;
    final d1 = input.replaceAll(RegExp(r'\D'), '');
    final d2 = stored.replaceAll(RegExp(r'\D'), '');
    final l1 = d1.length >= 9 ? d1.substring(d1.length - 9) : d1;
    final l2 = d2.length >= 9 ? d2.substring(d2.length - 9) : d2;
    return l1.length == 9 && l1 == l2;
  }

  String _slugify(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp(r'[àáâãä]'), 'a')
        .replaceAll(RegExp(r'[èéêë]'), 'e')
        .replaceAll(RegExp(r'[ìíîï]'), 'i')
        .replaceAll(RegExp(r'[òóôõö]'), 'o')
        .replaceAll(RegExp(r'[ùúûü]'), 'u')
        .replaceAll(RegExp(r'[ç]'), 'c')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
  }

  String _randHex([int len = 4]) {
    const chars = '0123456789ABCDEF';
    return List.generate(len, (_) => chars[_rng.nextInt(chars.length)]).join();
  }

  Map<String, dynamic> _sanitizeUser(Map<String, dynamic> u) {
    final copy = Map<String, dynamic>.from(u)..remove('password');
    copy['full_name'] = '${u['first_name']} ${u['last_name']}'.trim();
    return copy;
  }

  Map<String, dynamic> _enrichProduct(
    Map<String, dynamic> p,
    List<dynamic> categories,
  ) {
    Map<String, dynamic>? cat;
    for (final c in categories) {
      final cm = c as Map<String, dynamic>;
      if (cm['id'] == p['category_id']) {
        cat = cm;
        break;
      }
    }
    final copy = Map<String, dynamic>.from(p);
    copy['category'] = cat;
    copy['views_count'] = ((p['views_count'] ?? 0) as num).toInt();
    copy['stock_quantity'] = double.parse((p['stock_quantity'] ?? 0).toString());
    copy['min_order_qty'] = double.parse((p['min_order_qty'] ?? 1).toString());
    copy['qty_step'] = double.parse((p['qty_step'] ?? 0.5).toString());
    copy['colors'] = (p['colors'] as List<dynamic>?) ?? const [];
    copy['videos'] = (p['videos'] as List<dynamic>?) ?? const [];
    return copy;
  }

  void _restoreStock(Map<String, dynamic> db, Map<String, dynamic> order) {
    if (order['stock_deducted'] != true) return;
    final products = db['products'] as List<dynamic>;
    for (final rawItem in (order['items'] as List<dynamic>? ?? const [])) {
      final item = rawItem as Map<String, dynamic>;
      for (final rawProd in products) {
        final prod = rawProd as Map<String, dynamic>;
        if (prod['id'] == item['product_id']) {
          final current = double.parse((prod['stock_quantity'] ?? 0).toString());
          final qty = double.parse((item['quantity'] ?? 0).toString());
          prod['stock_quantity'] = double.parse((current + qty).toStringAsFixed(2));
        }
      }
    }
    order['stock_deducted'] = false;
  }

  Future<dynamic> handleRequest(
    String method,
    String fullPath, {
    Map<String, dynamic>? body,
    String? currentUserId,
  }) async {
    final db = await _ensureDb();
    final uri = Uri.parse('http://embedded.local$fullPath');
    final path = uri.path;
    final users = db['users'] as List<dynamic>;
    final categories = db['categories'] as List<dynamic>;
    final zones = db['zones'] as List<dynamic>;
    final products = db['products'] as List<dynamic>;
    final orders = db['orders'] as List<dynamic>;

    Map<String, dynamic>? findCurrentUser() {
      if (currentUserId == null) return null;
      for (final u in users) {
        final um = u as Map<String, dynamic>;
        if (um['id'] == currentUserId) return um;
      }
      return null;
    }

    // --- AUTH REGISTER ---
    if (method == 'POST' && path == '/auth/register') {
      final firstName = (body?['first_name']?.toString() ?? '').trim();
      final lastName = (body?['last_name']?.toString() ?? '').trim();
      final phone = _normalizePhone(body?['phone']?.toString() ?? '');
      final password = body?['password']?.toString() ?? '';
      final email = body?['email']?.toString().trim();
      final role = (body?['role']?.toString() ?? 'CLIENT').toUpperCase();

      if (firstName.isEmpty || lastName.isEmpty) {
        throw Exception('Le prénom et le nom sont obligatoires.');
      }
      if (phone.replaceAll(RegExp(r'\D'), '').length < 9) {
        throw Exception('Numéro de téléphone invalide (ex: 77 123 45 67).');
      }
      if (password.length < 4) {
        throw Exception('Mot de passe trop court (min. 4 caractères).');
      }
      for (final raw in users) {
        final u = raw as Map<String, dynamic>;
        if (u['role'] == role && _phoneMatches(phone, u['phone'].toString())) {
          throw Exception('Un compte existe déjà avec ce numéro de téléphone.');
        }
      }

      final isCourier = role == 'COURIER';
      final newUser = <String, dynamic>{
        'id': 'u-${role.toLowerCase()}-${_randHex(6)}',
        'first_name': firstName,
        'last_name': lastName,
        'phone': phone,
        'email': (email != null && email.isNotEmpty) ? email : null,
        'password': password,
        'role': role,
        'special_admin_id': null,
        'is_active': !isCourier,
        'created_at': DateTime.now().toIso8601String(),
      };
      users.add(newUser);
      await _save();
      if (isCourier) {
        return {
          'pending_activation': true,
          'message':
              "Votre inscription livreur est enregistrée. Un administrateur Sama Sagnsé doit activer votre compte avant votre première connexion.",
          'user': _sanitizeUser(newUser),
        };
      }
      return {
        'access_token': 'local-json-token-${newUser['id']}',
        'token_type': 'bearer',
        'user': _sanitizeUser(newUser),
      };
    }

    // --- AUTH LOGIN ---
    if (method == 'POST' && path == '/auth/login') {
      final phone = (body?['phone']?.toString() ?? '').trim();
      final password = body?['password']?.toString() ?? '';
      final role = body?['role']?.toString().toUpperCase();
      final specialId =
          (body?['special_admin_id']?.toString() ?? '').trim().toUpperCase();

      Map<String, dynamic>? found;
      for (final raw in users) {
        final u = raw as Map<String, dynamic>;
        if (_phoneMatches(phone, u['phone'].toString()) &&
            (role == null || u['role'] == role)) {
          found = u;
          break;
        }
      }
      if (found == null) {
        throw Exception(
          'Aucun compte trouvé avec ce numéro de téléphone pour cet espace.',
        );
      }
      if (found['role'] == 'ADMIN') {
        final expected =
            (found['special_admin_id']?.toString() ?? '').toUpperCase();
        if (specialId.isEmpty || specialId != expected) {
          throw Exception('Identifiant spécial Sama Sagnsé invalide.');
        }
      }
      if (found['is_active'] == false) {
        throw Exception(
          "Ce compte est en attente d'activation par l'administrateur Sama Sagnsé (ou désactivé).",
        );
      }
      if (found['password'] != password) {
        throw Exception('Mot de passe incorrect.');
      }
      return {
        'access_token': 'local-json-token-${found['id']}',
        'token_type': 'bearer',
        'user': _sanitizeUser(found),
      };
    }

    // --- CATALOG ---
    if (method == 'GET' && path == '/catalog/categories') {
      return categories;
    }

    if (method == 'GET' && path == '/catalog/products') {
      final items = products
          .map((e) => _enrichProduct(e as Map<String, dynamic>, categories))
          .where((p) => p['is_active'] != false)
          .toList();
      return {'total': items.length, 'items': items};
    }

    if (method == 'POST' &&
        RegExp(r'^/catalog/products/[^/]+/view$').hasMatch(path)) {
      final id = path.split('/')[3];
      for (final raw in products) {
        final p = raw as Map<String, dynamic>;
        if (p['id'] == id) {
          final next = ((p['views_count'] ?? 0) as num).toInt() + 1;
          p['views_count'] = next;
          await _save();
          return {'id': id, 'views_count': next};
        }
      }
      return {'id': id, 'views_count': 0};
    }

    if (method == 'POST' && path == '/catalog/admin/products') {
      final name = (body?['name']?.toString() ?? '').trim();
      final newProd = <String, dynamic>{
        'id': 'prod-${_randHex(6)}',
        'category_id': body?['category_id'] ?? categories.first['id'],
        'sku': body?['sku'] ?? 'SS-${_randHex(4)}',
        'name': name,
        'slug': '${_slugify(name)}-${_randHex(2)}',
        'short_description': body?['description'] ?? '',
        'description': body?['description'] ?? '',
        'material': 'Sélection Sama Sagnsé',
        'width_cm': 140,
        'origin': 'Dakar',
        'colors': body?['colors'] ?? const [],
        'videos': body?['videos'] ?? const [],
        'price_fcfa': ((body?['price_fcfa'] ?? 8000) as num).toInt(),
        'selling_unit': 'METER',
        'unit_label': body?['unit_label'] ?? 'mètre',
        'min_order_qty': double.parse((body?['min_order_qty'] ?? 1).toString()),
        'qty_step': double.parse((body?['qty_step'] ?? 0.5).toString()),
        'stock_quantity':
            double.parse((body?['stock_quantity'] ?? 0).toString()),
        'low_stock_threshold': 5.0,
        'views_count': 0,
        'is_new_arrival': true,
        'is_featured': false,
        'is_active': true,
        'images': body?['images'] ??
            [
              {
                'id': 'img-${_randHex(4)}',
                'image_url': 'assets/images/fabrics/fabric_1.jpg',
                'aspect_type': 'WORN_4_5',
                'is_primary': true,
              },
            ],
      };
      products.insert(0, newProd);
      await _save();
      return _enrichProduct(newProd, categories);
    }

    if (method == 'PATCH' &&
        path.startsWith('/catalog/admin/products/')) {
      final id = path.replaceFirst('/catalog/admin/products/', '');
      for (final raw in products) {
        final p = raw as Map<String, dynamic>;
        if (p['id'] == id) {
          body?.forEach((key, value) {
            if (value != null) p[key] = value;
          });
          await _save();
          return _enrichProduct(p, categories);
        }
      }
      throw Exception('Tissu introuvable.');
    }

    if (method == 'DELETE' &&
        path.startsWith('/catalog/admin/products/')) {
      final id = path.replaceFirst('/catalog/admin/products/', '');
      products.removeWhere((p) => (p as Map<String, dynamic>)['id'] == id);
      await _save();
      return null;
    }

    // --- DELIVERY ZONES ---
    if (method == 'GET' && path == '/delivery/zones') {
      return zones;
    }

    if (method == 'PATCH' && path.startsWith('/delivery/admin/zones/')) {
      final id = path.replaceFirst('/delivery/admin/zones/', '');
      for (final raw in zones) {
        final z = raw as Map<String, dynamic>;
        if (z['id'] == id) {
          body?.forEach((key, value) {
            if (value != null) z[key] = value;
          });
          await _save();
          return z;
        }
      }
      throw Exception('Zone introuvable.');
    }

    // --- ORDERS ---
    if (method == 'POST' && path == '/orders') {
      final user = findCurrentUser();
      if (user == null) {
        throw Exception('Veuillez vous connecter pour commander.');
      }
      final rawMethod = body?['delivery_method']?.toString() ?? 'HOME_DELIVERY';
      final deliveryMethod =
          (rawMethod == 'PICKUP' || rawMethod == 'TAILOR_DELIVERY')
              ? rawMethod
              : 'HOME_DELIVERY';
      final paymentMethod = body?['payment_method']?.toString() ?? 'WAVE';

      int deliveryFee = 0;
      String zoneName = 'Retrait en boutique (Dakar Plateau)';
      String? zoneId;
      Map<String, dynamic>? chosenZone;
      String? tailorWorkshopName;
      String? tailorPhone;
      double? customerLat = kStoreLat;
      double? customerLng = kStoreLng;
      String deliveryAddress = kStoreAddress;

      if (deliveryMethod == 'HOME_DELIVERY' ||
          deliveryMethod == 'TAILOR_DELIVERY') {
        zoneId = body?['delivery_zone_id']?.toString();
        final resolvedZone =
            zones.first as Map<String, dynamic>;
        Map<String, dynamic> matchedZone = resolvedZone;
        for (final raw in zones) {
          final z = raw as Map<String, dynamic>;
          if (z['id'] == zoneId) {
            matchedZone = z;
            break;
          }
        }
        chosenZone = matchedZone;
        zoneId = matchedZone['id']?.toString();
        zoneName = matchedZone['name']?.toString() ?? 'Dakar';
        deliveryFee = ((matchedZone['fee_fcfa'] ?? 1500) as num).toInt();
        deliveryAddress = (body?['delivery_address']?.toString() ?? '').trim();
        if (deliveryMethod == 'HOME_DELIVERY') {
          customerLat = (body?['customer_lat'] as num?)?.toDouble() ?? kStoreLat;
          customerLng = (body?['customer_lng'] as num?)?.toDouble() ?? kStoreLng;
        } else {
          tailorWorkshopName =
              (body?['tailor_workshop_name']?.toString() ?? '').trim();
          tailorPhone = (body?['tailor_phone']?.toString() ?? '').trim();
          customerLat = null;
          customerLng = null;
          if (tailorWorkshopName.isEmpty) {
            throw Exception("Veuillez indiquer le nom de l'atelier du tailleur.");
          }
          if (deliveryAddress.isEmpty) {
            throw Exception("Veuillez indiquer l'adresse de l'atelier du tailleur.");
          }
          if (tailorPhone.isEmpty) {
            throw Exception("Veuillez indiquer le numéro du tailleur.");
          }
        }
      }

      int subtotal = 0;
      final orderItems = <Map<String, dynamic>>[];
      for (final rawIt in (body?['items'] as List<dynamic>? ?? const [])) {
        final req = rawIt as Map<String, dynamic>;
        final qty = double.parse(req['quantity'].toString());
        Map<String, dynamic>? prod;
        for (final rawP in products) {
          final pm = rawP as Map<String, dynamic>;
          if (pm['id'] == req['product_id']) {
            prod = pm;
            break;
          }
        }
        if (prod == null) throw Exception('Tissu introuvable.');
        final minQty = double.parse((prod['min_order_qty'] ?? 1).toString());
        final stock = double.parse((prod['stock_quantity'] ?? 0).toString());
        if (qty < minQty) {
          throw Exception('Minimum autorisé : $minQty ${prod['unit_label']}.');
        }
        if (qty > stock) {
          throw Exception(
            'Stock insuffisant (max $stock ${prod['unit_label']}).',
          );
        }
        final price = ((prod['price_fcfa'] ?? 0) as num).toInt();
        final lineTotal = (qty * price).round();
        subtotal += lineTotal;
        prod['stock_quantity'] = double.parse((stock - qty).toStringAsFixed(2));
        orderItems.add({
          'id': 'oi-${_randHex(6)}',
          'product_id': prod['id'],
          'product_name': prod['name'],
          'unit_label': prod['unit_label'],
          'quantity': qty,
          'unit_price_fcfa': price,
          'line_total_fcfa': lineTotal,
        });
      }

      final now = DateTime.now();
      final ymd =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
      final newOrder = <String, dynamic>{
        'id': 'ord-${_randHex(6)}',
        'order_number': 'SS-$ymd-${_randHex(4)}',
        'user_id': user['id'],
        'status': 'VALIDATED',
        'status_label': 'Validé',
        'customer_first_name': user['first_name'],
        'customer_last_name': user['last_name'],
        'customer_full_name': '${user['first_name']} ${user['last_name']}'.trim(),
        'customer_phone': user['phone'],
        'delivery_method': deliveryMethod,
        'delivery_zone_id': zoneId,
        'delivery_zone_name': zoneName,
        'delivery_address': deliveryAddress,
        'customer_lat': customerLat,
        'customer_lng': customerLng,
        'tailor_workshop_name': tailorWorkshopName,
        'tailor_phone': tailorPhone,
        'estimated_delivery_date':
            _computeEstimatedDeliveryDate(deliveryMethod, chosenZone),
        'cancellation_request': null,
        'courier_id': null,
        'courier_name': null,
        'courier_phone': null,
        'payment_method': paymentMethod,
        'subtotal_fcfa': subtotal,
        'delivery_fee_fcfa': deliveryFee,
        'total_fcfa': subtotal + deliveryFee,
        'stock_deducted': true,
        'created_at': now.toIso8601String(),
        'items': orderItems,
      };
      orders.insert(0, newOrder);
      await _save();
      return newOrder;
    }

    if (method == 'GET' && path == '/orders/my') {
      final user = findCurrentUser();
      if (user == null) return const [];
      return orders
          .where((raw) {
            final o = raw as Map<String, dynamic>;
            return o['user_id'] == user['id'] ||
                _phoneMatches(
                  o['customer_phone']?.toString() ?? '',
                  user['phone']?.toString() ?? '',
                );
          })
          .toList();
    }

    if (method == 'POST' && RegExp(r'^/orders/[^/]+/cancel$').hasMatch(path)) {
      final user = findCurrentUser();
      if (user == null || user['role'] != 'ADMIN') {
        throw Exception(
          "Seul un administrateur peut annuler une commande. Envoyez une demande d'annulation avant la préparation du tissu.",
        );
      }
      final id = path.split('/')[2];
      for (final raw in orders) {
        final o = raw as Map<String, dynamic>;
        if (o['id'] == id) {
          _restoreStock(db, o);
          o['status'] = 'CANCELLED';
          o['status_label'] = 'Annulé';
          final reqCancel = o['cancellation_request'] as Map<String, dynamic>?;
          if (reqCancel != null && reqCancel['status'] == 'PENDING') {
            reqCancel['status'] = 'APPROVED';
            reqCancel['resolved_at'] = DateTime.now().toIso8601String();
          }
          await _save();
          return o;
        }
      }
      throw Exception('Commande introuvable.');
    }

    if (method == 'POST' &&
        RegExp(r'^/orders/[^/]+/cancel-request$').hasMatch(path)) {
      final user = findCurrentUser();
      if (user == null) throw Exception('Authentification requise.');
      final id = path.split('/')[2];
      for (final raw in orders) {
        final o = raw as Map<String, dynamic>;
        if (o['id'] == id) {
          if (o['status'] != 'VALIDATED') {
            throw Exception(
              "Impossible de demander l'annulation : la boutique a déjà préparé ou expédié votre tissu.",
            );
          }
          final existing = o['cancellation_request'] as Map<String, dynamic>?;
          if (existing != null && existing['status'] == 'PENDING') {
            throw Exception(
              "Une demande d'annulation est déjà en attente de validation.",
            );
          }
          final reason = (body?['reason']?.toString() ?? '').trim();
          if (reason.length < 3) {
            throw Exception(
              "Veuillez indiquer la raison de votre demande d'annulation.",
            );
          }
          o['cancellation_request'] = {
            'status': 'PENDING',
            'reason': reason,
            'requested_at': DateTime.now().toIso8601String(),
            'resolved_at': null,
          };
          await _save();
          return o;
        }
      }
      throw Exception('Commande introuvable.');
    }

    if (method == 'POST' && RegExp(r'^/orders/[^/]+\/review$').hasMatch(path)) {
      final id = path.split('/')[2];
      for (final raw in orders) {
        final o = raw as Map<String, dynamic>;
        if (o['id'] == id) {
          if (o['status'] != 'COMPLETED') {
            throw Exception(
              'Vous pourrez évaluer une fois la commande terminée.',
            );
          }
          final dRating =
              ((body?['delivery_rating'] ?? 5) as num).toInt().clamp(1, 5);
          final pRating =
              ((body?['product_rating'] ?? 5) as num).toInt().clamp(1, 5);
          final comment = body?['comment']?.toString().trim();
          o['review'] = {
            'delivery_rating': dRating,
            'product_rating': pRating,
            'comment': (comment != null && comment.isNotEmpty) ? comment : null,
            'created_at': DateTime.now().toIso8601String(),
          };
          await _save();
          return o;
        }
      }
      throw Exception('Commande introuvable.');
    }

    // --- COURIER ---
    if (method == 'GET' && path == '/courier/orders') {
      final user = findCurrentUser();
      if (user == null) return const [];
      return orders.where((raw) {
        final o = raw as Map<String, dynamic>;
        final dm = o['delivery_method'];
        final st = o['status'];
        return (dm == 'HOME_DELIVERY' || dm == 'TAILOR_DELIVERY') &&
            (((st == 'VALIDATED' || st == 'PREPARED') &&
                    (o['courier_id'] == null || o['courier_id'] == user['id'])) ||
                o['courier_id'] == user['id']);
      }).toList();
    }

    if (method == 'POST' &&
        RegExp(r'^/courier/orders/[^/]+/start$').hasMatch(path)) {
      final user = findCurrentUser();
      if (user == null) throw Exception('Non connecté.');
      final id = path.split('/')[3];
      for (final raw in orders) {
        final o = raw as Map<String, dynamic>;
        if (o['id'] == id) {
          o['status'] = 'IN_TRANSIT';
          o['status_label'] = "En cours d'expédition";
          o['courier_id'] = user['id'];
          o['courier_name'] =
              '${user['first_name']} ${user['last_name']}'.trim();
          o['courier_phone'] = user['phone'];
          await _save();
          return o;
        }
      }
      throw Exception('Course introuvable.');
    }

    if (method == 'POST' &&
        RegExp(r'^/courier/orders/[^/]+/complete$').hasMatch(path)) {
      final id = path.split('/')[3];
      for (final raw in orders) {
        final o = raw as Map<String, dynamic>;
        if (o['id'] == id) {
          o['status'] = 'COMPLETED';
          o['status_label'] = 'Terminé';
          await _save();
          return o;
        }
      }
      throw Exception('Course introuvable.');
    }

    // --- ADMIN STATS, ORDERS, USERS & RESET ---
    if (method == 'GET' && path == '/admin/stats') {
      int revenue = 0;
      int totalViews = 0;
      int pendingCancellationsCount = 0;
      int reviewsCount = 0;
      int deliveryRatingSum = 0;
      int productRatingSum = 0;
      final salesMap = <String, Map<String, num>>{};

      for (final raw in orders) {
        final o = raw as Map<String, dynamic>;
        final cancelReq = o['cancellation_request'] as Map<String, dynamic>?;
        if (cancelReq != null && cancelReq['status'] == 'PENDING') {
          pendingCancellationsCount++;
        }
        final review = o['review'] as Map<String, dynamic>?;
        if (review != null) {
          reviewsCount++;
          deliveryRatingSum += ((review['delivery_rating'] ?? 0) as num).toInt();
          productRatingSum += ((review['product_rating'] ?? 0) as num).toInt();
        }
        if (o['status'] != 'CANCELLED') {
          revenue += ((o['total_fcfa'] ?? 0) as num).toInt();
          for (final rawIt in (o['items'] as List<dynamic>? ?? const [])) {
            final it = rawIt as Map<String, dynamic>;
            final pid = it['product_id'].toString();
            salesMap.putIfAbsent(pid, () => {'qty': 0, 'rev': 0});
            salesMap[pid]!['qty'] =
                salesMap[pid]!['qty']! + ((it['quantity'] ?? 0) as num);
            salesMap[pid]!['rev'] =
                salesMap[pid]!['rev']! + ((it['line_total_fcfa'] ?? 0) as num);
          }
        }
      }

      final productStats = <Map<String, dynamic>>[];
      int lowStock = 0;
      for (final rawP in products) {
        final p = rawP as Map<String, dynamic>;
        final views = ((p['views_count'] ?? 0) as num).toInt();
        totalViews += views;
        final stock = double.parse((p['stock_quantity'] ?? 0).toString());
        final threshold =
            double.parse((p['low_stock_threshold'] ?? 5).toString());
        if (stock <= threshold) lowStock++;
        final pid = p['id'].toString();
        productStats.add({
          'id': pid,
          'name': p['name'],
          'unit_label': p['unit_label'],
          'views_count': views,
          'sold_qty': salesMap[pid]?['qty'] ?? 0,
          'revenue_fcfa': (salesMap[pid]?['rev'] ?? 0).toInt(),
        });
      }
      productStats.sort(
        (a, b) =>
            (b['views_count'] as int).compareTo(a['views_count'] as int),
      );

      final avgDelivery = reviewsCount > 0
          ? double.parse((deliveryRatingSum / reviewsCount).toStringAsFixed(1))
          : null;
      final avgProduct = reviewsCount > 0
          ? double.parse((productRatingSum / reviewsCount).toStringAsFixed(1))
          : null;
      final satisfactionAvg = reviewsCount > 0
          ? double.parse(
              ((deliveryRatingSum + productRatingSum) / (2 * reviewsCount))
                  .toStringAsFixed(1),
            )
          : null;

      return {
        'revenue_fcfa': revenue,
        'total_orders': orders.length,
        'total_views': totalViews,
        'total_products': products.length,
        'low_stock_products': lowStock,
        'pending_cancellations_count': pendingCancellationsCount,
        'reviews_count': reviewsCount,
        'avg_delivery_rating': avgDelivery,
        'avg_product_rating': avgProduct,
        'satisfaction_avg': satisfactionAvg,
        'product_stats': productStats,
      };
    }

    if (method == 'GET' && path == '/admin/orders') {
      return orders;
    }

    if (method == 'PATCH' && path.startsWith('/admin/orders/')) {
      final id = path.replaceFirst('/admin/orders/', '');
      for (final raw in orders) {
        final o = raw as Map<String, dynamic>;
        if (o['id'] == id) {
          final decision = body?['cancellation_decision']?.toString();
          final nowIso = DateTime.now().toIso8601String();
          if (decision == 'APPROVE') {
            if (o['status'] != 'CANCELLED') {
              _restoreStock(db, o);
              o['status'] = 'CANCELLED';
              o['status_label'] = 'Annulé';
            }
            final reqCancel = o['cancellation_request'] as Map<String, dynamic>?;
            if (reqCancel != null) {
              reqCancel['status'] = 'APPROVED';
              reqCancel['resolved_at'] = nowIso;
            }
          } else if (decision == 'REJECT') {
            final reqCancel = o['cancellation_request'] as Map<String, dynamic>?;
            if (reqCancel != null) {
              reqCancel['status'] = 'REJECTED';
              reqCancel['resolved_at'] = nowIso;
            }
          } else {
            final nextStatus = body?['status']?.toString();
            if (nextStatus != null) {
              if (nextStatus == 'CANCELLED') {
                _restoreStock(db, o);
                final reqCancel =
                    o['cancellation_request'] as Map<String, dynamic>?;
                if (reqCancel != null && reqCancel['status'] == 'PENDING') {
                  reqCancel['status'] = 'APPROVED';
                  reqCancel['resolved_at'] = nowIso;
                }
              }
              o['status'] = nextStatus;
              o['status_label'] = OrderStatus.fromApi(nextStatus).labelFr;
            }
          }
          if (body != null && body.containsKey('estimated_delivery_date')) {
            o['estimated_delivery_date'] = body['estimated_delivery_date'];
          }
          if (body != null && body.containsKey('courier_id')) {
            final cid = body['courier_id'];
            if (cid == null || cid.toString().isEmpty) {
              o['courier_id'] = null;
              o['courier_name'] = null;
              o['courier_phone'] = null;
            } else {
              for (final rawU in users) {
                final u = rawU as Map<String, dynamic>;
                if (u['id'] == cid) {
                  o['courier_id'] = u['id'];
                  o['courier_name'] = '${u['first_name']} ${u['last_name']}'.trim();
                  o['courier_phone'] = u['phone'];
                }
              }
            }
          }
          await _save();
          return o;
        }
      }
      throw Exception('Commande introuvable.');
    }

    if (method == 'GET' && path == '/admin/users') {
      final roleFilter = uri.queryParameters['role'];
      return users
          .map((e) => e as Map<String, dynamic>)
          .where((u) => roleFilter == null || u['role'] == roleFilter)
          .map(_sanitizeUser)
          .toList();
    }

    if (method == 'POST' && path == '/admin/users') {
      final firstName = (body?['first_name']?.toString() ?? '').trim();
      final lastName = (body?['last_name']?.toString() ?? '').trim();
      final phone = _normalizePhone(body?['phone']?.toString() ?? '');
      final password = body?['password']?.toString() ?? 'livreur1234';
      final role = (body?['role']?.toString() ?? 'COURIER').toUpperCase();
      final created = <String, dynamic>{
        'id': 'u-${role.toLowerCase()}-${_randHex(6)}',
        'first_name': firstName,
        'last_name': lastName,
        'phone': phone,
        'email': null,
        'password': password,
        'role': role,
        'special_admin_id': null,
        'is_active': body?['is_active'] != false,
        'created_at': DateTime.now().toIso8601String(),
      };
      users.add(created);
      await _save();
      return _sanitizeUser(created);
    }

    if (method == 'PATCH' &&
        RegExp(r'^/admin/users/[^/]+/status$').hasMatch(path)) {
      final id = path.split('/')[3];
      for (final raw in users) {
        final u = raw as Map<String, dynamic>;
        if (u['id'] == id) {
          u['is_active'] = body?['is_active'] == true;
          await _save();
          return _sanitizeUser(u);
        }
      }
      throw Exception('Compte utilisateur introuvable.');
    }

    if (method == 'POST' && path == '/admin/reset-demo') {
      await clearPersistedJson(_dbFileName);
      _db = null;
      await resetToInitialSeed();
      return {'reset': true};
    }

    throw Exception('Route JSON locale non gérée : $method $path');
  }
}
