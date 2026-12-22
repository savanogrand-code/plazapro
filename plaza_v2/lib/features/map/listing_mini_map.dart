import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/campus.dart';
import '../../core/widgets/plaza_map.dart';

/// Small fixed map on a lodge page. Separate file so the map code loads on demand.
class ListingMiniMap extends StatelessWidget {
  const ListingMiniMap({super.key, required this.lat, required this.lng, required this.campus});
  final double lat, lng;
  final Campus campus;

  @override
  Widget build(BuildContext context) => PlazaMap(
        center: LatLng(lat, lng),
        zoom: 15.5,
        interactive: false,
        layers: [
          MarkerLayer(markers: [
            campusMarker(context, campus),
            Marker(point: LatLng(lat, lng), width: 44, height: 44, alignment: Alignment.topCenter, child: const PlazaPin()),
          ]),
        ],
      );
}
