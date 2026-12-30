import 'package:flutter/material.dart';
import '../../core/services/sama_api_store.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/entrelacs_logo.dart';
import '../catalog/product_detail_screen.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.store});

  final SamaAppStore store;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final featured = store.products.take(4).toList();

    return RefreshIndicator(
      color: SamaSagnsePalette.satinGold,
      onRefresh: store.refreshCatalog,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Carte Hero éditoriale Sama Sagnsé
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
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: SamaSagnsePalette.satinGold.withOpacity(0.16),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'MAISON DE TISSUS • SÉNÉGAL',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: SamaSagnsePalette.ebony,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'L’élégance du Sagnsé commence par la noblesse de l’étoffe.',
                  style: textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Bazins Riches, Soies, Wax Prestige et Guipures livrés à Dakar en 24h et dans toutes les régions.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => store.setTab(1, categorySlug: ''),
                  icon: const Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: SamaSagnsePalette.satinGold,
                  ),
                  label: const Text('Explorer le catalogue'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // Familles de tissus
          Text('Collections', style: textTheme.headlineSmall),
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: store.categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final cat = store.categories[index];
                return ActionChip(
                  backgroundColor: SamaSagnsePalette.pureWhite,
                  side: const BorderSide(color: SamaSagnsePalette.sandBorder),
                  label: Text(
                    cat.name,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: SamaSagnsePalette.ebony,
                    ),
                  ),
                  onPressed: () => store.setTab(1, categorySlug: cat.slug),
                );
              },
            ),
          ),

          const SizedBox(height: 24),

          // Grille Étoffes à la une
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Étoffes à la une', style: textTheme.headlineSmall),
              TextButton(
                onPressed: () => store.setTab(1, categorySlug: ''),
                child: const Text(
                  'Tout voir',
                  style: TextStyle(
                    color: SamaSagnsePalette.terracotta,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: featured.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: 310,
            ),
            itemBuilder: (context, index) {
              final product = featured[index];
              return FabricProductCard(
                product: product,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ProductDetailScreen(
                        product: product,
                        store: store,
                      ),
                    ),
                  );
                },
              );
            },
          ),

          const SizedBox(height: 28),

          // Teaser statique "Fonctionnalités à venir" (strictement informatif - Hors périmètre tailleur)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: SamaSagnsePalette.ebony,
              borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
              border: Border.all(
                color: SamaSagnsePalette.satinGold.withOpacity(0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: SamaSagnsePalette.terracotta,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'FONCTIONNALITÉS À VENIR — PHASE 2',
                    style: TextStyle(
                      color: SamaSagnsePalette.pureWhite,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Bientôt : du tissu à votre tenue cousue, sans vous déplacer.',
                  style: TextStyle(
                    fontFamily: SamaSagnseTheme.serifFontFamily,
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    color: SamaSagnsePalette.pureWhite,
                  ),
                ),
                const SizedBox(height: 12),
                const _TeaserRow(
                  icon: Icons.content_cut_outlined,
                  title: '1. Envoi direct chez votre tailleur',
                  subtitle: 'Transmission directe de votre coupon après achat.',
                ),
                const SizedBox(height: 10),
                const _TeaserRow(
                  icon: Icons.auto_awesome_outlined,
                  title: '2. Suivi de confection en temps réel',
                  subtitle: 'Avancement coupe, broderie et finitions sur mobile.',
                ),
                const SizedBox(height: 10),
                const _TeaserRow(
                  icon: Icons.local_shipping_outlined,
                  title: '3. Livraison du vêtement fini à domicile',
                  subtitle: 'Partout à Dakar et dans les régions du Sénégal.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TeaserRow extends StatelessWidget {
  const _TeaserRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: SamaSagnsePalette.satinGold.withOpacity(0.18),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 17, color: SamaSagnsePalette.satinGold),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: SamaSagnsePalette.pureWhite,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  color: SamaSagnsePalette.sandBorder.withOpacity(0.8),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
