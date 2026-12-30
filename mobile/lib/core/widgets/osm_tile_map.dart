import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../models/sama_models.dart';
import '../theme/app_theme.dart';

/// Carte OpenStreetMap interactive (`flutter_map` + `latlong2`) avec :
/// - Sélection d'un point au toucher + géocodage inverse Nominatim (adresse FR)
/// - Bouton « Me situer (GPS) » via `geolocator`
/// - Calcul d'itinéraire routier réel via OSRM (repli ligne droite hors-ligne)
class OsmTileMap extends StatefulWidget {
  const OsmTileMap({
    super.key,
    required this.lat,
    required this.lng,
    this.zoom = 13.5,
    this.height = 220,
    this.markerLabel = 'Client',
    this.onTapLatLng,
    this.onAddressResolved,
    this.showQuickLocations = false,
    this.showGpsButton = false,
    this.showRoute = false,
    this.routeOriginLat,
    this.routeOriginLng,
    this.routeOriginLabel = 'Ma position',
  });

  final double lat;
  final double lng;
  final double zoom;
  final double? height;
  final String markerLabel;
  final void Function(double lat, double lng)? onTapLatLng;
  final void Function(String address)? onAddressResolved;
  final bool showQuickLocations;
  final bool showGpsButton;
  final bool showRoute;
  final double? routeOriginLat;
  final double? routeOriginLng;
  final String routeOriginLabel;

  @override
  State<OsmTileMap> createState() => _OsmTileMapState();
}

class _OsmTileMapState extends State<OsmTileMap> {
  static const _dakarSpots = <({String name, double lat, double lng})>[
    (name: 'Plateau', lat: 14.6716, lng: -17.4381),
    (name: 'Mermoz', lat: 14.7065, lng: -17.4728),
    (name: 'Almadies', lat: 14.7456, lng: -17.5142),
    (name: 'Parcelles', lat: 14.7603, lng: -17.4418),
    (name: 'Rufisque', lat: 14.7167, lng: -17.2667),
  ];

  final MapController _mapController = MapController();

  double? _courierLat;
  double? _courierLng;
  bool _locating = false;
  bool _loadingAddress = false;
  bool _loadingRoute = false;
  String? _statusMessage;

  List<LatLng> _routePoints = [];
  double? _routeDistanceKm;
  int? _routeDurationMin;
  bool _routeIsFallback = false;

  @override
  void initState() {
    super.initState();
    if (widget.routeOriginLat != null && widget.routeOriginLng != null) {
      _courierLat = widget.routeOriginLat;
      _courierLng = widget.routeOriginLng;
    }
    if (widget.showRoute) {
      _courierLat ??= kStoreLat;
      _courierLng ??= kStoreLng;
      WidgetsBinding.instance.addPostFrameCallback((_) => _fetchOsrmRoute());
    }
  }

  @override
  void didUpdateWidget(covariant OsmTileMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final coordsChanged =
        oldWidget.lat != widget.lat || oldWidget.lng != widget.lng;
    if (coordsChanged) {
      try {
        _mapController.move(LatLng(widget.lat, widget.lng), widget.zoom);
      } catch (_) {}
      if (widget.showRoute) {
        _fetchOsrmRoute();
      }
    }
  }

  double _haversineKm(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLng = (lng2 - lng1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  /// Calcule le cap (0° = Nord, 90° = Est, 180° = Sud, 270° = Ouest)
  /// pour orienter l'icône moto dans le sens de la route.
  double _computeBearingDeg(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    final phi1 = lat1 * math.pi / 180.0;
    final phi2 = lat2 * math.pi / 180.0;
    final dLon = (lng2 - lng1) * math.pi / 180.0;
    final y = math.sin(dLon) * math.cos(phi2);
    final x = math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(dLon);
    final brng = math.atan2(y, x) * 180.0 / math.pi;
    return (brng + 360.0) % 360.0;
  }

  Future<void> _reverseGeocode(double lat, double lng) async {
    if (widget.onAddressResolved == null) return;
    setState(() => _loadingAddress = true);
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=json&lat=$lat&lon=$lng&accept-language=fr',
      );
      final res = await http.get(uri, headers: const {
        'User-Agent': 'SamaSagnseMobile/1.0 (https://samasagnse.sn)',
      }).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final data = jsonDecode(utf8.decode(res.bodyBytes));
        if (data is Map<String, dynamic>) {
          final display = data['display_name']?.toString().trim();
          if (display != null && display.isNotEmpty) {
            final parts = display.split(',').map((s) => s.trim()).toList();
            final concise = parts.take(4).join(', ');
            widget.onAddressResolved!(concise);
            return;
          }
        }
      }
    } catch (_) {
      // Fallback below when offline
    } finally {
      if (mounted) setState(() => _loadingAddress = false);
    }
    widget.onAddressResolved!(
      'Position GPS (${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)})',
    );
  }

  Future<void> _handleSelectPoint(double lat, double lng) async {
    final roundedLat = double.parse(lat.toStringAsFixed(6));
    final roundedLng = double.parse(lng.toStringAsFixed(6));
    widget.onTapLatLng?.call(roundedLat, roundedLng);
    try {
      _mapController.move(LatLng(roundedLat, roundedLng), widget.zoom);
    } catch (_) {}
    await _reverseGeocode(roundedLat, roundedLng);
  }

  Future<void> _locateSelf({required bool updateTarget}) async {
    setState(() {
      _locating = true;
      _statusMessage = null;
    });
    double lat = kStoreLat;
    double lng = kStoreLng;
    bool usedFallback = false;

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        usedFallback = true;
        _statusMessage =
            'GPS désactivé : position par défaut (Dakar Plateau) utilisée.';
      } else {
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          usedFallback = true;
          _statusMessage =
              'Permission GPS refusée : position par défaut (Dakar Plateau).';
        } else {
          final pos = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.medium,
              timeLimit: Duration(seconds: 7),
            ),
          );
          lat = pos.latitude;
          lng = pos.longitude;
        }
      }
    } catch (_) {
      usedFallback = true;
      _statusMessage =
          'Signal GPS indisponible : position par défaut (Dakar Plateau).';
    }

    if (!mounted) return;
    setState(() => _locating = false);

    if (updateTarget && widget.onTapLatLng != null) {
      await _handleSelectPoint(lat, lng);
    } else {
      setState(() {
        _courierLat = lat;
        _courierLng = lng;
        if (!usedFallback) {
          _statusMessage = 'Position GPS détectée avec succès.';
        }
      });
      await _fetchOsrmRoute();
    }
  }

  Future<void> _fetchOsrmRoute() async {
    final fromLat = _courierLat ?? widget.routeOriginLat ?? kStoreLat;
    final fromLng = _courierLng ?? widget.routeOriginLng ?? kStoreLng;
    final toLat = widget.lat;
    final toLng = widget.lng;

    setState(() => _loadingRoute = true);
    try {
      final uri = Uri.parse(
        'https://router.project-osrm.org/route/v1/driving/'
        '$fromLng,$fromLat;$toLng,$toLat?overview=full&geometries=geojson',
      );
      final res = await http.get(uri, headers: const {
        'User-Agent': 'SamaSagnseMobile/1.0 (https://samasagnse.sn)',
      }).timeout(const Duration(seconds: 8));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final routes = data['routes'] as List<dynamic>?;
        if (routes != null && routes.isNotEmpty) {
          final first = routes.first as Map<String, dynamic>;
          final geom = first['geometry'] as Map<String, dynamic>;
          final coords = geom['coordinates'] as List<dynamic>;
          final pts = coords
              .map(
                (c) => LatLng(
                  (c[1] as num).toDouble(),
                  (c[0] as num).toDouble(),
                ),
              )
              .toList();
          final distKm = ((first['distance'] as num).toDouble()) / 1000.0;
          final durMin =
              (((first['duration'] as num).toDouble()) / 60.0).ceil();

          if (!mounted) return;
          setState(() {
            _routePoints = pts;
            _routeDistanceKm = distKm;
            _routeDurationMin = durMin;
            _routeIsFallback = false;
            _loadingRoute = false;
          });
          _fitRouteBounds(pts);
          return;
        }
      }
    } catch (_) {
      // Offline fallback below
    }

    final straightKm = _haversineKm(fromLat, fromLng, toLat, toLng);
    final estMin = math.max(3, (straightKm / 25.0 * 60.0).ceil());
    final fallbackPts = [LatLng(fromLat, fromLng), LatLng(toLat, toLng)];
    if (!mounted) return;
    setState(() {
      _routePoints = fallbackPts;
      _routeDistanceKm = straightKm;
      _routeDurationMin = estMin;
      _routeIsFallback = true;
      _loadingRoute = false;
    });
    _fitRouteBounds(fallbackPts);
  }

  void _fitRouteBounds(List<LatLng> pts) {
    if (pts.length < 2) return;
    try {
      final bounds = LatLngBounds.fromPoints(pts);
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.all(34),
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final target = LatLng(widget.lat, widget.lng);
    final origin = widget.showRoute && _courierLat != null && _courierLng != null
        ? LatLng(_courierLat!, _courierLng!)
        : null;
    double motoBearingDeg = 90.0;
    if (origin != null) {
      final aimPoint = _routePoints.length > 1
          ? _routePoints[(_routePoints.length > 4 ? 3 : 1)]
          : target;
      motoBearingDeg = _computeBearingDeg(
        origin.latitude,
        origin.longitude,
        aimPoint.latitude,
        aimPoint.longitude,
      );
    }

    final mapContainer = ClipRRect(
      borderRadius: BorderRadius.circular(SamaSagnseTheme.cardRadius),
      child: Container(
        height: widget.height,
        decoration: BoxDecoration(
          border: Border.all(color: SamaSagnsePalette.sandBorder),
          color: const Color(0xFFF3EFE8),
        ),
        child: Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: target,
                initialZoom: widget.zoom,
                minZoom: 6,
                maxZoom: 18,
                onTap: widget.onTapLatLng == null
                    ? null
                    : (_, point) =>
                        _handleSelectPoint(point.latitude, point.longitude),
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.samasagnse.mobile',
                ),
                if (widget.showRoute && _routePoints.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _routePoints,
                        strokeWidth: 4.5,
                        color: _routeIsFallback
                            ? SamaSagnsePalette.satinGold
                            : SamaSagnsePalette.terracotta,
                        pattern: _routeIsFallback
                            ? const StrokePattern.dotted()
                            : const StrokePattern.solid(),
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    if (origin != null)
                      Marker(
                        point: origin,
                        width: 108,
                        height: 62,
                        alignment: Alignment.center,
                        child: _OrientedMotoPin(
                          label: widget.routeOriginLabel,
                          bearingDeg: motoBearingDeg,
                        ),
                      ),
                    Marker(
                      point: target,
                      width: 96,
                      height: 54,
                      alignment: Alignment.topCenter,
                      child: _MapPin(
                        label: widget.markerLabel,
                        color: SamaSagnsePalette.terracotta,
                        icon: Icons.location_on_rounded,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Positioned(
              right: 8,
              top: 8,
              child: Column(
                children: [
                  _MapControlButton(
                    icon: Icons.add,
                    onTap: () => _mapController.move(
                      _mapController.camera.center,
                      (_mapController.camera.zoom + 1).clamp(6, 18),
                    ),
                  ),
                  const SizedBox(height: 4),
                  _MapControlButton(
                    icon: Icons.remove,
                    onTap: () => _mapController.move(
                      _mapController.camera.center,
                      (_mapController.camera.zoom - 1).clamp(6, 18),
                    ),
                  ),
                ],
              ),
            ),
            if (_loadingAddress)
              Positioned(
                left: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 11,
                        height: 11,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Recherche adresse...',
                        style: TextStyle(fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ),
            Positioned(
              bottom: 6,
              left: 6,
              right: 6,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (_routeDistanceKm != null && _routeDurationMin != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color:
                            SamaSagnsePalette.ebony.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${_routeDistanceKm!.toStringAsFixed(1)} km • ~$_routeDurationMin min${_routeIsFallback ? " (vol d’oiseau)" : " (route OSRM)"}',
                        style: const TextStyle(
                          color: SamaSagnsePalette.pureWhite,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      'OSM ${widget.lat.toStringAsFixed(4)}, ${widget.lng.toStringAsFixed(4)}',
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: widget.height == null ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (widget.showQuickLocations && widget.onTapLatLng != null) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final spot in _dakarSpots) ...[
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      spot.name,
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () => _handleSelectPoint(spot.lat, spot.lng),
                  ),
                  const SizedBox(width: 6),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
        if (widget.showGpsButton || widget.showRoute) ...[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (widget.showGpsButton)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                  onPressed: _locating
                      ? null
                      : () => _locateSelf(updateTarget: !widget.showRoute),
                  icon: _locating
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_rounded, size: 16),
                  label: const Text(
                    'Me situer (GPS)',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              if (widget.showRoute)
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                  onPressed: _loadingRoute ? null : _fetchOsrmRoute,
                  icon: _loadingRoute
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.alt_route_rounded, size: 16),
                  label: const Text(
                    'Calculer l’itinéraire',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        if (widget.height == null)
          Expanded(child: mapContainer)
        else
          mapContainer,
        if (_statusMessage != null) ...[
          const SizedBox(height: 5),
          Text(
            _statusMessage!,
            style: const TextStyle(
              fontSize: 11,
              color: SamaSagnsePalette.taupeGrey,
            ),
          ),
        ],
      ],
    );
  }
}

class _OrientedMotoPin extends StatelessWidget {
  const _OrientedMotoPin({
    required this.label,
    required this.bearingDeg,
  });

  final String label;
  final double bearingDeg;

  @override
  Widget build(BuildContext context) {
    final goingWest = bearingDeg > 180.0 && bearingDeg < 360.0;
    final tiltRad = goingWest
        ? (bearingDeg - 270.0) * math.pi / 180.0
        : (bearingDeg - 90.0) * math.pi / 180.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: SamaSagnsePalette.ebony,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: Colors.white, width: 1.5),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: SamaSagnsePalette.pureWhite,
            shape: BoxShape.circle,
            border: Border.all(color: SamaSagnsePalette.ebony, width: 2),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 4,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..rotateZ(tiltRad)
              ..scale(goingWest ? -1.0 : 1.0, 1.0, 1.0),
            child: const Icon(
              Icons.two_wheeler_rounded,
              color: SamaSagnsePalette.ebony,
              size: 22,
            ),
          ),
        ),
      ],
    );
  }
}

class _MapPin extends StatelessWidget {
  const _MapPin({
    required this.label,
    required this.color,
    required this.icon,
  });

  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: Colors.white, width: 1.5),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Icon(icon, color: color, size: 26),
      ],
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.94),
      borderRadius: BorderRadius.circular(6),
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: 28,
          height: 28,
          child: Icon(icon, size: 16, color: SamaSagnsePalette.ebony),
        ),
      ),
    );
  }
}
