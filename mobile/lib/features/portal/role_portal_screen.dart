import 'package:flutter/material.dart';
import '../../core/models/sama_models.dart';
import '../../core/services/sama_api_store.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/entrelacs_logo.dart';

class RolePortalScreen extends StatefulWidget {
  const RolePortalScreen({
    super.key,
    required this.store,
    this.initialRole,
    this.onAuthenticated,
  });

  final SamaAppStore store;
  final UserRole? initialRole;
  final void Function(BuildContext context)? onAuthenticated;

  @override
  State<RolePortalScreen> createState() => _RolePortalScreenState();
}

class _RolePortalScreenState extends State<RolePortalScreen> {
  UserRole? _selectedRole;
  bool _isRegister = false;
  bool _submitting = false;
  String? _error;
  String? _pendingActivationMessage;

  final _firstNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _specialIdCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.initialRole;
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _specialIdCtrl.dispose();
    super.dispose();
  }

  int get _navIndex {
    if (_selectedRole == null) return 0;
    switch (_selectedRole!) {
      case UserRole.client:
        return 1;
      case UserRole.courier:
        return 2;
      case UserRole.admin:
        return 3;
    }
  }

  void _selectNavTab(int index) {
    setState(() {
      _isRegister = false;
      _error = null;
      _pendingActivationMessage = null;
      if (index == 0) {
        _selectedRole = null;
      } else if (index == 1) {
        _selectedRole = UserRole.client;
      } else if (index == 2) {
        _selectedRole = UserRole.courier;
      } else {
        _selectedRole = UserRole.admin;
      }
    });
  }

  void _fillDemo(UserRole role) {
    setState(() {
      _isRegister = false;
      _error = null;
      _pendingActivationMessage = null;
      if (role == UserRole.client) {
        _phoneCtrl.text = '774501234';
        _passwordCtrl.text = 'client1234';
      } else if (role == UserRole.courier) {
        _phoneCtrl.text = '776128899';
        _passwordCtrl.text = 'livreur1234';
      } else {
        _specialIdCtrl.text = 'SAMA-ADMIN-2026';
        _phoneCtrl.text = '770000000';
        _passwordCtrl.text = 'admin1234';
      }
    });
  }

  Future<void> _submit() async {
    final role = _selectedRole;
    if (role == null) return;
    setState(() {
      _submitting = true;
      _error = null;
      _pendingActivationMessage = null;
    });

    try {
      if (_isRegister && role != UserRole.admin) {
        final pendingMsg = await widget.store.register(
          firstName: _firstNameCtrl.text,
          lastName: _lastNameCtrl.text,
          phone: _phoneCtrl.text,
          password: _passwordCtrl.text,
          email: _emailCtrl.text,
          role: role,
        );
        if (pendingMsg != null) {
          if (mounted) {
            setState(() {
              _pendingActivationMessage = pendingMsg;
              _isRegister = false;
            });
          }
          return;
        }
      } else {
        await widget.store.login(
          phone: _phoneCtrl.text,
          password: _passwordCtrl.text,
          role: role,
          specialAdminId: _specialIdCtrl.text,
        );
      }

      if (!mounted) return;
      if (widget.onAuthenticated != null) {
        widget.onAuthenticated!(context);
      } else if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          children: [
            Center(
              child: Image.asset(
                'assets/images/logo-sama-sagnse.png',
                height: 82,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const EntrelacsLogo(size: 64),
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Connectez-vous pour continuer',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: SamaSagnsePalette.taupeGrey,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 20),
            if (_pendingActivationMessage != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: SamaSagnsePalette.statusWarning.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
                  border: Border.all(
                    color: SamaSagnsePalette.statusWarning
                        .withValues(alpha: 0.5),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.hourglass_top_rounded,
                      color: SamaSagnsePalette.statusWarning,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _pendingActivationMessage!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_selectedRole == null) ...[
              _RoleCard(
                icon: Icons.shopping_bag_outlined,
                badge: 'ESPACE CLIENT',
                title: 'Je veux acheter',
                subtitle:
                    'Choisir vos tissus, le métrage, livraison OSM et suivi.',
                onTap: () => _selectNavTab(1),
              ),
              const SizedBox(height: 18),
              const Text(
                'Accès professionnels',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  color: SamaSagnsePalette.taupeGrey,
                ),
              ),
              const SizedBox(height: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        vertical: 11,
                        horizontal: 12,
                      ),
                    ),
                    onPressed: () => _selectNavTab(2),
                    icon: const Icon(
                      Icons.delivery_dining_outlined,
                      size: 16,
                      color: SamaSagnsePalette.satinGold,
                    ),
                    label: const Text(
                      'Je suis livreur',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        vertical: 11,
                        horizontal: 12,
                      ),
                    ),
                    onPressed: () => _selectNavTab(3),
                    icon: const Icon(
                      Icons.admin_panel_settings_outlined,
                      size: 16,
                      color: SamaSagnsePalette.ebony,
                    ),
                    label: const Text(
                      'Équipe Sama Sagnsé',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _selectNavTab(0),
                  icon: const Icon(Icons.arrow_back_rounded, size: 18),
                  label: const Text('Changer de profil'),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: SamaSagnsePalette.pureWhite,
                  borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
                  border: Border.all(color: SamaSagnsePalette.sandBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _selectedRole == UserRole.client
                          ? 'Je veux acheter'
                          : _selectedRole == UserRole.courier
                              ? 'Je suis livreur'
                              : 'Je travaille chez Sama Sagnsé',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 12),
                    if (_selectedRole != UserRole.admin) ...[
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(value: false, label: Text('Connexion')),
                          ButtonSegment(value: true, label: Text('Inscription')),
                        ],
                        selected: {_isRegister},
                        onSelectionChanged: (s) => setState(() {
                          _isRegister = s.first;
                          _error = null;
                          _pendingActivationMessage = null;
                        }),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_isRegister && _selectedRole == UserRole.courier) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: SamaSagnsePalette.pureLinen,
                          borderRadius: BorderRadius.circular(8),
                          border:
                              Border.all(color: SamaSagnsePalette.sandBorder),
                        ),
                        child: const Text(
                          'Votre compte livreur sera créé en attente d’activation par un administrateur Sama Sagnsé.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: SamaSagnsePalette.taupeGrey,
                          ),
                        ),
                      ),
                    ],
                    if (_selectedRole == UserRole.admin) ...[
                      TextField(
                        controller: _specialIdCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Identifiant spécial (ex: SAMA-ADMIN-2026)',
                          prefixIcon: Icon(Icons.key_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (_isRegister && _selectedRole != UserRole.admin) ...[
                      TextField(
                        controller: _firstNameCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Prénom *'),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _lastNameCtrl,
                        decoration: const InputDecoration(labelText: 'Nom *'),
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(
                      controller: _phoneCtrl,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Téléphone (identifiant) *',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                    if (_isRegister && _selectedRole != UserRole.admin) ...[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email (optionnel)',
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextField(
                      controller: _passwordCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Mot de passe *',
                        prefixIcon: Icon(Icons.lock_outline_rounded),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _error!,
                        style: const TextStyle(
                          color: SamaSagnsePalette.statusDanger,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _submitting ? null : _submit,
                      child: Text(
                        _submitting
                            ? 'Chargement...'
                            : _isRegister
                                ? 'Créer mon compte'
                                : 'Entrer dans mon espace',
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () => _fillDemo(_selectedRole!),
                      child: const Text('Pré-remplir le compte de démonstration'),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: SamaSagnsePalette.sandBorder, width: 1),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _navIndex,
          onDestinationSelected: _selectNavTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.apps_outlined),
              selectedIcon: Icon(Icons.apps_rounded),
              label: 'Portail',
            ),
            NavigationDestination(
              icon: Icon(Icons.shopping_bag_outlined),
              selectedIcon: Icon(Icons.shopping_bag_rounded),
              label: 'Acheter',
            ),
            NavigationDestination(
              icon: Icon(Icons.delivery_dining_outlined),
              selectedIcon: Icon(Icons.delivery_dining_rounded),
              label: 'Livreur',
            ),
            NavigationDestination(
              icon: Icon(Icons.admin_panel_settings_outlined),
              selectedIcon: Icon(Icons.admin_panel_settings_rounded),
              label: 'Sama Sagnsé',
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String badge;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const bg = SamaSagnsePalette.pureWhite;
    const fg = SamaSagnsePalette.ebony;
    const sub = SamaSagnsePalette.taupeGrey;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
          border: Border.all(
            color: SamaSagnsePalette.sandBorder,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SamaSagnsePalette.satinGold.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: SamaSagnsePalette.satinGold, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    badge,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: sub,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: SamaSagnseTheme.serifFontFamily,
                      fontSize: 19,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: sub)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: fg),
          ],
        ),
      ),
    );
  }
}
