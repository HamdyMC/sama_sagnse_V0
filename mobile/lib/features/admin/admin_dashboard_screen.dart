import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/models/sama_models.dart';
import '../../core/services/sama_api_store.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/entrelacs_logo.dart';
import '../../core/widgets/sama_fabric_image.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, required this.store});

  final SamaAppStore store;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _tabIndex = 0;
  OrderStatus? _orderStatusFilter;
  String _productSearch = '';
  bool _lowStockOnly = false;
  final ImagePicker _picker = ImagePicker();

  String _autoSku() {
    final code = (DateTime.now().millisecondsSinceEpoch % 100000)
        .toString()
        .padLeft(5, '0');
    return 'SS-$code';
  }

  Future<void> _openProductDialog([FabricProduct? existing]) async {
    final store = widget.store;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final autoSku = existing?.sku ?? _autoSku();
    final priceCtrl = TextEditingController(
      text: '${existing?.priceFcfa ?? 8000}',
    );
    final minCtrl = TextEditingController(
      text: '${existing?.minOrderQty ?? 2}',
    );
    final stockCtrl = TextEditingController(
      text: '${existing?.stockQuantity ?? 20}',
    );
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final colorsCtrl = TextEditingController(
      text: existing != null ? existing.colors.join(', ') : '',
    );
    String selectedCatId = existing?.categoryId ??
        (store.categories.isNotEmpty ? store.categories.first.id : '');
    final List<String> imageList = existing != null && existing.images.isNotEmpty
        ? existing.images.map((e) => e.imageUrl).toList()
        : ['assets/images/fabrics/fabric_1.jpg'];
    final List<String> videoList = existing != null
        ? List<String>.from(existing.videos)
        : [];

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          Future<void> pickImage(ImageSource source) async {
            try {
              final picked = await _picker.pickImage(
                source: source,
                maxWidth: 900,
                maxHeight: 1125,
                imageQuality: 80,
              );
              if (picked == null) return;
              final bytes = await picked.readAsBytes();
              final b64 = base64Encode(bytes);
              setDialogState(() {
                imageList.add('data:image/jpeg;base64,$b64');
              });
            } catch (_) {
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Impossible de charger cette image.'),
                  ),
                );
              }
            }
          }

          Future<void> pickVideo(ImageSource source) async {
            try {
              final picked = await _picker.pickVideo(source: source);
              if (picked == null) return;
              setDialogState(() {
                videoList.add(picked.path);
              });
            } catch (_) {
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Impossible de charger cette vidéo.'),
                  ),
                );
              }
            }
          }

          return AlertDialog(
            title: Text(
              existing == null ? 'Ajouter un tissu' : 'Modifier le tissu',
              style: Theme.of(ctx).textTheme.headlineSmall,
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (store.categories.isNotEmpty)
                    DropdownButtonFormField<String>(
                      initialValue: selectedCatId,
                      decoration: const InputDecoration(labelText: 'Catégorie'),
                      items: store.categories
                          .map(
                            (c) => DropdownMenuItem(
                              value: c.id,
                              child: Text(c.name),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) selectedCatId = v;
                      },
                    ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Nom du tissu *'),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Référence interne (SKU généré auto.) : $autoSku',
                    style: const TextStyle(
                      fontSize: 11,
                      color: SamaSagnsePalette.taupeGrey,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: priceCtrl,
                    keyboardType: TextInputType.number,
                    decoration:
                        const InputDecoration(labelText: 'Prix (FCFA) *'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: minCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Min (mètres)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: stockCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Stock Max',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: colorsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Couleurs (séparées par virgule)',
                      hintText: 'Ex: Or Impérial, Prune, Émeraude',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Photos du tissu (${imageList.length})',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (imageList.isNotEmpty)
                    SizedBox(
                      height: 82,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: imageList.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) => Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 68,
                                height: 82,
                                child: SamaFabricImage(source: imageList[idx]),
                              ),
                            ),
                            if (imageList.length > 1)
                              Positioned(
                                top: 2,
                                right: 2,
                                child: GestureDetector(
                                  onTap: () => setDialogState(
                                    () => imageList.removeAt(idx),
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                      Icons.close,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => pickImage(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined,
                              size: 16),
                          label: const Text(
                            '+ Photo',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => pickImage(ImageSource.camera),
                          icon: const Icon(Icons.photo_camera_outlined,
                              size: 16),
                          label: const Text(
                            'Caméra',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Vidéos (${videoList.length})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => pickVideo(ImageSource.gallery),
                        icon: const Icon(Icons.video_call_outlined, size: 18),
                        label: const Text(
                          '+ Vidéo',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  for (int vIdx = 0; vIdx < videoList.length; vIdx++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: SamaSagnsePalette.pureLinen,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: SamaSagnsePalette.sandBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.videocam_outlined,
                            size: 16,
                            color: SamaSagnsePalette.satinGold,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Vidéo ${vIdx + 1}',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                          IconButton(
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            onPressed: () =>
                                setDialogState(() => videoList.removeAt(vIdx)),
                            icon: const Icon(Icons.close, size: 16),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Description'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (nameCtrl.text.trim().isEmpty) return;
                  final parsedColors = colorsCtrl.text
                      .split(',')
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty)
                      .toList();
                  await store.adminSaveProduct(
                    productId: existing?.id,
                    categoryId: selectedCatId,
                    sku: autoSku,
                    name: nameCtrl.text,
                    priceFcfa: int.tryParse(priceCtrl.text) ?? 8000,
                    minOrderQty: double.tryParse(minCtrl.text) ?? 1.0,
                    qtyStep: existing?.qtyStep ?? 0.5,
                    stockQuantity: double.tryParse(stockCtrl.text) ?? 0.0,
                    imageUrls: imageList,
                    colors: parsedColors,
                    videos: videoList,
                    description: descCtrl.text,
                  );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                child: Text(existing == null ? 'Publier' : 'Enregistrer'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openCreateCourierDialog() async {
    final firstCtrl = TextEditingController();
    final lastCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final pwdCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Nouveau livreur (actif immédiatement)',
          style: Theme.of(ctx).textTheme.headlineSmall,
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: firstCtrl,
                decoration: const InputDecoration(labelText: 'Prénom *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: lastCtrl,
                decoration: const InputDecoration(labelText: 'Nom *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Téléphone (login) *',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pwdCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Mot de passe *'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (firstCtrl.text.trim().isEmpty ||
                  lastCtrl.text.trim().isEmpty ||
                  phoneCtrl.text.trim().isEmpty ||
                  pwdCtrl.text.length < 4) {
                return;
              }
              await widget.store.adminCreateCourier(
                firstName: firstCtrl.text,
                lastName: lastCtrl.text,
                phone: phoneCtrl.text,
                password: pwdCtrl.text,
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Créer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final stats = store.adminStats;
    final titles = [
      'Stats & Vues',
      'Produits & Stock',
      'Commandes',
      'Équipe & Zones',
    ];

    Widget body;
    if (_tabIndex == 0) {
      body = RefreshIndicator(
        onRefresh: store.refreshRoleData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (stats != null) ...[
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.85,
                children: [
                  _KpiCard(
                    label: 'Chiffre d’affaires',
                    value: formatFcfa(stats.revenueFcfa),
                    color: SamaSagnsePalette.statusSuccess,
                  ),
                  _KpiCard(
                    label: 'Vues Produits',
                    value: '${stats.totalViews}',
                    color: SamaSagnsePalette.satinGold,
                  ),
                  _KpiCard(
                    label: 'Commandes',
                    value: '${stats.totalOrders}',
                    color: SamaSagnsePalette.ebony,
                  ),
                  _KpiCard(
                    label: 'Alertes Stock',
                    value: '${stats.lowStockProducts}',
                    color: SamaSagnsePalette.statusWarning,
                  ),
                  _KpiCard(
                    label: 'Satisfaction (${stats.reviewsCount} avis)',
                    value: stats.satisfactionAvg != null
                        ? '${stats.satisfactionAvg!.toStringAsFixed(1)} / 5 ★'
                        : 'Aucun avis',
                    color: SamaSagnsePalette.satinGold,
                  ),
                  _KpiCard(
                    label: 'Livraison / Produit',
                    value: stats.reviewsCount > 0
                        ? '${stats.avgDeliveryRating?.toStringAsFixed(1) ?? "-"}★ / ${stats.avgProductRating?.toStringAsFixed(1) ?? "-"}★'
                        : '—',
                    color: SamaSagnsePalette.statusSuccess,
                  ),
                ],
              ),
              if (stats.pendingCancellationsCount > 0) ...[
                const SizedBox(height: 12),
                InkWell(
                  onTap: () => setState(() => _tabIndex = 2),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: SamaSagnsePalette.statusDanger
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: SamaSagnsePalette.statusDanger
                            .withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.report_problem_outlined,
                          color: SamaSagnsePalette.statusDanger,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${stats.pendingCancellationsCount} demande(s) d’annulation en attente de décision.',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: SamaSagnsePalette.statusDanger,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: SamaSagnsePalette.statusDanger,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Text(
                'Classement des vues par produit',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 10),
              for (final ps in stats.productStats)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: SamaSagnsePalette.pureWhite,
                    borderRadius:
                        BorderRadius.circular(SamaSagnseTheme.cardRadius),
                    border: Border.all(color: SamaSagnsePalette.sandBorder),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ps['name']?.toString() ?? '',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              'Vendus : ${ps['sold_qty']} ${ps['unit_label']} • CA : ${formatFcfa(((ps['revenue_fcfa'] ?? 0) as num).toInt())}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: SamaSagnsePalette.taupeGrey,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          const Icon(
                            Icons.visibility_outlined,
                            size: 16,
                            color: SamaSagnsePalette.satinGold,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${ps['views_count'] ?? 0}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
            ] else
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              ),
          ],
        ),
      );
    } else if (_tabIndex == 1) {
      final q = _productSearch.trim().toLowerCase();
      final filteredProducts = store.products.where((p) {
        if (_lowStockOnly && p.stockQuantity >= 10) return false;
        if (q.isEmpty) return true;
        return p.name.toLowerCase().contains(q) ||
            p.sku.toLowerCase().contains(q) ||
            p.categoryName.toLowerCase().contains(q) ||
            p.colors.any((c) => c.toLowerCase().contains(q));
      }).toList();

      body = Column(
        children: [
          Container(
            color: SamaSagnsePalette.pureWhite,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              children: [
                  TextField(
                  onChanged: (v) => setState(() => _productSearch = v),
                  decoration: const InputDecoration(
                    hintText: 'Rechercher par nom, SKU, couleur ou catégorie...',
                    prefixIcon: Icon(Icons.search_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${filteredProducts.length} tissu(s)',
                      style: const TextStyle(
                        fontSize: 12,
                        color: SamaSagnsePalette.taupeGrey,
                      ),
                    ),
                    FilterChip(
                      label: const Text(
                        'Stock faible (< 10 m)',
                        style: TextStyle(fontSize: 11),
                      ),
                      selected: _lowStockOnly,
                      selectedColor: SamaSagnsePalette.statusWarning
                          .withValues(alpha: 0.2),
                      onSelected: (v) => setState(() => _lowStockOnly = v),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: RefreshIndicator(
              onRefresh: store.refreshRoleData,
              child: filteredProducts.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(24),
                      children: const [
                        SizedBox(height: 40),
                        Text(
                          'Aucun tissu ne correspond à votre recherche.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: SamaSagnsePalette.taupeGrey),
                        ),
                      ],
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 84),
                      itemCount: filteredProducts.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, idx) {
                        final prod = filteredProducts[idx];
                        final isLow = prod.stockQuantity < 10;
                        final isOut = prod.stockQuantity <= 0;
                        return InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => AdminProductDetailScreen(
                                  productId: prod.id,
                                  store: store,
                                  onEdit: (p) => _openProductDialog(p),
                                ),
                              ),
                            );
                          },
                          borderRadius:
                              BorderRadius.circular(SamaSagnseTheme.cardRadius),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: SamaSagnsePalette.pureWhite,
                              borderRadius: BorderRadius.circular(
                                SamaSagnseTheme.cardRadius,
                              ),
                              border: Border.all(
                                color: isLow
                                    ? SamaSagnsePalette.statusWarning
                                        .withValues(alpha: 0.55)
                                    : SamaSagnsePalette.sandBorder,
                              ),
                            ),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: SizedBox(
                                    width: 56,
                                    height: 68,
                                    child: SamaFabricImage(
                                      source: prod.primaryImageUrl,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        prod.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: (isOut
                                                  ? SamaSagnsePalette
                                                      .statusDanger
                                                  : isLow
                                                      ? SamaSagnsePalette
                                                          .statusWarning
                                                      : SamaSagnsePalette
                                                          .statusSuccess)
                                              .withValues(alpha: 0.14),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          isOut
                                              ? 'Rupture (0 ${prod.unitLabel})'
                                              : isLow
                                                  ? 'Stock faible : ${formatQuantity(prod.stockQuantity)} ${prod.unitLabel}'
                                                  : 'Stock restant : ${formatQuantity(prod.stockQuantity)} ${prod.unitLabel}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: isOut
                                                ? SamaSagnsePalette.statusDanger
                                                : isLow
                                                    ? SamaSagnsePalette
                                                        .statusWarning
                                                    : SamaSagnsePalette
                                                        .statusSuccess,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: SamaSagnsePalette.taupeGrey,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      );
    } else if (_tabIndex == 2) {
      final filtered = _orderStatusFilter == null
          ? store.adminOrders
          : store.adminOrders
              .where((o) => o.status == _orderStatusFilter)
              .toList();

      body = Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                ChoiceChip(
                  label: Text('Toutes (${store.adminOrders.length})'),
                  selected: _orderStatusFilter == null,
                  onSelected: (_) => setState(() => _orderStatusFilter = null),
                ),
                for (final st in OrderStatus.values) ...[
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(st.labelFr),
                    selected: _orderStatusFilter == st,
                    onSelected: (_) => setState(() => _orderStatusFilter = st),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: store.loadAdminOrders,
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, idx) {
                  final o = filtered[idx];
                  return Container(
                    padding: const EdgeInsets.all(14),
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
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              o.status.labelFr,
                              style: TextStyle(
                                color: o.status.color,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${o.customerFullName} • ${o.customerPhone} • ${formatFcfa(o.totalFcfa)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        Text(
                          '${o.deliveryMethod.labelFr} • ${o.deliveryZoneName} — ${o.deliveryAddress}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: SamaSagnsePalette.taupeGrey,
                          ),
                        ),
                        if (o.deliveryMethod == DeliveryMethod.tailorDelivery &&
                            o.tailorWorkshopName != null)
                          Text(
                            'Atelier : ${o.tailorWorkshopName} • Tél. tailleur : ${o.tailorPhone ?? "—"}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        if (o.estimatedDeliveryDate != null)
                          Text(
                            'Livraison prévue : ${formatDateFr(o.estimatedDeliveryDate)}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: SamaSagnsePalette.ebony,
                            ),
                          ),
                        Text(
                          'Paiement : ${o.paymentMethod.labelFr}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: SamaSagnsePalette.taupeGrey,
                          ),
                        ),
                        if (o.cancellationRequest?.status == 'PENDING') ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: SamaSagnsePalette.statusDanger
                                  .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: SamaSagnsePalette.statusDanger
                                    .withValues(alpha: 0.45),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  "Demande d’annulation du client",
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: SamaSagnsePalette.statusDanger,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Motif : « ${o.cancellationRequest!.reason} »',
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              SamaSagnsePalette.statusDanger,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                        ),
                                        onPressed: () =>
                                            store.adminUpdateOrderStatus(
                                          o.id,
                                          cancellationDecision: 'APPROVE',
                                        ),
                                        child: const Text(
                                          'Accepter & Annuler',
                                          style: TextStyle(fontSize: 11.5),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                        ),
                                        onPressed: () =>
                                            store.adminUpdateOrderStatus(
                                          o.id,
                                          cancellationDecision: 'REJECT',
                                        ),
                                        child: const Text(
                                          'Refuser',
                                          style: TextStyle(fontSize: 11.5),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (o.review != null) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: SamaSagnsePalette.satinGold
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: SamaSagnsePalette.satinGold
                                    .withValues(alpha: 0.4),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Avis client : Livraison ${o.review!.deliveryRating}/5 ★ • Produit ${o.review!.productRating}/5 ★',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (o.review!.comment != null &&
                                    o.review!.comment!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    '« ${o.review!.comment} »',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: SamaSagnsePalette.taupeGrey,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        DropdownButtonFormField<OrderStatus>(
                          initialValue: o.status,
                          decoration: const InputDecoration(
                            labelText: 'Changer le statut',
                          ),
                          items: OrderStatus.values
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s,
                                  child: Text(s.labelFr),
                                ),
                              )
                              .toList(),
                          onChanged: (next) {
                            if (next != null) {
                              store.adminUpdateOrderStatus(o.id, status: next);
                            }
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      );
    } else {
      body = RefreshIndicator(
        onRefresh: store.refreshRoleData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Livreurs (${store.adminCouriers.length})',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                ElevatedButton.icon(
                  onPressed: _openCreateCourierDialog,
                  icon: const Icon(
                    Icons.person_add_outlined,
                    size: 18,
                    color: SamaSagnsePalette.satinGold,
                  ),
                  label: const Text('Ajouter'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final c in store.adminCouriers)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SamaSagnsePalette.pureWhite,
                  borderRadius:
                      BorderRadius.circular(SamaSagnseTheme.cardRadius),
                  border: Border.all(
                    color: c.isActive
                        ? SamaSagnsePalette.sandBorder
                        : SamaSagnsePalette.statusWarning
                            .withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.fullName,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            c.phone,
                            style: const TextStyle(
                              fontSize: 12,
                              color: SamaSagnsePalette.taupeGrey,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: (c.isActive
                                      ? SamaSagnsePalette.statusSuccess
                                      : SamaSagnsePalette.statusWarning)
                                  .withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              c.isActive
                                  ? 'Actif'
                                  : 'En attente d’activation',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: c.isActive
                                    ? SamaSagnsePalette.statusSuccess
                                    : SamaSagnsePalette.statusWarning,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: c.isActive
                            ? SamaSagnsePalette.statusDanger
                            : SamaSagnsePalette.statusSuccess,
                      ),
                      onPressed: () =>
                          store.adminSetUserActive(c.id, !c.isActive),
                      child: Text(c.isActive ? 'Désactiver' : 'Activer'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 18),
            Text(
              'Zones de livraison (${store.deliveryZones.length})',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 10),
            for (final z in store.deliveryZones)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: SamaSagnsePalette.pureWhite,
                  borderRadius:
                      BorderRadius.circular(SamaSagnseTheme.cardRadius),
                  border: Border.all(color: SamaSagnsePalette.sandBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            z.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            z.estimatedDelay,
                            style: const TextStyle(
                              fontSize: 11,
                              color: SamaSagnsePalette.taupeGrey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatFcfa(z.feeFcfa),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SamaSagnsePalette.satinGold.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
                border: Border.all(
                  color: SamaSagnsePalette.satinGold.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Serveur JSON embarqué actif sur l’appareil',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Toutes vos modifications (stock, vues, commandes, livreurs) sont enregistrées localement sur votre téléphone sans besoin du PC.',
                    style: TextStyle(fontSize: 11),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await store.resetDemoDatabase();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Base JSON de démonstration réinitialisée.',
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.restore_rounded, size: 17),
                    label: const Text('Réinitialiser la base JSON démo'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: store.logout,
              icon: const Icon(
                Icons.logout_rounded,
                color: SamaSagnsePalette.statusDanger,
              ),
              label: const Text(
                'Déconnexion Admin',
                style: TextStyle(color: SamaSagnsePalette.statusDanger),
              ),
            ),
          ],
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
            Text(titles[_tabIndex]),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: store.refreshRoleData,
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
      floatingActionButton: _tabIndex == 1
          ? FloatingActionButton.extended(
              backgroundColor: SamaSagnsePalette.ebony,
              foregroundColor: SamaSagnsePalette.pureWhite,
              onPressed: () => _openProductDialog(),
              icon: const Icon(Icons.add, color: SamaSagnsePalette.satinGold),
              label: const Text('Ajouter un tissu'),
            )
          : null,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: SamaSagnsePalette.sandBorder, width: 1),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _tabIndex,
          onDestinationSelected: (i) => setState(() => _tabIndex = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart_rounded),
              label: 'Stats',
            ),
            NavigationDestination(
              icon: Icon(Icons.inventory_2_outlined),
              selectedIcon: Icon(Icons.inventory_2_rounded),
              label: 'Produits',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              selectedIcon: Icon(Icons.receipt_long_rounded),
              label: 'Commandes',
            ),
            NavigationDestination(
              icon: Icon(Icons.group_outlined),
              selectedIcon: Icon(Icons.group_rounded),
              label: 'Équipe',
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SamaSagnsePalette.pureWhite,
        borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
        border: Border.all(color: SamaSagnsePalette.sandBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: SamaSagnsePalette.taupeGrey,
            ),
          ),
          const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
        ],
      ),
    );
  }
}

/// Détail complet d'un produit côté Admin :
/// - Vues, CA généré, quantité déjà commandée, stock restant (alerte < 10m)
/// - Boutons Modifier & Supprimer (avec confirmation).
class AdminProductDetailScreen extends StatelessWidget {
  const AdminProductDetailScreen({
    super.key,
    required this.productId,
    required this.store,
    required this.onEdit,
  });

  final String productId;
  final SamaAppStore store;
  final Future<void> Function(FabricProduct product) onEdit;

  Future<void> _confirmDelete(
    BuildContext context,
    FabricProduct prod,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirmer la suppression'),
        content: Text(
          'Voulez-vous vraiment supprimer « ${prod.name} » du catalogue ? Cette action est irréversible.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: SamaSagnsePalette.statusDanger,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await store.adminDeleteProduct(prod.id);
      if (context.mounted) Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        FabricProduct? prod;
        for (final p in store.products) {
          if (p.id == productId) {
            prod = p;
            break;
          }
        }
        if (prod == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Détail produit')),
            body: const Center(child: Text('Produit introuvable.')),
          );
        }

        Map<String, dynamic>? prodStat;
        for (final s in (store.adminStats?.productStats ?? const [])) {
          if (s['id']?.toString() == prod.id) {
            prodStat = s;
            break;
          }
        }
        final soldQty =
            double.tryParse((prodStat?['sold_qty'] ?? 0).toString()) ?? 0;
        final revenueFcfa = ((prodStat?['revenue_fcfa'] ?? 0) as num).toInt();
        final isLow = prod.stockQuantity < 10;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Détail produit'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AspectRatio(
                aspectRatio: 16 / 10,
                child: ClipRRect(
                  borderRadius:
                      BorderRadius.circular(SamaSagnseTheme.cardRadius),
                  child: SamaFabricImage(source: prod.primaryImageUrl),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: SamaSagnsePalette.pureWhite,
                  borderRadius:
                      BorderRadius.circular(SamaSagnseTheme.cardRadius),
                  border: Border.all(color: SamaSagnsePalette.sandBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      prod.categoryName.toUpperCase(),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      prod.name,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'SKU : ${prod.sku} • ${formatFcfa(prod.priceFcfa)} / ${prod.unitLabel} (Min. ${formatQuantity(prod.minOrderQty)})',
                      style: const TextStyle(
                        fontSize: 12,
                        color: SamaSagnsePalette.taupeGrey,
                      ),
                    ),
                    if (isLow) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: SamaSagnsePalette.statusWarning
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: SamaSagnsePalette.statusWarning
                                .withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              color: SamaSagnsePalette.statusWarning,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Alerte stock faible (< 10 ${prod.unitLabel}s) : il reste ${formatQuantity(prod.stockQuantity)} ${prod.unitLabel}.',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: SamaSagnsePalette.statusWarning,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: 1.9,
                      children: [
                        _KpiCard(
                          label: 'CA généré',
                          value: formatFcfa(revenueFcfa),
                          color: SamaSagnsePalette.statusSuccess,
                        ),
                        _KpiCard(
                          label: 'Quantité commandée',
                          value: '${formatQuantity(soldQty)} ${prod.unitLabel}',
                          color: SamaSagnsePalette.ebony,
                        ),
                        _KpiCard(
                          label: 'Stock restant',
                          value:
                              '${formatQuantity(prod.stockQuantity)} ${prod.unitLabel}',
                          color: isLow
                              ? SamaSagnsePalette.statusWarning
                              : SamaSagnsePalette.statusSuccess,
                        ),
                        _KpiCard(
                          label: 'Nombre de vues',
                          value: '${prod.viewsCount}',
                          color: SamaSagnsePalette.satinGold,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => store.adminUpdateProduct(
                              prod!.id,
                              stockQuantity: (prod.stockQuantity -
                                      prod.minOrderQty)
                                  .clamp(0, 9999)
                                  .toDouble(),
                            ),
                            child: Text(
                              'Stock -${formatQuantity(prod.minOrderQty)}',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => store.adminUpdateProduct(
                              prod!.id,
                              stockQuantity:
                                  prod.stockQuantity + prod.minOrderQty,
                            ),
                            child: Text(
                              'Stock +${formatQuantity(prod.minOrderQty)}',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => onEdit(prod!),
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: SamaSagnsePalette.satinGold,
                            ),
                            label: const Text('Modifier'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: SamaSagnsePalette.statusDanger,
                            side: const BorderSide(
                              color: SamaSagnsePalette.statusDanger,
                            ),
                          ),
                          onPressed: () => _confirmDelete(context, prod!),
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Supprimer'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
