import 'package:flutter/material.dart';
import '../../core/services/sama_api_store.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/entrelacs_logo.dart';
import 'product_detail_screen.dart';

class CatalogTab extends StatefulWidget {
  const CatalogTab({super.key, required this.store});

  final SamaAppStore store;

  @override
  State<CatalogTab> createState() => _CatalogTabState();
}

class _CatalogTabState extends State<CatalogTab> {
  String _search = '';
  bool _inStockOnly = false;

  @override
  Widget build(BuildContext context) {
    final items = widget.store.filteredProducts(
      search: _search,
      inStockOnly: _inStockOnly,
    );

    return Column(
      children: [
        Container(
          color: SamaSagnsePalette.pureWhite,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            children: [
              TextField(
                onChanged: (v) => setState(() => _search = v),
                decoration: const InputDecoration(
                  hintText: 'Rechercher tissu, matière ou couleur (Or, Prune...)',
                  prefixIcon: Icon(Icons.search_rounded, size: 20),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _CategoryPill(
                      label: 'Tous',
                      selected: widget.store.selectedCategorySlug.isEmpty,
                      onTap: () => widget.store.setCategoryFilter(''),
                    ),
                    ...widget.store.categories.map(
                      (c) => Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: _CategoryPill(
                          label: c.name,
                          selected: widget.store.selectedCategorySlug == c.slug,
                          onTap: () => widget.store.setCategoryFilter(c.slug),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              if (widget.store.availableColors.isNotEmpty) ...[
                SizedBox(
                  height: 32,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _CategoryPill(
                        label: 'Toutes couleurs',
                        selected: widget.store.selectedColorFilter.isEmpty,
                        onTap: () => widget.store.setColorFilter(''),
                      ),
                      ...widget.store.availableColors.map(
                        (col) => Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: _CategoryPill(
                            label: col,
                            selected: widget.store.selectedColorFilter == col,
                            onTap: () => widget.store.setColorFilter(col),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${items.length} tissu(s)',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  Row(
                    children: [
                      const Text(
                        'En stock uniquement',
                        style: TextStyle(fontSize: 12),
                      ),
                      Switch(
                        value: _inStockOnly,
                        activeColor: SamaSagnsePalette.ebony,
                        onChanged: (val) => setState(() => _inStockOnly = val),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Text(
                    'Aucun tissu trouvé pour ces filtres.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: items.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 310,
                  ),
                  itemBuilder: (context, index) {
                    final product = items[index];
                    return FabricProductCard(
                      product: product,
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ProductDetailScreen(
                              product: product,
                              store: widget.store,
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? SamaSagnsePalette.ebony
              : SamaSagnsePalette.pureLinen,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected
                ? SamaSagnsePalette.ebony
                : SamaSagnsePalette.sandBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: selected
                ? SamaSagnsePalette.pureWhite
                : SamaSagnsePalette.taupeGrey,
          ),
        ),
      ),
    );
  }
}
