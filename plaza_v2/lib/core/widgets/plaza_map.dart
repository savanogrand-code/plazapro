import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../config/env.dart';
import '../theme/theme.dart';

const campus = LatLng(Env.campusLat, Env.campusLng);

/// Mapbox raster tiles (light-v11 or dark-v11, following the theme), with the
/// attribution Mapbox's terms require. Falls back to a notice when no token is set.
class PlazaMap extends StatelessWidget {
  const PlazaMap({
    super.key,
    this.controller,
    this.center = campus,
    this.zoom = 14.5,
    this.layers = const [],
    this.interactive = true,
    this.onTap,
  });

  final MapController? controller;
  final LatLng center;
  final double zoom;
  final List<Widget> layers;
  final bool interactive;
  final void Function(LatLng)? onTap;

  @override
  Widget build(BuildContext context) {
    if (Env.mapboxToken.isEmpty) {
      return ColoredBox(
        color: context.plaza.sunken,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Map unavailable: MAPBOX_TOKEN is not set for this build.',
                textAlign: TextAlign.center, style: context.text.bodySmall),
          ),
        ),
      );
    }
    final style = Theme.of(context).brightness == Brightness.dark ? 'dark-v11' : 'light-v11';
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: center,
        initialZoom: zoom,
        minZoom: 11,
        maxZoom: 18.5,
        backgroundColor: context.plaza.sunken,
        interactionOptions: InteractionOptions(flags: interactive ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.none),
        onTap: onTap == null ? null : (_, p) => onTap!(p),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://api.mapbox.com/styles/v1/mapbox/$style/tiles/256/{z}/{x}/{y}@2x?access_token={token}',
          additionalOptions: const {'token': Env.mapboxToken},
          userAgentPackageName: 'shop.plazapro.plaza',
          tileDimension: 256,
        ),
        ...layers,
        // Attribution required by Mapbox's terms.
        Align(
          alignment: Alignment.bottomLeft,
          child: Container(
            margin: const EdgeInsets.all(6),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .8), borderRadius: BorderRadius.circular(4)),
            child: const Text('© Mapbox © OpenStreetMap', style: TextStyle(fontSize: 10, color: Color(0xFF333333))),
          ),
        ),
      ],
    );
  }
}

/// Amber pin used for single locations (detail page, location picker).
class PlazaPin extends StatelessWidget {
  const PlazaPin({super.key});
  @override
  Widget build(BuildContext context) => Icon(Icons.location_on_rounded, size: 44, color: context.colors.primary, shadows: const [
        Shadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2)),
      ]);
}

Marker campusMarker(BuildContext context) => Marker(
      point: campus,
      width: 34,
      height: 34,
      child: Tooltip(
        message: 'FULAFIA campus',
        child: Container(
          decoration: BoxDecoration(color: context.colors.onSurface, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
          child: Icon(Icons.school_rounded, size: 18, color: context.colors.surface),
        ),
      ),
    );

/// Straight-line distance to campus, for "1.2 km from campus" labels.
String distanceFromCampus(double lat, double lng) {
  final m = const Distance().as(LengthUnit.Meter, campus, LatLng(lat, lng));
  return m < 1000 ? '${(m / 50).round() * 50} m from campus' : '${(m / 1000).toStringAsFixed(1)} km from campus';
}
