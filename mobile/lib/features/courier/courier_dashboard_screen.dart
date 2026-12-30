import 'package:flutter/material.dart';
import '../../core/models/sama_models.dart';
import '../../core/services/sama_api_store.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/entrelacs_logo.dart';
import '../../core/widgets/osm_tile_map.dart';

class CourierDashboardScreen extends StatefulWidget {
  const CourierDashboardScreen({super.key, required this.store});

  final SamaAppStore store;

  @override
  State<CourierDashboardScreen> createState() => _CourierDashboardScreenState();
}

class _CourierDashboardScreenState extends State<CourierDashboardScreen> {
  int _tabIndex = 0;

  void _openOrderDetail(CustomerOrder order) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CourierOrderDetailScreen(
          order: order,
          store: widget.store,
          onStatusChanged: (targetTab) {
            if (mounted) setState(() => _tabIndex = targetTab);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final available = store.courierOrders
        .where(
          (o) =>
              o.status == OrderStatus.validated ||
              o.status == OrderStatus.prepared,
        )
        .toList();
    final inTransit = store.courierOrders
        .where((o) => o.status == OrderStatus.inTransit)
        .toList();
    final completed = store.courierOrders
        .where((o) => o.status == OrderStatus.completed)
        .toList();

    final tabTitles = ['Courses à livrer', 'En cours', 'Terminées', 'Profil'];

    Widget body;
    if (_tabIndex == 3) {
      final user = store.currentUser;
      body = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: SamaSagnsePalette.pureWhite,
              borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
              border: Border.all(color: SamaSagnsePalette.sandBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: SamaSagnsePalette.satinGold.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.delivery_dining_rounded,
                        color: SamaSagnsePalette.ebony,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.fullName ?? 'Livreur',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          Text(
                            user?.phone ?? '',
                            style: const TextStyle(
                              color: SamaSagnsePalette.taupeGrey,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 28),
                Row(
                  children: [
                    Expanded(
                      child: _StatPill(
                        label: 'À livrer',
                        value: '${available.length}',
                        color: SamaSagnsePalette.satinGold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatPill(
                        label: 'En cours',
                        value: '${inTransit.length}',
                        color: SamaSagnsePalette.statusWarning,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatPill(
                        label: 'Terminées',
                        value: '${completed.length}',
                        color: SamaSagnsePalette.statusSuccess,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: store.logout,
                    icon: const Icon(
                      Icons.logout_rounded,
                      color: SamaSagnsePalette.statusDanger,
                    ),
                    label: const Text(
                      'Changer d’espace / Déconnexion',
                      style: TextStyle(color: SamaSagnsePalette.statusDanger),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      final list = _tabIndex == 0
          ? available
          : _tabIndex == 1
              ? inTransit
              : completed;

      body = RefreshIndicator(
        onRefresh: store.loadCourierOrders,
        child: list.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 60),
                  const Icon(
                    Icons.delivery_dining_outlined,
                    size: 52,
                    color: SamaSagnsePalette.satinGold,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _tabIndex == 0
                        ? 'Aucune nouvelle course à prendre en charge.'
                        : _tabIndex == 1
                            ? 'Aucune course en cours d’expédition.'
                            : 'Aucune course terminée pour le moment.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: SamaSagnsePalette.taupeGrey),
                  ),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final o = list[index];
                  return InkWell(
                    onTap: () => _openOrderDetail(o),
                    borderRadius: BorderRadius.circular(
                      SamaSagnseTheme.cardRadius,
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: SamaSagnsePalette.pureWhite,
                        borderRadius: BorderRadius.circular(
                          SamaSagnseTheme.cardRadius,
                        ),
                        border: Border.all(color: SamaSagnsePalette.sandBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                o.orderNumber,
                                style: const TextStyle(
                                  fontFamily: SamaSagnseTheme.serifFontFamily,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: o.status.color.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  o.status.labelFr,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: o.status.color,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(
                                Icons.person_outline_rounded,
                                size: 15,
                                color: SamaSagnsePalette.taupeGrey,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${o.customerFullName} • ${o.customerPhone}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                o.deliveryMethod ==
                                        DeliveryMethod.tailorDelivery
                                    ? Icons.content_cut_rounded
                                    : Icons.location_on_outlined,
                                size: 15,
                                color: SamaSagnsePalette.terracotta,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  o.deliveryMethod ==
                                              DeliveryMethod.tailorDelivery &&
                                          o.tailorWorkshopName != null
                                      ? 'Atelier ${o.tailorWorkshopName} • ${o.deliveryZoneName} — ${o.deliveryAddress}'
                                      : '${o.deliveryZoneName} — ${o.deliveryAddress}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: SamaSagnsePalette.taupeGrey,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (o.estimatedDeliveryDate != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Livraison prévue : ${formatDateFr(o.estimatedDeliveryDate)}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: SamaSagnsePalette.ebony,
                              ),
                            ),
                          ],
                          const Divider(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                formatFcfa(o.totalFcfa),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => _openOrderDetail(o),
                                icon: const Icon(
                                  Icons.map_outlined,
                                  size: 16,
                                  color: SamaSagnsePalette.satinGold,
                                ),
                                label: const Text(
                                  'Ouvrir le détail & la carte',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const EntrelacsLogo(size: 28),
            const SizedBox(width: 8),
            Text(tabTitles[_tabIndex]),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: store.loadCourierOrders,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Déconnexion',
            onPressed: store.logout,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: body,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: SamaSagnsePalette.sandBorder, width: 1),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _tabIndex,
          onDestinationSelected: (i) => setState(() => _tabIndex = i),
          destinations: [
            NavigationDestination(
              icon: Badge(
                isLabelVisible: available.isNotEmpty,
                label: Text('${available.length}'),
                child: const Icon(Icons.location_on_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: available.isNotEmpty,
                label: Text('${available.length}'),
                child: const Icon(Icons.location_on_rounded),
              ),
              label: 'À livrer',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: inTransit.isNotEmpty,
                label: Text('${inTransit.length}'),
                child: const Icon(Icons.delivery_dining_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: inTransit.isNotEmpty,
                label: Text('${inTransit.length}'),
                child: const Icon(Icons.delivery_dining_rounded),
              ),
              label: 'En cours',
            ),
            const NavigationDestination(
              icon: Icon(Icons.check_circle_outline),
              selectedIcon: Icon(Icons.check_circle_rounded),
              label: 'Terminées',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}

/// Écran de détail d'une course livreur :
/// - Avant démarrage (`VALIDATED`) : infos client + bouton Appeler le client + carte + Commencer la course.
/// - En cours (`IN_TRANSIT`) : carte itinéraire quasi plein écran + moto orientée + actions Appeler & Terminer la course.
class CourierOrderDetailScreen extends StatefulWidget {
  const CourierOrderDetailScreen({
    super.key,
    required this.order,
    required this.store,
    required this.onStatusChanged,
  });

  final CustomerOrder order;
  final SamaAppStore store;
  final void Function(int targetTab) onStatusChanged;

  @override
  State<CourierOrderDetailScreen> createState() =>
      _CourierOrderDetailScreenState();
}

class _CourierOrderDetailScreenState extends State<CourierOrderDetailScreen> {
  bool _busy = false;

  Future<void> _callCustomer(String phone) async {
    final ok = await SamaAppStore.dialPhone(phone);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Numéro du client : $phone'),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    CustomerOrder o = widget.order;
    for (final candidate in store.courierOrders) {
      if (candidate.id == widget.order.id) {
        o = candidate;
        break;
      }
    }

    // Mode plein écran dédié lorsque la course est en cours d'expédition
    if (o.status == OrderStatus.inTransit) {
      return Scaffold(
        appBar: AppBar(
          title: Text('${o.orderNumber} • En route'),
        ),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                color: SamaSagnsePalette.pureWhite,
                border: Border(
                  bottom: BorderSide(color: SamaSagnsePalette.sandBorder),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${o.customerFullName} • ${o.customerPhone}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          '${o.deliveryZoneName} — ${o.deliveryAddress}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: SamaSagnsePalette.taupeGrey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    formatFcfa(o.totalFcfa),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: (o.customerLat != null && o.customerLng != null)
                    ? OsmTileMap(
                        lat: o.customerLat!,
                        lng: o.customerLng!,
                        height: null,
                        markerLabel: 'Client',
                        showGpsButton: true,
                        showRoute: true,
                        routeOriginLat: kStoreLat,
                        routeOriginLng: kStoreLng,
                        routeOriginLabel: 'Moi',
                      )
                    : Center(
                        child: Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: SamaSagnsePalette.pureWhite,
                            borderRadius: BorderRadius.circular(12),
                            border:
                                Border.all(color: SamaSagnsePalette.sandBorder),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.content_cut_rounded,
                                size: 40,
                                color: SamaSagnsePalette.satinGold,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                o.tailorWorkshopName ?? 'Atelier tailleur',
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${o.deliveryZoneName} — ${o.deliveryAddress}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: SamaSagnsePalette.taupeGrey,
                                ),
                              ),
                              if (o.tailorPhone != null) ...[
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      _callCustomer(o.tailorPhone!),
                                  icon: const Icon(
                                    Icons.call_rounded,
                                    size: 18,
                                    color: SamaSagnsePalette.terracotta,
                                  ),
                                  label: Text(
                                    'Appeler le tailleur (${o.tailorPhone})',
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
              ),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                decoration: const BoxDecoration(
                  color: SamaSagnsePalette.pureWhite,
                  border: Border(
                    top: BorderSide(color: SamaSagnsePalette.sandBorder),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (o.deliveryMethod == DeliveryMethod.tailorDelivery &&
                        o.tailorPhone != null) ...[
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _callCustomer(o.tailorPhone!),
                          icon: const Icon(
                            Icons.content_cut_rounded,
                            size: 17,
                            color: SamaSagnsePalette.satinGold,
                          ),
                          label: Text('Appeler le tailleur (${o.tailorPhone})'),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _callCustomer(o.customerPhone),
                          icon: const Icon(
                            Icons.call_rounded,
                            size: 18,
                            color: SamaSagnsePalette.terracotta,
                          ),
                          label: const Text('Client'),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: SamaSagnsePalette.statusSuccess,
                            ),
                            onPressed: _busy
                                ? null
                                : () async {
                                    setState(() => _busy = true);
                                    await store.completeCourierCourse(o.id);
                                    if (!mounted) return;
                                    widget.onStatusChanged(2);
                                    Navigator.of(context).pop();
                                  },
                            icon: const Icon(Icons.check_circle_outline),
                            label: Text(
                              _busy ? 'Validation...' : 'Terminer la course',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(o.orderNumber),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: SamaSagnsePalette.pureWhite,
              borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
              border: Border.all(color: SamaSagnsePalette.sandBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        o.customerFullName,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: o.status.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        o.status.labelFr,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: o.status.color,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        'Téléphone : ${o.customerPhone}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => _callCustomer(o.customerPhone),
                      icon: const Icon(
                        Icons.call_rounded,
                        size: 16,
                        color: SamaSagnsePalette.terracotta,
                      ),
                      label: const Text(
                        'Appeler le client',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${o.deliveryZoneName} — ${o.deliveryAddress}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: SamaSagnsePalette.taupeGrey,
                  ),
                ),
                if (o.deliveryMethod == DeliveryMethod.tailorDelivery &&
                    o.tailorWorkshopName != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: SamaSagnsePalette.pureLinen,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: SamaSagnsePalette.sandBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Atelier : ${o.tailorWorkshopName}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12.5,
                                ),
                              ),
                              if (o.tailorPhone != null)
                                Text(
                                  'Tél. tailleur : ${o.tailorPhone}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: SamaSagnsePalette.taupeGrey,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (o.tailorPhone != null)
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () => _callCustomer(o.tailorPhone!),
                            icon: const Icon(
                              Icons.call_rounded,
                              size: 16,
                              color: SamaSagnsePalette.satinGold,
                            ),
                            label: const Text(
                              'Tailleur',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (o.estimatedDeliveryDate != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Date de livraison prévue : ${formatDateFr(o.estimatedDeliveryDate)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const Divider(height: 20),
                const Text(
                  'Articles à livrer',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 6),
                for (final item in o.items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      '• ${item.productName} (${formatQuantity(item.quantity)} ${item.unitLabel})',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  'Total commande : ${formatFcfa(o.totalFcfa)}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (o.customerLat != null && o.customerLng != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: SamaSagnsePalette.pureWhite,
                borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
                border: Border.all(color: SamaSagnsePalette.sandBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Carte & Itinéraire OpenStreetMap',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Cliquez sur « Me situer (GPS) » pour tracer la route réelle depuis votre position jusqu’au client.',
                    style: TextStyle(
                      fontSize: 11,
                      color: SamaSagnsePalette.taupeGrey,
                    ),
                  ),
                  const SizedBox(height: 10),
                  OsmTileMap(
                    lat: o.customerLat!,
                    lng: o.customerLng!,
                    height: 270,
                    markerLabel: 'Client',
                    showGpsButton: true,
                    showRoute: true,
                    routeOriginLat: kStoreLat,
                    routeOriginLng: kStoreLng,
                    routeOriginLabel: 'Moi / Départ',
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (o.status == OrderStatus.validated ||
              o.status == OrderStatus.prepared)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _busy
                    ? null
                    : () async {
                        setState(() => _busy = true);
                        await store.startCourierCourse(o.id);
                        if (!mounted) return;
                        setState(() => _busy = false);
                        widget.onStatusChanged(1);
                      },
                icon: const Icon(
                  Icons.navigation_outlined,
                  color: SamaSagnsePalette.satinGold,
                ),
                label: Text(_busy ? 'Démarrage...' : 'Commencer la course'),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: SamaSagnsePalette.pureLinen,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: SamaSagnsePalette.sandBorder),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: SamaSagnsePalette.taupeGrey,
            ),
          ),
        ],
      ),
    );
  }
}
