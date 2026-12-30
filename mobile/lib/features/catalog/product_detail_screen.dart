import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../core/models/sama_models.dart';
import '../../core/services/sama_api_store.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/sama_fabric_image.dart';
import '../../core/widgets/video_controller.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.product,
    required this.store,
  });

  final FabricProduct product;
  final SamaAppStore store;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late double _quantity;
  late TextEditingController _qtyCtrl;
  final FocusNode _qtyFocusNode = FocusNode();
  int _selectedImageIndex = 0;
  bool _showAddedBanner = false;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    _quantity = widget.product.minOrderQty;
    _qtyCtrl = TextEditingController(text: formatQuantity(_quantity));
    _qtyFocusNode.addListener(() {
      if (!_qtyFocusNode.hasFocus) {
        _commitManualQty(_qtyCtrl.text);
      }
    });
    widget.store.recordProductView(widget.product);
  }

  void _setQuantityAndSync(double next) {
    final p = widget.product;
    final clamped = double.parse(
      next.clamp(p.minOrderQty, p.stockQuantity).toStringAsFixed(2),
    );
    setState(() {
      _quantity = clamped;
      _qtyCtrl.text = formatQuantity(clamped);
    });
  }

  void _commitManualQty(String raw) {
    final normalized = raw.replaceAll(',', '.').trim();
    final parsed = double.tryParse(normalized);
    if (parsed == null) {
      _setQuantityAndSync(_quantity);
      return;
    }
    _setQuantityAndSync(parsed);
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _qtyCtrl.dispose();
    _qtyFocusNode.dispose();
    super.dispose();
  }

  void _openTextureZoomScreen() {
    final p = widget.product;
    final activeImage = p.images.isNotEmpty
        ? p.images[_selectedImageIndex].imageUrl
        : p.textureImageUrl;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => TextureZoomScreen(
          title: p.name,
          imageSource: p.textureImageUrl.isNotEmpty
              ? p.textureImageUrl
              : activeImage,
        ),
      ),
    );
  }

  Future<void> _handleAddToCart() async {
    _commitManualQty(_qtyCtrl.text);
    widget.store.addToCart(widget.product, _quantity);
    _bannerTimer?.cancel();
    setState(() => _showAddedBanner = true);
    _bannerTimer = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _showAddedBanner = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;
    final textTheme = Theme.of(context).textTheme;
    final totalFcfa = (_quantity * p.priceFcfa).round();

    final mediaItems = <({bool isVideo, String url})>[
      for (final img in p.images) (isVideo: false, url: img.imageUrl),
      for (final vid in p.videos) (isVideo: true, url: vid),
    ];
    final safeIdx = mediaItems.isNotEmpty
        ? _selectedImageIndex.clamp(0, mediaItems.length - 1)
        : 0;
    final activeMedia = mediaItems.isNotEmpty ? mediaItems[safeIdx] : null;
    final activeImage =
        (activeMedia != null && !activeMedia.isVideo) ? activeMedia.url : '';

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final cartCount = widget.store.cart.length;
        return Scaffold(
          appBar: AppBar(
            title: Text(p.categoryName),
            actions: [
              if (cartCount > 0)
                IconButton(
                  tooltip: 'Voir mon panier',
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.store.setTab(2);
                  },
                  icon: Badge(
                    label: Text('$cartCount'),
                    child: const Icon(Icons.shopping_bag_outlined),
                  ),
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AspectRatio(
                aspectRatio: SamaSagnseTheme.fabricWornAspectRatio,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
                  child: (activeMedia != null && activeMedia.isVideo)
                      ? _SamaVideoPlayer(
                          key: ValueKey(activeMedia.url),
                          source: activeMedia.url,
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            GestureDetector(
                              onTap: _openTextureZoomScreen,
                              child: Container(
                                color: SamaSagnsePalette.pureWhite,
                                child: SamaFabricImage(source: activeImage),
                              ),
                            ),
                            Positioned(
                              right: 12,
                              bottom: 12,
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: SamaSagnsePalette.pureWhite
                                      .withValues(alpha: 0.96),
                                ),
                                onPressed: _openTextureZoomScreen,
                                icon: const Icon(
                                  Icons.zoom_in_rounded,
                                  size: 18,
                                  color: SamaSagnsePalette.satinGold,
                                ),
                                label: const Text(
                                  'Zoom Texture 1:1',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              if (mediaItems.length > 1) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 64,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: mediaItems.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) {
                      final selected = idx == safeIdx;
                      final item = mediaItems[idx];
                      return GestureDetector(
                        onTap: () => setState(() => _selectedImageIndex = idx),
                        child: Container(
                          width: 64,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: item.isVideo
                                ? SamaSagnsePalette.ebony
                                : SamaSagnsePalette.pureWhite,
                            border: Border.all(
                              color: selected
                                  ? SamaSagnsePalette.satinGold
                                  : SamaSagnsePalette.sandBorder,
                              width: selected ? 2.2 : 1,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: item.isVideo
                              ? const Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.play_circle_fill_rounded,
                                      color: SamaSagnsePalette.satinGold,
                                      size: 24,
                                    ),
                                    Text(
                                      'Vidéo',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                )
                              : SamaFabricImage(source: item.url),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: SamaSagnsePalette.pureWhite,
                  borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
                  border: Border.all(color: SamaSagnsePalette.sandBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: textTheme.headlineMedium),
                    const SizedBox(height: 4),
                    Text(
                      'Min. ${formatQuantity(p.minOrderQty)} ${p.unitLabel} • Max. (stock) ${formatQuantity(p.stockQuantity)} ${p.unitLabel}',
                      style: textTheme.labelSmall,
                    ),
                    if (p.colors.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final c in p.colors)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: SamaSagnsePalette.pureLinen,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: SamaSagnsePalette.sandBorder,
                                ),
                              ),
                              child: Text(
                                c,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Text(
                      '${formatFcfa(p.priceFcfa)} / ${p.unitLabel}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: SamaSagnsePalette.ebony,
                      ),
                    ),
                    const Divider(height: 24),
                    Text(p.description, style: textTheme.bodyLarge),
                    const SizedBox(height: 16),
                    if (p.inStock) ...[
                      Text(
                        'Quantité : ${formatQuantity(_quantity)} ${p.unitLabel}',
                        style: textTheme.titleSmall,
                      ),
                      if (p.stockQuantity > p.minOrderQty)
                        Slider(
                          value: _quantity.clamp(p.minOrderQty, p.stockQuantity),
                          min: p.minOrderQty,
                          max: p.stockQuantity,
                          activeColor: SamaSagnsePalette.satinGold,
                          onChanged: (v) {
                            final snapped = (v / p.qtyStep).round() * p.qtyStep;
                            _setQuantityAndSync(snapped);
                          },
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              IconButton(
                                onPressed: _quantity > p.minOrderQty
                                    ? () => _setQuantityAndSync(
                                          _quantity - p.qtyStep,
                                        )
                                    : null,
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                              SizedBox(
                                width: 84,
                                child: TextField(
                                  controller: _qtyCtrl,
                                  focusNode: _qtyFocusNode,
                                  textAlign: TextAlign.center,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 8,
                                    ),
                                  ),
                                  onChanged: (val) {
                                    final parsed = double.tryParse(
                                      val.replaceAll(',', '.').trim(),
                                    );
                                    if (parsed != null &&
                                        parsed >= p.minOrderQty &&
                                        parsed <= p.stockQuantity) {
                                      setState(() => _quantity = parsed);
                                    }
                                  },
                                  onSubmitted: _commitManualQty,
                                ),
                              ),
                              IconButton(
                                onPressed:
                                    _quantity + p.qtyStep <= p.stockQuantity
                                        ? () => _setQuantityAndSync(
                                              _quantity + p.qtyStep,
                                            )
                                        : null,
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                            ],
                          ),
                          Text(
                            formatFcfa(totalFcfa),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 200),
                        child: _showAddedBanner
                            ? Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: SamaSagnsePalette.statusSuccess
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: SamaSagnsePalette.statusSuccess
                                        .withValues(alpha: 0.4),
                                  ),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.check_circle_rounded,
                                      size: 18,
                                      color: SamaSagnsePalette.statusSuccess,
                                    ),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Tissu ajouté au panier avec succès.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: SamaSagnsePalette.statusSuccess,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _handleAddToCart,
                          icon: const Icon(
                            Icons.shopping_bag_outlined,
                            color: SamaSagnsePalette.satinGold,
                          ),
                          label: Text(
                            'Ajouter au panier • ${formatFcfa(totalFcfa)}',
                          ),
                        ),
                      ),
                      if (cartCount > 0) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.of(context).pop();
                              widget.store.setTab(2);
                            },
                            icon: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 18,
                              color: SamaSagnsePalette.satinGold,
                            ),
                            label: Text('Voir mon panier ($cartCount)'),
                          ),
                        ),
                      ],
                    ] else
                      const Text(
                        'Ce tissu est actuellement en rupture de stock.',
                        style: TextStyle(
                          color: SamaSagnsePalette.statusDanger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: SamaSagnsePalette.sandBorder, width: 1),
              ),
            ),
            child: NavigationBar(
              selectedIndex: 1,
              onDestinationSelected: (index) {
                ScaffoldMessenger.of(context).clearSnackBars();
                Navigator.of(context).pop();
                widget.store.setTab(index);
              },
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home_rounded),
                  label: 'Accueil',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.grid_view_outlined),
                  selectedIcon: Icon(Icons.grid_view_rounded),
                  label: 'Catalogue',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: cartCount > 0,
                    label: Text('$cartCount'),
                    child: const Icon(Icons.shopping_bag_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: cartCount > 0,
                    label: Text('$cartCount'),
                    child: const Icon(Icons.shopping_bag_rounded),
                  ),
                  label: 'Panier',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.local_shipping_outlined),
                  selectedIcon: Icon(Icons.local_shipping_rounded),
                  label: 'Commandes',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Écran plein écran de zoom texture haute précision avec pinch,
/// double-tap (2.5×) et boutons de contrôle (`-`, `1×`, `2×`, `3×`, `+`).
class TextureZoomScreen extends StatefulWidget {
  const TextureZoomScreen({
    super.key,
    required this.title,
    required this.imageSource,
  });

  final String title;
  final String imageSource;

  @override
  State<TextureZoomScreen> createState() => _TextureZoomScreenState();
}

class _TextureZoomScreenState extends State<TextureZoomScreen> {
  final TransformationController _controller = TransformationController();
  double _currentScale = 1.0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _setScale(double next) {
    final clamped = next.clamp(1.0, 5.0);
    setState(() {
      _currentScale = clamped;
      _controller.value = Matrix4.identity()..scale(clamped, clamped);
    });
  }

  void _handleDoubleTap() {
    if (_currentScale > 1.2) {
      _setScale(1.0);
    } else {
      _setScale(2.5);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SamaSagnsePalette.ebony,
      appBar: AppBar(
        backgroundColor: SamaSagnsePalette.ebony,
        foregroundColor: SamaSagnsePalette.pureWhite,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Zoom Texture & Trame',
              style: TextStyle(
                fontFamily: SamaSagnseTheme.serifFontFamily,
                fontSize: 16,
                color: SamaSagnsePalette.pureWhite,
              ),
            ),
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                color: SamaSagnsePalette.sandBorder,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: GestureDetector(
              onDoubleTap: _handleDoubleTap,
              child: InteractiveViewer(
                transformationController: _controller,
                minScale: 1.0,
                maxScale: 5.0,
                onInteractionEnd: (_) {
                  setState(() {
                    _currentScale = _controller.value.getMaxScaleOnAxis();
                  });
                },
                child: Center(
                  child: SamaFabricImage(
                    source: widget.imageSource,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              color: Colors.black.withValues(alpha: 0.45),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Pincez l’écran, double-tapez ou utilisez les niveaux • ${_currentScale.toStringAsFixed(1)}×',
                    style: const TextStyle(
                      color: SamaSagnsePalette.sandBorder,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _ZoomButton(
                        label: '−',
                        onTap: () => _setScale(_currentScale - 0.5),
                      ),
                      const SizedBox(width: 8),
                      for (final lvl in [1.0, 2.0, 3.0]) ...[
                        _ZoomButton(
                          label: '${lvl.toInt()}×',
                          active: (_currentScale - lvl).abs() < 0.25,
                          onTap: () => _setScale(lvl),
                        ),
                        const SizedBox(width: 8),
                      ],
                      _ZoomButton(
                        label: '+',
                        onTap: () => _setScale(_currentScale + 0.5),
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
}

class _ZoomButton extends StatelessWidget {
  const _ZoomButton({
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active
              ? SamaSagnsePalette.satinGold
              : SamaSagnsePalette.pureWhite.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active
                ? SamaSagnsePalette.satinGold
                : SamaSagnsePalette.sandBorder.withValues(alpha: 0.35),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active
                ? SamaSagnsePalette.ebony
                : SamaSagnsePalette.pureWhite,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _SamaVideoPlayer extends StatefulWidget {
  const _SamaVideoPlayer({super.key, required this.source});

  final String source;

  @override
  State<_SamaVideoPlayer> createState() => _SamaVideoPlayerState();
}

class _SamaVideoPlayerState extends State<_SamaVideoPlayer> {
  late VideoPlayerController _controller;
  bool _ready = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _controller = createPlatformVideoController(widget.source)
      ..setLooping(true)
      ..initialize().then((_) {
        if (!mounted) return;
        setState(() => _ready = true);
      }).catchError((_) {
        if (!mounted) return;
        setState(() => _hasError = true);
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError) {
      return Container(
        color: SamaSagnsePalette.ebony,
        child: const Center(
          child: Text(
            'Lecture vidéo indisponible sur cet appareil.',
            style: TextStyle(color: Colors.white, fontSize: 12),
          ),
        ),
      );
    }
    if (!_ready) {
      return Container(
        color: SamaSagnsePalette.ebony,
        child: const Center(
          child: CircularProgressIndicator(color: SamaSagnsePalette.satinGold),
        ),
      );
    }
    return Container(
      color: SamaSagnsePalette.ebony,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: _controller.value.aspectRatio == 0
                  ? 16 / 9
                  : _controller.value.aspectRatio,
              child: VideoPlayer(_controller),
            ),
          ),
          IconButton(
            iconSize: 56,
            onPressed: () {
              setState(() {
                if (_controller.value.isPlaying) {
                  _controller.pause();
                } else {
                  _controller.play();
                }
              });
            },
            icon: Icon(
              _controller.value.isPlaying
                  ? Icons.pause_circle_filled_rounded
                  : Icons.play_circle_filled_rounded,
              color: SamaSagnsePalette.satinGold.withValues(alpha: 0.92),
            ),
          ),
        ],
      ),
    );
  }
}
