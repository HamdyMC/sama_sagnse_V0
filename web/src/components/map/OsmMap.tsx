import { useEffect, useRef, useState } from "react";
import L from "leaflet";
import "leaflet/dist/leaflet.css";
import { Crosshair, ExternalLink, MapPin, Navigation, Search } from "lucide-react";
import { haversineDistanceKm, STORE_COORDS } from "../../types";

export interface GeoPoint {
  lat: number;
  lng: number;
}

interface OsmMapProps {
  /** Position cible / client */
  point: GeoPoint;
  /** Mode interactif (le client peut cliquer / déplacer le marqueur) */
  editable?: boolean;
  onChange?: (point: GeoPoint, label?: string) => void;
  /** Callback appelé après géocodage inverse Nominatim */
  onAddressResolved?: (address: string) => void;
  /** Position secondaire optionnelle (ex: livreur ou boutique Sama Sagnsé) */
  originPoint?: GeoPoint | null;
  originLabel?: string;
  pointLabel?: string;
  heightClass?: string;
  showDirectionsLink?: boolean;
  /** Afficher le bouton GPS « Me situer » (ex: livreur) */
  showLocateButton?: boolean;
  /** Tracer l'itinéraire routier OSRM réel */
  showOsrmRoute?: boolean;
  onOriginChange?: (origin: GeoPoint) => void;
}

function computeBearingDeg(
  lat1: number,
  lng1: number,
  lat2: number,
  lng2: number
): number {
  const phi1 = (lat1 * Math.PI) / 180;
  const phi2 = (lat2 * Math.PI) / 180;
  const dLon = ((lng2 - lng1) * Math.PI) / 180;
  const y = Math.sin(dLon) * Math.cos(phi2);
  const x =
    Math.cos(phi1) * Math.sin(phi2) -
    Math.sin(phi1) * Math.cos(phi2) * Math.cos(dLon);
  return ((Math.atan2(y, x) * 180) / Math.PI + 360) % 360;
}

function createPinIcon(color: string, label: string): L.DivIcon {
  return L.divIcon({
    className: "sama-osm-marker",
    html: `<div style="display:flex;flex-direction:column;align-items:center;transform:translate(-50%,-100%);">
      <div style="background:${color};color:#fff;font-size:10px;font-weight:700;padding:2px 7px;border-radius:6px;white-space:nowrap;box-shadow:0 3px 8px rgba(0,0,0,.22);border:1.5px solid #fff;margin-bottom:3px;">${label}</div>
      <div style="width:16px;height:16px;border-radius:9999px;background:${color};border:3px solid #fff;box-shadow:0 2px 6px rgba(0,0,0,.35);"></div>
    </div>`,
    iconSize: [0, 0],
    iconAnchor: [0, 0],
  });
}

function createMotoPinIcon(label: string, bearingDeg: number): L.DivIcon {
  const goingWest = bearingDeg > 180 && bearingDeg < 360;
  const tilt = goingWest ? bearingDeg - 270 : bearingDeg - 90;
  const flipX = goingWest ? -1 : 1;
  return L.divIcon({
    className: "sama-osm-moto",
    html: `<div style="display:flex;flex-direction:column;align-items:center;transform:translate(-50%,-50%);">
      <div style="background:#1C1A19;color:#fff;font-size:10px;font-weight:700;padding:2px 7px;border-radius:6px;white-space:nowrap;box-shadow:0 3px 8px rgba(0,0,0,.22);border:1.5px solid #fff;margin-bottom:3px;">${label}</div>
      <div style="width:34px;height:34px;border-radius:9999px;background:#fff;border:2.5px solid #1C1A19;box-shadow:0 2px 8px rgba(0,0,0,.35);display:flex;align-items:center;justify-content:center;">
        <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="#1C1A19" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" style="transform:rotate(${tilt.toFixed(1)}deg) scaleX(${flipX});">
          <circle cx="5" cy="17" r="3"/><circle cx="19" cy="17" r="3"/><path d="M5 17h4l3-7h4l2 4"/><path d="M12 10l-2-3H7"/><path d="M16 7h3"/>
        </svg>
      </div>
    </div>`,
    iconSize: [0, 0],
    iconAnchor: [0, 0],
  });
}

export function OsmMap({
  point,
  editable = false,
  onChange,
  onAddressResolved,
  originPoint = null,
  originLabel = "Départ",
  pointLabel = "Client",
  heightClass = "h-72",
  showDirectionsLink = false,
  showLocateButton = false,
  showOsrmRoute = false,
  onOriginChange,
}: OsmMapProps) {
  const containerRef = useRef<HTMLDivElement | null>(null);
  const mapRef = useRef<L.Map | null>(null);
  const markerRef = useRef<L.Marker | null>(null);
  const originMarkerRef = useRef<L.Marker | null>(null);
  const lineRef = useRef<L.Polyline | null>(null);

  const [searchQuery, setSearchQuery] = useState("");
  const [searching, setSearching] = useState(false);
  const [locating, setLocating] = useState(false);
  const [geoError, setGeoError] = useState<string | null>(null);
  const [localOrigin, setLocalOrigin] = useState<GeoPoint | null>(originPoint);
  const [routeInfo, setRouteInfo] = useState<{
    distanceKm: number;
    durationMin: number;
    isRoad: boolean;
  } | null>(null);

  useEffect(() => {
    if (originPoint) {
      setLocalOrigin(originPoint);
    }
  }, [originPoint?.lat, originPoint?.lng]);

  const reverseGeocode = async (lat: number, lng: number) => {
    if (!onAddressResolved) return;
    try {
      const res = await fetch(
        `https://nominatim.openstreetmap.org/reverse?format=json&lat=${lat}&lon=${lng}&accept-language=fr`
      );
      if (res.ok) {
        const data = (await res.json()) as { display_name?: string };
        if (data.display_name) {
          const concise = data.display_name
            .split(",")
            .map((s) => s.trim())
            .slice(0, 4)
            .join(", ");
          onAddressResolved(concise);
          return;
        }
      }
    } catch {
      // fallback below
    }
    onAddressResolved(`Position GPS (${lat.toFixed(4)}, ${lng.toFixed(4)})`);
  };

  // Initialisation unique de la carte Leaflet / OpenStreetMap
  useEffect(() => {
    if (!containerRef.current || mapRef.current) return;

    const map = L.map(containerRef.current, {
      center: [point.lat, point.lng],
      zoom: 13,
      scrollWheelZoom: false,
    });

    L.tileLayer("https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png", {
      attribution:
        '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>',
      maxZoom: 19,
    }).addTo(map);

    const marker = L.marker([point.lat, point.lng], {
      draggable: editable,
      icon: createPinIcon("#9E4B3B", pointLabel),
    }).addTo(map);

    if (editable) {
      marker.on("dragend", () => {
        const pos = marker.getLatLng();
        const next = {
          lat: Number(pos.lat.toFixed(6)),
          lng: Number(pos.lng.toFixed(6)),
        };
        onChange?.(next);
        reverseGeocode(next.lat, next.lng);
      });

      map.on("click", (evt: L.LeafletMouseEvent) => {
        const next = {
          lat: Number(evt.latlng.lat.toFixed(6)),
          lng: Number(evt.latlng.lng.toFixed(6)),
        };
        marker.setLatLng([next.lat, next.lng]);
        onChange?.(next);
        reverseGeocode(next.lat, next.lng);
      });
    }

    mapRef.current = map;
    markerRef.current = marker;

    setTimeout(() => map.invalidateSize(), 150);

    return () => {
      map.remove();
      mapRef.current = null;
      markerRef.current = null;
      originMarkerRef.current = null;
      lineRef.current = null;
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  // Synchronisation des marqueurs & calcul d'itinéraire OSRM
  useEffect(() => {
    const map = mapRef.current;
    const marker = markerRef.current;
    if (!map || !marker) return;

    marker.setLatLng([point.lat, point.lng]);
    marker.setIcon(createPinIcon("#9E4B3B", pointLabel));

    const effectiveOrigin = localOrigin;
    if (!effectiveOrigin) {
      if (originMarkerRef.current) {
        originMarkerRef.current.remove();
        originMarkerRef.current = null;
      }
      if (lineRef.current) {
        lineRef.current.remove();
        lineRef.current = null;
      }
      setRouteInfo(null);
      map.panTo([point.lat, point.lng]);
      return;
    }

    if (!originMarkerRef.current) {
      const initBrng = computeBearingDeg(
        effectiveOrigin.lat,
        effectiveOrigin.lng,
        point.lat,
        point.lng
      );
      originMarkerRef.current = L.marker(
        [effectiveOrigin.lat, effectiveOrigin.lng],
        { icon: createMotoPinIcon(originLabel, initBrng) }
      ).addTo(map);
    } else {
      originMarkerRef.current.setLatLng([
        effectiveOrigin.lat,
        effectiveOrigin.lng,
      ]);
    }

    const drawPolyline = (coords: L.LatLngExpression[], isRoad: boolean) => {
      let aimLat = point.lat;
      let aimLng = point.lng;
      if (coords.length > 1) {
        const idx = Math.min(coords.length - 1, 3);
        const pt = coords[idx] as [number, number];
        aimLat = pt[0];
        aimLng = pt[1];
      }
      const brng = computeBearingDeg(
        effectiveOrigin.lat,
        effectiveOrigin.lng,
        aimLat,
        aimLng
      );
      originMarkerRef.current?.setIcon(createMotoPinIcon(originLabel, brng));

      if (!lineRef.current) {
        lineRef.current = L.polyline(coords, {
          color: isRoad ? "#9E4B3B" : "#C69C4E",
          weight: 4,
          dashArray: isRoad ? undefined : "8 8",
        }).addTo(map);
      } else {
        lineRef.current.setLatLngs(coords);
        lineRef.current.setStyle({
          color: isRoad ? "#9E4B3B" : "#C69C4E",
          dashArray: isRoad ? undefined : "8 8",
        });
      }
      const bounds = L.latLngBounds(coords);
      map.fitBounds(bounds, { padding: [45, 45], maxZoom: 15 });
    };

    const straightKm = haversineDistanceKm(
      effectiveOrigin.lat,
      effectiveOrigin.lng,
      point.lat,
      point.lng
    );

    if (!showOsrmRoute) {
      drawPolyline(
        [
          [effectiveOrigin.lat, effectiveOrigin.lng],
          [point.lat, point.lng],
        ],
        false
      );
      setRouteInfo({
        distanceKm: straightKm,
        durationMin: Math.max(3, Math.ceil((straightKm / 25) * 60)),
        isRoad: false,
      });
      return;
    }

    let cancelled = false;
    fetch(
      `https://router.project-osrm.org/route/v1/driving/${effectiveOrigin.lng},${effectiveOrigin.lat};${point.lng},${point.lat}?overview=full&geometries=geojson`
    )
      .then((res) => res.json())
      .then(
        (data: {
          routes?: Array<{
            distance: number;
            duration: number;
            geometry: { coordinates: [number, number][] };
          }>;
        }) => {
          if (cancelled) return;
          const first = data.routes?.[0];
          if (first) {
            const latLngs: L.LatLngExpression[] = first.geometry.coordinates.map(
              ([lon, lat]) => [lat, lon]
            );
            drawPolyline(latLngs, true);
            setRouteInfo({
              distanceKm: first.distance / 1000,
              durationMin: Math.max(1, Math.ceil(first.duration / 60)),
              isRoad: true,
            });
          } else {
            throw new Error("No route");
          }
        }
      )
      .catch(() => {
        if (cancelled) return;
        drawPolyline(
          [
            [effectiveOrigin.lat, effectiveOrigin.lng],
            [point.lat, point.lng],
          ],
          false
        );
        setRouteInfo({
          distanceKm: straightKm,
          durationMin: Math.max(3, Math.ceil((straightKm / 25) * 60)),
          isRoad: false,
        });
      });

    return () => {
      cancelled = true;
    };
  }, [
    point.lat,
    point.lng,
    localOrigin?.lat,
    localOrigin?.lng,
    originLabel,
    pointLabel,
    showOsrmRoute,
  ]);

  const handleGeolocate = (asOrigin: boolean) => {
    setGeoError(null);
    if (!navigator.geolocation) {
      setGeoError("La géolocalisation n'est pas supportée par ce navigateur.");
      return;
    }
    setLocating(true);
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        const next = {
          lat: Number(pos.coords.latitude.toFixed(6)),
          lng: Number(pos.coords.longitude.toFixed(6)),
        };
        setLocating(false);
        if (asOrigin) {
          setLocalOrigin(next);
          onOriginChange?.(next);
        } else {
          onChange?.(next);
          reverseGeocode(next.lat, next.lng);
          mapRef.current?.setView([next.lat, next.lng], 15);
        }
      },
      () => {
        setLocating(false);
        setGeoError(
          "Autorisation GPS refusée. Position par défaut Dakar Plateau conservée."
        );
        if (asOrigin) {
          const fallback = { lat: STORE_COORDS.lat, lng: STORE_COORDS.lng };
          setLocalOrigin(fallback);
          onOriginChange?.(fallback);
        }
      },
      { enableHighAccuracy: true, timeout: 8000 }
    );
  };

  const handleAddressSearch = async () => {
    if (!searchQuery.trim()) return;
    setSearching(true);
    setGeoError(null);
    try {
      const url = `https://nominatim.openstreetmap.org/search?format=json&limit=1&countrycodes=sn&q=${encodeURIComponent(
        searchQuery.trim()
      )}`;
      const res = await fetch(url, {
        headers: { "Accept-Language": "fr" },
      });
      const results = (await res.json()) as Array<{
        lat: string;
        lon: string;
        display_name: string;
      }>;
      if (results.length > 0) {
        const next = {
          lat: Number(Number(results[0].lat).toFixed(6)),
          lng: Number(Number(results[0].lon).toFixed(6)),
        };
        const label = results[0].display_name.split(",").slice(0, 4).join(", ");
        onChange?.(next, label);
        onAddressResolved?.(label);
        mapRef.current?.setView([next.lat, next.lng], 15);
      } else {
        setGeoError(
          "Lieu introuvable au Sénégal. Essayez un quartier (ex: Mermoz, Almadies, Yoff)."
        );
      }
    } catch {
      setGeoError(
        "Recherche indisponible. Cliquez sur la carte pour positionner le marqueur."
      );
    } finally {
      setSearching(false);
    }
  };

  const directionsFrom = localOrigin || STORE_COORDS;
  const osmDirectionsUrl = `https://www.openstreetmap.org/directions?engine=fossgis_osrm_car&route=${directionsFrom.lat}%2C${directionsFrom.lng}%3B${point.lat}%2C${point.lng}`;

  return (
    <div className="space-y-2.5">
      {editable && (
        <div className="flex flex-col sm:flex-row gap-2">
          <div className="relative flex-1">
            <Search
              className="w-4 h-4 text-neutral-taupe absolute left-3 top-1/2 -translate-y-1/2"
              strokeWidth={1.5}
            />
            <input
              type="text"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              onKeyDown={(e) => {
                if (e.key === "Enter") {
                  e.preventDefault();
                  handleAddressSearch();
                }
              }}
              placeholder="Rechercher un quartier (Mermoz, Almadies, Thiès...)"
              className="w-full pl-9 pr-3 py-2 text-xs rounded-button border border-neutral-sand bg-canvas-surface focus:outline-none focus:border-brand-ebony"
            />
          </div>
          <button
            type="button"
            onClick={handleAddressSearch}
            disabled={searching}
            className="px-3 py-2 rounded-button border border-neutral-sand bg-canvas-linen text-xs font-semibold hover:border-brand-ebony"
          >
            {searching ? "..." : "Chercher"}
          </button>
          <button
            type="button"
            onClick={() => handleGeolocate(false)}
            disabled={locating}
            className="inline-flex items-center justify-center gap-1.5 px-3 py-2 rounded-button bg-brand-ebony text-white text-xs font-semibold"
          >
            <Crosshair className="w-3.5 h-3.5 text-brand-gold" strokeWidth={1.5} />
            {locating ? "GPS..." : "Ma position GPS"}
          </button>
        </div>
      )}

      {!editable && showLocateButton && (
        <div className="flex flex-wrap items-center gap-2">
          <button
            type="button"
            onClick={() => handleGeolocate(true)}
            disabled={locating}
            className="inline-flex items-center gap-1.5 px-3 py-2 rounded-button bg-brand-ebony text-white text-xs font-semibold hover:bg-brand-ebony/90"
          >
            <Navigation className="w-3.5 h-3.5 text-brand-gold" strokeWidth={1.5} />
            {locating ? "Localisation..." : "Me situer (GPS) & tracer l’itinéraire"}
          </button>
          {routeInfo && (
            <span className="px-2.5 py-1.5 rounded-badge bg-brand-gold/15 border border-brand-gold/40 text-xs font-semibold text-brand-ebony">
              {routeInfo.distanceKm.toFixed(1)} km • ~{routeInfo.durationMin} min{" "}
              {routeInfo.isRoad ? "(route OSRM)" : "(vol d’oiseau)"}
            </span>
          )}
        </div>
      )}

      <div
        ref={containerRef}
        className={`${heightClass} w-full rounded-card border border-neutral-sand overflow-hidden z-0`}
      />

      {geoError && (
        <p className="text-xs text-status-warning font-medium">{geoError}</p>
      )}

      <div className="flex flex-wrap items-center justify-between gap-2 text-[11px] text-neutral-taupe">
        <span className="inline-flex items-center gap-1.5">
          <MapPin className="w-3.5 h-3.5 text-brand-terracotta" strokeWidth={1.5} />
          GPS :{" "}
          <strong className="text-brand-ebony font-mono">
            {point.lat.toFixed(5)}, {point.lng.toFixed(5)}
          </strong>
          {routeInfo && (
            <span>
              • {routeInfo.distanceKm.toFixed(1)} km (~{routeInfo.durationMin} min)
            </span>
          )}
        </span>

        {showDirectionsLink && (
          <a
            href={osmDirectionsUrl}
            target="_blank"
            rel="noreferrer"
            className="inline-flex items-center gap-1 font-semibold text-brand-ebony hover:text-brand-terracotta"
          >
            <ExternalLink className="w-3.5 h-3.5 text-brand-gold" strokeWidth={1.5} />
            Ouvrir l’itinéraire OpenStreetMap
          </a>
        )}
      </div>
    </div>
  );
}
