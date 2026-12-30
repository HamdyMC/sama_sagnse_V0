import 'package:flutter/material.dart';

import 'core/models/sama_models.dart';
import 'core/services/sama_api_store.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/entrelacs_logo.dart';
import 'features/admin/admin_dashboard_screen.dart';
import 'features/cart/cart_tab.dart';
import 'features/catalog/catalog_tab.dart';
import 'features/courier/courier_dashboard_screen.dart';
import 'features/home/home_tab.dart';
import 'features/orders/orders_tab.dart';
import 'features/portal/role_portal_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SamaSagnseMobileApp());
}

class SamaSagnseMobileApp extends StatefulWidget {
  const SamaSagnseMobileApp({super.key});

  @override
  State<SamaSagnseMobileApp> createState() => _SamaSagnseMobileAppState();
}

class _SamaSagnseMobileAppState extends State<SamaSagnseMobileApp> {
  final SamaAppStore _store = SamaAppStore();

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sama Sagnsé',
      debugShowCheckedModeBanner: false,
      theme: SamaSagnseTheme.lightTheme,
      home: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          final user = _store.currentUser;
          if (user != null && user.role == UserRole.courier) {
            return CourierDashboardScreen(store: _store);
          }
          if (user != null && user.role == UserRole.admin) {
            return AdminDashboardScreen(store: _store);
          }
          // Visiteurs non connectés ET clients naviguent librement dans le catalogue.
          return MainNavigationShell(store: _store);
        },
      ),
    );
  }
}

/// Coque principale Boutique Material 3 avec Bottom Navigation à 4 onglets :
/// 1. Accueil | 2. Catalogue | 3. Panier | 4. Commandes
class MainNavigationShell extends StatelessWidget {
  const MainNavigationShell({super.key, required this.store});

  final SamaAppStore store;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeTab(store: store),
      CatalogTab(store: store),
      CartTab(store: store),
      OrdersTab(store: store),
    ];

    final cartCount = store.cart.length;
    final isLoggedIn = store.currentUser != null;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            EntrelacsLogo(size: 30),
            SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'SAMA SAGNSÉ',
                  style: TextStyle(
                    fontFamily: SamaSagnseTheme.serifFontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: SamaSagnsePalette.ebony,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (!isLoggedIn)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  backgroundColor: SamaSagnsePalette.ebony,
                  foregroundColor: SamaSagnsePalette.pureWhite,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => RolePortalScreen(store: store),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.login_rounded,
                  size: 16,
                  color: SamaSagnsePalette.satinGold,
                ),
                label: const Text(
                  'Connexion',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            )
          else
            IconButton(
              tooltip: 'Déconnexion',
              onPressed: store.logout,
              icon: const Icon(Icons.logout_rounded, size: 20),
            ),
        ],
      ),
      body: IndexedStack(index: store.currentTabIndex, children: pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: SamaSagnsePalette.sandBorder, width: 1),
          ),
        ),
        child: NavigationBar(
          selectedIndex: store.currentTabIndex,
          onDestinationSelected: (index) {
            ScaffoldMessenger.of(context).clearSnackBars();
            store.setTab(index);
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
  }
}
