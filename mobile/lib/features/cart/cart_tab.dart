import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/models/sama_models.dart';
import '../../core/services/sama_api_store.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/osm_tile_map.dart';

class CartTab extends StatefulWidget {
  const CartTab({super.key, required this.store});

  final SamaAppStore store;

  @override
  State<CartTab> createState() => _CartTabState();
}

class _CartTabState extends State<CartTab> {
  /// 0 = Panier & Livraison | 1 = Paiement
  int _step = 0;

  DeliveryMethod _deliveryMethod = DeliveryMethod.homeDelivery;
  SimulatedPaymentMethod _paymentMethod = SimulatedPaymentMethod.wave;
  DeliveryZone? _selectedZone;
  final _addressCtrl = TextEditingController();
  final _tailorNameCtrl = TextEditingController();
  final _tailorPhoneCtrl = TextEditingController();
  bool _addressManuallyEdited = false;
  final _cardNumCtrl = TextEditingController(text: '4532 •••• •••• 8910');
  final _cardExpCtrl = TextEditingController(text: '09/28');
  final _cardCvvCtrl = TextEditingController(text: '412');
  double _lat = 14.7065;
  double _lng = -17.4728;
  bool _submitting = false;
  String? _error;

  // Auth client inline à l'étape paiement (si visiteur invité)
  bool _authRegisterMode = false;
  final _authFirstNameCtrl = TextEditingController();
  final _authLastNameCtrl = TextEditingController();
  final _authPhoneCtrl = TextEditingController();
  final _authPasswordCtrl = TextEditingController();
  bool _authSubmitting = false;
  String? _authError;

  @override
  void dispose() {
    _addressCtrl.dispose();
    _tailorNameCtrl.dispose();
    _tailorPhoneCtrl.dispose();
    _cardNumCtrl.dispose();
    _cardExpCtrl.dispose();
    _cardCvvCtrl.dispose();
    _authFirstNameCtrl.dispose();
    _authLastNameCtrl.dispose();
    _authPhoneCtrl.dispose();
    _authPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitInlineClientAuth() async {
    setState(() {
      _authError = null;
      _authSubmitting = true;
    });
    try {
      if (_authRegisterMode) {
        if (_authFirstNameCtrl.text.trim().isEmpty ||
            _authLastNameCtrl.text.trim().isEmpty ||
            _authPhoneCtrl.text.trim().isEmpty ||
            _authPasswordCtrl.text.length < 4) {
          throw Exception(
            'Veuillez remplir prénom, nom, téléphone et mot de passe (min 4 car.).',
          );
        }
        await widget.store.register(
          firstName: _authFirstNameCtrl.text,
          lastName: _authLastNameCtrl.text,
          phone: _authPhoneCtrl.text,
          password: _authPasswordCtrl.text,
          role: UserRole.client,
          preserveTab: true,
        );
      } else {
        if (_authPhoneCtrl.text.trim().isEmpty ||
            _authPasswordCtrl.text.length < 4) {
          throw Exception('Veuillez saisir votre téléphone et mot de passe.');
        }
        await widget.store.login(
          phone: _authPhoneCtrl.text,
          password: _authPasswordCtrl.text,
          role: UserRole.client,
          preserveTab: true,
        );
      }
      if (!mounted) return;
      setState(() {
        _authError = null;
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _authError = e.toString().replaceFirst('Exception: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _authSubmitting = false);
    }
  }

  void _goToPaymentStep() {
    setState(() => _error = null);
    if (_deliveryMethod == DeliveryMethod.homeDelivery &&
        _addressCtrl.text.trim().length < 4) {
      setState(
        () => _error =
            'Veuillez indiquer votre adresse de livraison (ou choisir un point sur la carte).',
      );
      return;
    }
    if (_deliveryMethod == DeliveryMethod.tailorDelivery) {
      if (_tailorNameCtrl.text.trim().length < 2) {
        setState(
          () => _error = "Veuillez indiquer le nom de l'atelier du tailleur.",
        );
        return;
      }
      if (_addressCtrl.text.trim().length < 4) {
        setState(
          () => _error = "Veuillez indiquer l'adresse de l'atelier du tailleur.",
        );
        return;
      }
      if (_tailorPhoneCtrl.text.trim().length < 8) {
        setState(
          () => _error = 'Veuillez indiquer le numéro de téléphone du tailleur.',
        );
        return;
      }
    }
    setState(() => _step = 1);
  }

  void _onAddressResolvedFromMap(String resolved) {
    if (!mounted) return;
    if (!_addressManuallyEdited || _addressCtrl.text.trim().isEmpty) {
      setState(() {
        _addressCtrl.text = resolved;
      });
    }
  }

  DeliveryZone? _zoneForCoords(double lat, double lng) {
    final zones = widget.store.deliveryZones;
    if (zones.isEmpty) return null;
    final km = SamaAppStore.distanceKm(kStoreLat, kStoreLng, lat, lng);
    String targetSlug;
    if (km <= 11.0) {
      targetSlug = 'dakar-centre';
    } else if (km <= 20.0) {
      targetSlug = 'dakar-banlieue';
    } else if (km <= 38.0) {
      targetSlug = 'rufisque-diamniadio';
    } else if (km <= 95.0) {
      targetSlug = 'thies-petite-cote';
    } else {
      targetSlug = 'autres-regions-senegal';
    }
    for (final z in zones) {
      if (z.slug == targetSlug ||
          (targetSlug == 'dakar-centre' && z.name.contains('Centre')) ||
          (targetSlug == 'dakar-banlieue' && z.name.contains('Banlieue')) ||
          (targetSlug == 'rufisque-diamniadio' && z.name.contains('Rufisque')) ||
          (targetSlug == 'thies-petite-cote' && z.name.contains('Thiès'))) {
        return z;
      }
    }
    return zones.last;
  }

  ({double lat, double lng, String label}) _coordsForZone(DeliveryZone z) {
    if (z.slug == 'dakar-banlieue' || z.name.contains('Banlieue')) {
      return (lat: 14.7603, lng: -17.4100, label: 'Pikine / Parcelles, Dakar');
    }
    if (z.slug == 'rufisque-diamniadio' || z.name.contains('Rufisque')) {
      return (lat: 14.7167, lng: -17.2667, label: 'Rufisque, Sénégal');
    }
    if (z.slug == 'thies-petite-cote' || z.name.contains('Thiès')) {
      return (lat: 14.7910, lng: -16.9359, label: 'Thiès, Sénégal');
    }
    if (z.slug == 'autres-regions-senegal' || z.name.contains('Autres')) {
      return (lat: 14.1500, lng: -16.0700, label: 'Régions du Sénégal');
    }
    return (lat: 14.7065, lng: -17.4728, label: 'Dakar Centre & Plateau');
  }

  Future<void> _submitOrder() async {
    setState(() => _error = null);
    if (widget.store.currentUser == null) {
      setState(
        () => _error =
            'Veuillez vous identifier avec votre numéro de téléphone avant de payer.',
      );
      return;
    }
    if (_deliveryMethod == DeliveryMethod.homeDelivery &&
        _addressCtrl.text.trim().length < 4) {
      setState(() {
        _step = 0;
        _error = 'Veuillez saisir votre adresse de livraison.';
      });
      return;
    }
    if (_deliveryMethod == DeliveryMethod.tailorDelivery &&
        (_tailorNameCtrl.text.trim().isEmpty ||
            _addressCtrl.text.trim().length < 4 ||
            _tailorPhoneCtrl.text.trim().length < 8)) {
      setState(() {
        _step = 0;
        _error =
            "Veuillez renseigner le nom, l'adresse et le téléphone du tailleur.";
      });
      return;
    }

    final zone = _selectedZone ??
        (widget.store.deliveryZones.isNotEmpty
            ? widget.store.deliveryZones.first
            : null);

    setState(() => _submitting = true);
    try {
      await widget.store.placeOrder(
        deliveryMethod: _deliveryMethod,
        zone: zone,
        address: _deliveryMethod == DeliveryMethod.pickup
            ? kStoreAddress
            : _addressCtrl.text.trim(),
        lat: _deliveryMethod == DeliveryMethod.tailorDelivery
            ? null
            : (_deliveryMethod == DeliveryMethod.pickup ? kStoreLat : _lat),
        lng: _deliveryMethod == DeliveryMethod.tailorDelivery
            ? null
            : (_deliveryMethod == DeliveryMethod.pickup ? kStoreLng : _lng),
        tailorWorkshopName: _deliveryMethod == DeliveryMethod.tailorDelivery
            ? _tailorNameCtrl.text.trim()
            : null,
        tailorPhone: _deliveryMethod == DeliveryMethod.tailorDelivery
            ? _tailorPhoneCtrl.text.trim()
            : null,
        paymentMethod: _paymentMethod,
      );
      if (!mounted) return;
      setState(() => _step = 0);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          duration: Duration(seconds: 3),
          backgroundColor: SamaSagnsePalette.statusSuccess,
          content: Text('Commande validée avec succès !'),
        ),
      );
      widget.store.setTab(3);
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openMobileMoneyModal(int total) async {
    final isWave = _paymentMethod == SimulatedPaymentMethod.wave;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: SamaSagnsePalette.pureWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isWave ? const Color(0xFF1DC4FF) : const Color(0xFFFF6600),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                isWave
                    ? 'Wave Sénégal (Simulation)'
                    : 'Max It — Orange Money (Simulation)',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isWave ? const Color(0xFF0A2540) : Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Sama Sagnsé',
              style: Theme.of(ctx).textTheme.headlineSmall,
            ),
            const SizedBox(height: 6),
            Text(
              formatFcfa(total),
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: SamaSagnsePalette.statusSuccess,
                ),
                onPressed: () async {
                  Navigator.of(ctx).pop();
                  await _submitOrder();
                },
                icon: const Icon(Icons.verified_outlined),
                label: Text('Confirmer le paiement ${isWave ? "Wave" : "Max It"}'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = widget.store.cart;
    if (cart.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.shopping_bag_outlined,
              size: 46,
              color: SamaSagnsePalette.satinGold,
            ),
            const SizedBox(height: 10),
            Text(
              'Votre panier est vide',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => widget.store.setTab(1),
              child: const Text('Parcourir les tissus'),
            ),
          ],
        ),
      );
    }

    final zone = _selectedZone ??
        (widget.store.deliveryZones.isNotEmpty
            ? widget.store.deliveryZones.first
            : null);
    final subtotal = widget.store.cartSubtotalFcfa;
    final fee =
        _deliveryMethod == DeliveryMethod.pickup ? 0 : (zone?.feeFcfa ?? 1500);
    final total = subtotal + fee;
    final isMobileMoney = _paymentMethod == SimulatedPaymentMethod.wave ||
        _paymentMethod == SimulatedPaymentMethod.maxit;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Indicateur d'étapes (2 étapes claires)
        Row(
          children: [
            Expanded(
              child: _StepIndicator(
                number: '1',
                label: 'Livraison',
                active: _step == 0,
                done: _step > 0,
              ),
            ),
            Container(
              width: 22,
              height: 1.5,
              color: _step > 0
                  ? SamaSagnsePalette.statusSuccess
                  : SamaSagnsePalette.sandBorder,
            ),
            Expanded(
              child: _StepIndicator(
                number: '2',
                label: 'Paiement',
                active: _step == 1,
                done: false,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (_step == 0) ...[
          // ÉTAPE 1 : Articles + Livraison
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
                  'Vos tissus (${cart.length})',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                for (final item in cart)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      item.product.name,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      '${formatQuantity(item.quantity)} ${item.product.unitLabel} — ${formatFcfa(item.lineTotalFcfa)}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: SamaSagnsePalette.statusDanger,
                      ),
                      onPressed: () =>
                          widget.store.removeFromCart(item.product.id),
                    ),
                  ),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Sous-total tissus',
                      style: TextStyle(fontSize: 13),
                    ),
                    Text(
                      formatFcfa(subtotal),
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
                  'Méthode de livraison',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 10),
                SegmentedButton<DeliveryMethod>(
                  segments: const [
                    ButtonSegment(
                      value: DeliveryMethod.pickup,
                      label: Text('Récupérer', style: TextStyle(fontSize: 12)),
                      icon: Icon(Icons.storefront_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: DeliveryMethod.homeDelivery,
                      label: Text('Livraison', style: TextStyle(fontSize: 12)),
                      icon: Icon(Icons.location_on_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: DeliveryMethod.tailorDelivery,
                      label: Text('Tailleur', style: TextStyle(fontSize: 12)),
                      icon: Icon(Icons.content_cut_rounded, size: 16),
                    ),
                  ],
                  selected: {_deliveryMethod},
                  onSelectionChanged: (s) =>
                      setState(() => _deliveryMethod = s.first),
                ),
                const SizedBox(height: 12),
                if (_deliveryMethod == DeliveryMethod.pickup)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: SamaSagnsePalette.pureLinen,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: SamaSagnsePalette.sandBorder),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.storefront_outlined,
                          color: SamaSagnsePalette.satinGold,
                          size: 20,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Retrait gratuit : $kStoreAddress',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  )
                else if (_deliveryMethod == DeliveryMethod.tailorDelivery) ...[
                  if (widget.store.deliveryZones.isNotEmpty)
                    DropdownButtonFormField<DeliveryZone>(
                      initialValue: zone,
                      decoration: const InputDecoration(
                        labelText: "Zone tarifaire de l'atelier",
                      ),
                      items: widget.store.deliveryZones
                          .map(
                            (z) => DropdownMenuItem(
                              value: z,
                              child: Text(
                                '${z.name} (${formatFcfa(z.feeFcfa)})',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedZone = v);
                      },
                    ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: SamaSagnsePalette.pureLinen,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: SamaSagnsePalette.sandBorder),
                    ),
                    child: const Text(
                      "Livraison directe chez votre tailleur (champs texte uniquement, aucune localisation GPS requise).",
                      style: TextStyle(
                        fontSize: 11.5,
                        color: SamaSagnsePalette.taupeGrey,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _tailorNameCtrl,
                    decoration: const InputDecoration(
                      labelText: "Nom de l'atelier du tailleur *",
                      hintText: 'Ex: Atelier Couture Maître Modou',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _addressCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: "Adresse de l'atelier *",
                      hintText: 'Ex: Liberté 6 Extension, face pharmacie',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _tailorPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Numéro de téléphone du tailleur *',
                      hintText: 'Ex: 77 888 99 00',
                    ),
                  ),
                ] else ...[
                  if (widget.store.deliveryZones.isNotEmpty)
                    DropdownButtonFormField<DeliveryZone>(
                      initialValue: zone,
                      decoration: const InputDecoration(
                        labelText: 'Zone tarifaire (synchronisée avec la carte)',
                      ),
                      items: widget.store.deliveryZones
                          .map(
                            (z) => DropdownMenuItem(
                              value: z,
                              child: Text(
                                '${z.name} (${formatFcfa(z.feeFcfa)})',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v == null) return;
                        final coords = _coordsForZone(v);
                        setState(() {
                          _selectedZone = v;
                          _lat = coords.lat;
                          _lng = coords.lng;
                          if (!_addressManuallyEdited) {
                            _addressCtrl.text = coords.label;
                          }
                        });
                      },
                    ),
                  const SizedBox(height: 10),
                  const Text(
                    'Touchez la carte ou utilisez le GPS : la zone tarifaire et l’adresse se mettent à jour automatiquement.',
                    style: TextStyle(
                      fontSize: 11,
                      color: SamaSagnsePalette.taupeGrey,
                    ),
                  ),
                  const SizedBox(height: 6),
                  OsmTileMap(
                    lat: _lat,
                    lng: _lng,
                    markerLabel: 'Ma position',
                    showQuickLocations: true,
                    showGpsButton: true,
                    onTapLatLng: (la, ln) {
                      final matchedZone = _zoneForCoords(la, ln);
                      setState(() {
                        _lat = la;
                        _lng = ln;
                        _addressManuallyEdited = false;
                        if (matchedZone != null) {
                          _selectedZone = matchedZone;
                        }
                      });
                    },
                    onAddressResolved: _onAddressResolvedFromMap,
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _addressCtrl,
                    onChanged: (_) => _addressManuallyEdited = true,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Adresse / repère de livraison *',
                      hintText:
                          'Remplie depuis la carte ou saisie manuellement',
                    ),
                  ),
                ],
                const Divider(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Frais de livraison',
                        style: TextStyle(fontSize: 13)),
                    Text(
                      fee == 0 ? 'Gratuit' : formatFcfa(fee),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total à payer',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      formatFcfa(total),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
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
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _goToPaymentStep,
                    icon: const Icon(
                      Icons.arrow_forward_rounded,
                      color: SamaSagnsePalette.satinGold,
                    ),
                    label: const Text('Suivant : Passer au paiement'),
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          // ÉTAPE 2 : Paiement simulé
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() {
                _step = 0;
                _error = null;
              }),
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text('Modifier la livraison'),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: SamaSagnsePalette.pureLinen,
              borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
              border: Border.all(color: SamaSagnsePalette.sandBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _deliveryMethod == DeliveryMethod.pickup
                      ? 'Retrait en boutique (Gratuit)'
                      : _deliveryMethod == DeliveryMethod.tailorDelivery
                          ? 'Chez mon tailleur : ${_tailorNameCtrl.text.trim()} (${formatFcfa(fee)})'
                          : 'Livraison : ${zone?.name ?? "Dakar"} (${formatFcfa(fee)})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _deliveryMethod == DeliveryMethod.pickup
                      ? kStoreAddress
                      : _deliveryMethod == DeliveryMethod.tailorDelivery
                          ? '${_addressCtrl.text.trim()} • Tél. tailleur : ${_tailorPhoneCtrl.text.trim()}'
                          : _addressCtrl.text.trim(),
                  style: const TextStyle(
                    fontSize: 12,
                    color: SamaSagnsePalette.taupeGrey,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (widget.store.currentUser == null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: SamaSagnsePalette.pureWhite,
                borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
                border: Border.all(
                  color: SamaSagnsePalette.satinGold.withValues(alpha: 0.65),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Identification client avant paiement',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Saisissez votre numéro de téléphone pour finaliser la commande et suivre sa livraison sans perdre votre panier.',
                    style: TextStyle(
                      fontSize: 12,
                      color: SamaSagnsePalette.taupeGrey,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Se connecter'),
                          selected: !_authRegisterMode,
                          onSelected: (_) => setState(() {
                            _authRegisterMode = false;
                            _authError = null;
                          }),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Nouveau client'),
                          selected: _authRegisterMode,
                          onSelected: (_) => setState(() {
                            _authRegisterMode = true;
                            _authError = null;
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_authRegisterMode) ...[
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _authFirstNameCtrl,
                            decoration:
                                const InputDecoration(labelText: 'Prénom *'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _authLastNameCtrl,
                            decoration:
                                const InputDecoration(labelText: 'Nom *'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: _authPhoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Numéro de téléphone *',
                      hintText: 'Ex: 77 450 12 34',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _authPasswordCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Mot de passe *',
                    ),
                  ),
                  if (_authError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _authError!,
                      style: const TextStyle(
                        color: SamaSagnsePalette.statusDanger,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (!_authRegisterMode)
                        TextButton(
                          onPressed: () {
                            _authPhoneCtrl.text = '774501234';
                            _authPasswordCtrl.text = 'client1234';
                          },
                          child: const Text('Pré-remplir démo'),
                        ),
                      const Spacer(),
                      ElevatedButton.icon(
                        onPressed:
                            _authSubmitting ? null : _submitInlineClientAuth,
                        icon: const Icon(
                          Icons.lock_open_rounded,
                          size: 16,
                          color: SamaSagnsePalette.satinGold,
                        ),
                        label: Text(
                          _authSubmitting
                              ? 'Vérification...'
                              : (_authRegisterMode
                                  ? 'Créer & payer'
                                  : 'Continuer vers paiement'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else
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
                  'Choisissez votre moyen de paiement',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'Montant total : ${formatFcfa(total)} (simulation locale sans PayDunya)',
                  style: const TextStyle(
                    fontSize: 12,
                    color: SamaSagnsePalette.taupeGrey,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Wave'),
                      selected: _paymentMethod == SimulatedPaymentMethod.wave,
                      onSelected: (_) => setState(
                        () => _paymentMethod = SimulatedPaymentMethod.wave,
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('Max It (OM)'),
                      selected: _paymentMethod == SimulatedPaymentMethod.maxit,
                      onSelected: (_) => setState(
                        () => _paymentMethod = SimulatedPaymentMethod.maxit,
                      ),
                    ),
                  ],
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: SamaSagnsePalette.ebony,
                  title: const Text(
                    'Payer par carte bancaire',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  value: _paymentMethod == SimulatedPaymentMethod.card,
                  onChanged: (checked) => setState(
                    () => _paymentMethod = checked == true
                        ? SimulatedPaymentMethod.card
                        : SimulatedPaymentMethod.wave,
                  ),
                ),
                if (isMobileMoney) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: SamaSagnsePalette.pureLinen,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: SamaSagnsePalette.sandBorder),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'Scannez ce QR Code avec ${_paymentMethod == SimulatedPaymentMethod.wave ? "Wave" : "Max It"}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          width: 124,
                          height: 124,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border:
                                Border.all(color: SamaSagnsePalette.sandBorder),
                          ),
                          child: CustomPaint(
                            painter: _SimulatedQrPainter(
                              seed: 'SS-${_paymentMethod.apiValue}-$total',
                              color: _paymentMethod == SimulatedPaymentMethod.wave
                                  ? const Color(0xFF0B4F6C)
                                  : SamaSagnsePalette.ebony,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _submitting
                                ? null
                                : () => _openMobileMoneyModal(total),
                            icon:
                                const Icon(Icons.open_in_new_rounded, size: 17),
                            label: Text(
                              'Ouvrir ${_paymentMethod == SimulatedPaymentMethod.wave ? "Wave" : "Max It"}',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  TextField(
                    controller: _cardNumCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Numéro de carte (simulation)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _cardExpCtrl,
                          decoration: const InputDecoration(labelText: 'Exp.'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _cardCvvCtrl,
                          decoration: const InputDecoration(labelText: 'CVV'),
                        ),
                      ),
                    ],
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: SamaSagnsePalette.statusDanger,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _submitting ? null : _submitOrder,
                    icon: const Icon(
                      Icons.check_circle_outline,
                      color: SamaSagnsePalette.satinGold,
                    ),
                    label: Text(
                      _submitting
                          ? 'Validation...'
                          : 'Valider le paiement (${formatFcfa(total)})',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({
    required this.number,
    required this.label,
    required this.active,
    required this.done,
  });

  final String number;
  final String label;
  final bool active;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final bg = done
        ? SamaSagnsePalette.statusSuccess
        : active
            ? SamaSagnsePalette.ebony
            : SamaSagnsePalette.pureWhite;
    final fg = (done || active)
        ? SamaSagnsePalette.pureWhite
        : SamaSagnsePalette.taupeGrey;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: done
              ? SamaSagnsePalette.statusSuccess
              : active
                  ? SamaSagnsePalette.ebony
                  : SamaSagnsePalette.sandBorder,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          done
              ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
              : Text(
                  '$number.',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    color: active ? SamaSagnsePalette.satinGold : fg,
                  ),
                ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _SimulatedQrPainter extends CustomPainter {
  _SimulatedQrPainter({required this.seed, required this.color});

  final String seed;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const grid = 21;
    final cell = size.width / grid;
    final paint = Paint()..color = color;
    int hash = 0;
    for (int i = 0; i < seed.length; i++) {
      hash = (hash * 31 + seed.codeUnitAt(i)) & 0xFFFFFF;
    }

    bool inFinder(int r, int c) {
      bool box(int br, int bc) => r >= br && r < br + 7 && c >= bc && c < bc + 7;
      return box(0, 0) || box(0, grid - 7) || box(grid - 7, 0);
    }

    for (int r = 0; r < grid; r++) {
      for (int c = 0; c < grid; c++) {
        bool draw = false;
        if (inFinder(r, c)) {
          final lr = r >= grid - 7 ? r - (grid - 7) : r;
          final lc = c >= grid - 7 ? c - (grid - 7) : c;
          final border = lr == 0 || lr == 6 || lc == 0 || lc == 6;
          final center = lr >= 2 && lr <= 4 && lc >= 2 && lc <= 4;
          draw = border || center;
        } else {
          draw = math.sin(hash + r * 17.3 + c * 31.7).abs() > 0.48;
        }
        if (draw) {
          canvas.drawRect(
            Rect.fromLTWH(c * cell, r * cell, cell * 0.9, cell * 0.9),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SimulatedQrPainter old) =>
      old.seed != seed || old.color != color;
}
