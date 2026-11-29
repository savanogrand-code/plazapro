import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/theme/app_colors.dart';
import 'package:plaza/core/theme/app_theme.dart';
import 'package:plaza/core/utils/currency_helper.dart';
import 'package:plaza/core/constants/app_constants.dart';
import 'package:plaza/core/providers/campus_provider.dart';
import 'package:plaza/core/models/campus_model.dart';
import 'package:plaza/core/config/campus_config.dart';
import 'package:plaza/core/utils/location_service.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../shared/widgets/plaza_image.dart';
import '../housing/providers/housing_provider.dart';
import '../housing/models/housing_listing.dart';
import '../marketplace/providers/marketplace_provider.dart';
import '../marketplace/models/marketplace_listing.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:plaza/core/providers/light_mode_provider.dart';

/// Tile provider using [CachedNetworkImageProvider] to provide disk & memory caching
class CachedNetworkTileProvider extends NetworkTileProvider {
  CachedNetworkTileProvider({super.headers});

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    final url = getTileUrl(coordinates, options);
    return CachedNetworkImageProvider(
      url,
      headers: headers,
    );
  }
}

String _getPrimaryTileUrl(bool isDark, {bool isSatellite = false, bool isSuperLight = false}) {
  final token = AppConstants.mapboxToken;
  if (token.isNotEmpty) {
    final size = isSuperLight ? '256' : '512';
    final retina = isSuperLight ? '' : '@2x';
    if (isSatellite) {
      return 'https://api.mapbox.com/styles/v1/mapbox/satellite-streets-v12/tiles/$size/{z}/{x}/{y}$retina?access_token=$token';
    }
    final styleId = isDark ? 'dark-v11' : 'outdoors-v12';
    return 'https://api.mapbox.com/styles/v1/mapbox/$styleId/tiles/$size/{z}/{x}/{y}$retina?access_token=$token';
  }
  if (isSatellite) {
    return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
  }
  // High-performance CartoDB Voyager & Dark (256px in super light mode, 512px @2x standard)
  final retina = isSuperLight ? '.png' : '@2x.png';
  return isDark
      ? 'https://a.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}$retina'
      : 'https://a.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}$retina';
}

String _getFallbackTileUrl(bool isDark, {bool isSatellite = false, bool isSuperLight = false}) {
  final token = AppConstants.mapboxToken;
  if (token.isNotEmpty) {
    if (isSatellite) {
      return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
    }
    final retina = isSuperLight ? '.png' : '@2x.png';
    return isDark
        ? 'https://a.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}$retina'
        : 'https://a.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}$retina';
  }
  if (isSatellite) {
    return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
  }
  return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
}

enum MapFilter { all, housing, marketplace, landmarks }

class CampusMeetupPoint {
  final String id;
  final String name;
  final LatLng position;
  final String campusName;

  const CampusMeetupPoint({
    required this.id,
    required this.name,
    required this.position,
    required this.campusName,
  });
}

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  final DraggableScrollableController _sheetController = DraggableScrollableController();
  AnimationController? _moveAnimController;
  
  MapFilter _activeFilter = MapFilter.all;
  dynamic _selectedItem;
  String? _selectedType;
  bool _markersVisible = false;
  String? _lastCampusId;
  LatLng? _userLocation;
  bool _isLocatingUser = false;
  bool _isSatellite = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _markersVisible = true);
    });
  }

  @override
  void dispose() {
    _moveAnimController?.dispose();
    _mapController.dispose();
    _sheetController.dispose();
    super.dispose();
  }

  List<CampusMeetupPoint> _computeMeetupSpots(CampusModel campus) {
    final spots = CampusConfig.getMeetupSpotsForCampus(campus);
    if (spots.isEmpty) return [];

    final List<CampusMeetupPoint> points = [];
    final double radiusLat = 0.0035;
    final double radiusLng = 0.0038;

    for (int i = 0; i < spots.length; i++) {
      final double angle = (2 * math.pi * i) / spots.length;
      final lat = campus.latitude + (radiusLat * math.cos(angle));
      final lng = campus.longitude + (radiusLng * math.sin(angle));
      points.add(CampusMeetupPoint(
        id: 'spot_${campus.id}_$i',
        name: spots[i],
        position: LatLng(lat, lng),
        campusName: campus.shortName,
      ));
    }
    return points;
  }

  LatLng _getListingPosition(dynamic listing, int index) {
    final activeCampus = ref.read(activeCampusProvider);
    if (listing is HousingListing) {
      if (listing.latitude != null && listing.longitude != null) {
        return LatLng(listing.latitude!, listing.longitude!);
      }
      final text = '${listing.address ?? ''} ${listing.title}';
      return CampusConfig.resolveCoordinatesForText(text, campus: activeCampus, seed: index);
    }
    if (listing is MarketplaceListing) {
      if (listing.latitude != null && listing.longitude != null) {
        return LatLng(listing.latitude!, listing.longitude!);
      }
      final text = '${listing.locationText ?? ''} ${listing.title}';
      return CampusConfig.resolveCoordinatesForText(text, campus: activeCampus, seed: index);
    }
    return CampusConfig.resolveCoordinatesForText('', campus: activeCampus, seed: index);
  }

  void _selectItem(dynamic item, String type, [LatLng? pos]) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedItem = item;
      _selectedType = type;
    });
    
    if (_sheetController.isAttached) {
      _sheetController.animateTo(0.4, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
    }
    final targetPos = pos ?? (type == 'landmark' ? (item as CampusMeetupPoint).position : _getListingPosition(item, 0));
    _animatedMapMove(LatLng(targetPos.latitude - 0.002, targetPos.longitude), 16.5);
  }

  void _clearSelection() {
    setState(() {
      _selectedItem = null;
      _selectedType = null;
    });
    if (_sheetController.isAttached) {
      _sheetController.animateTo(0.12, duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic);
    }
  }

  void _animatedMapMove(LatLng dest, double destZoom) {
    _moveAnimController?.dispose();
    final latTween = Tween<double>(begin: _mapController.camera.center.latitude, end: dest.latitude);
    final lngTween = Tween<double>(begin: _mapController.camera.center.longitude, end: dest.longitude);
    final zoomTween = Tween<double>(begin: _mapController.camera.zoom, end: destZoom);
    final controller = AnimationController(duration: const Duration(milliseconds: 800), vsync: this);
    _moveAnimController = controller;
    final curve = CurvedAnimation(parent: controller, curve: Curves.fastOutSlowIn);

    controller.addListener(() {
      if (mounted) {
        _mapController.move(LatLng(latTween.evaluate(curve), lngTween.evaluate(curve)), zoomTween.evaluate(curve));
      }
    });
    controller.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        controller.dispose();
        if (_moveAnimController == controller) _moveAnimController = null;
      }
    });
    controller.forward();
  }

  Future<void> _locateUser() async {
    HapticFeedback.lightImpact();
    setState(() => _isLocatingUser = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please enable GPS location services.')),
          );
        }
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }
      if (permission == LocationPermission.deniedForever) return;

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      final latLng = LatLng(pos.latitude, pos.longitude);
      if (mounted) {
        setState(() => _userLocation = latLng);
        _animatedMapMove(latLng, 16.0);
      }
    } catch (e) {
      debugPrint('Error locating user: $e');
    } finally {
      if (mounted) setState(() => _isLocatingUser = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final activeCampus = ref.watch(activeCampusProvider);
    final campusCenter = LatLng(activeCampus.latitude, activeCampus.longitude);

    // Reactively transition when active campus changes
    if (_lastCampusId != null && _lastCampusId != activeCampus.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _animatedMapMove(campusCenter, 14.5);
          _clearSelection();
        }
      });
    }
    _lastCampusId = activeCampus.id;
    
    final housingAsync = ref.watch(listingsProvider);
    final marketplaceState = ref.watch(marketplaceListingsProvider((query: '', category: 'All')));
    
    // Map items filtered by campus (null coordinates dynamically resolved to campus zones)
    final housingList = (housingAsync.valueOrNull ?? [])
        .where((item) => (item.campusId == activeCampus.id || item.campusId.isEmpty))
        .toList();
    final marketList = (marketplaceState.valueOrNull ?? [])
        .where((item) => (item.campusId == activeCampus.id || item.campusId.isEmpty))
        .toList();
    final landmarkList = _computeMeetupSpots(activeCampus);
    final plaza = context.plaza;

    return Scaffold(
      backgroundColor: plaza.bg,
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          // ── The Mapbox / OSM Map ──
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: campusCenter,
              initialZoom: 14.5,
              onTap: (tapPosition, point) => _clearSelection(),
            ),
            children: [
              TileLayer(
                key: ValueKey('tiles_${_isSatellite}_${isDark}_${ref.watch(superLightModeProvider)}'),
                urlTemplate: _getPrimaryTileUrl(isDark, isSatellite: _isSatellite, isSuperLight: ref.watch(superLightModeProvider)),
                fallbackUrl: _getFallbackTileUrl(isDark, isSatellite: _isSatellite, isSuperLight: ref.watch(superLightModeProvider)),
                tileProvider: CachedNetworkTileProvider(),
                subdomains: const ['a', 'b', 'c', 'd'],
                userAgentPackageName: 'shop.plazapro.app',
                maxZoom: 20,
                tileSize: ref.watch(superLightModeProvider) ? 256 : 512,
                zoomOffset: ref.watch(superLightModeProvider) ? 0 : -1,
                retinaMode: !ref.watch(superLightModeProvider),
              ),

              // ── User Location Pulse Marker ──
              if (_userLocation != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _userLocation!,
                      width: 32,
                      height: 32,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.blue.withValues(alpha: 0.25),
                        ),
                        padding: const EdgeInsets.all(4),
                        child: Container(
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.blue,
                            boxShadow: [
                              BoxShadow(color: Colors.blue, blurRadius: 8, spreadRadius: 1),
                            ],
                          ),
                          child: const Center(
                            child: Icon(Icons.navigation_rounded, color: Colors.white, size: 14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

              // ── Housing Markers ──
              if ((_activeFilter == MapFilter.all || _activeFilter == MapFilter.housing) && _markersVisible)
                MarkerLayer(
                  markers: housingList.asMap().entries.map((e) => _buildMarker(e.value, 'housing', e.key)).toList(),
                ),

              // ── Marketplace Markers ──
              if ((_activeFilter == MapFilter.all || _activeFilter == MapFilter.marketplace) && _markersVisible)
                MarkerLayer(
                  markers: marketList.asMap().entries.map((e) => _buildMarker(e.value, 'marketplace', e.key)).toList(),
                ),

              // ── Safe Meetup Landmark Markers ──
              if ((_activeFilter == MapFilter.all || _activeFilter == MapFilter.landmarks) && _markersVisible)
                MarkerLayer(
                  markers: landmarkList.asMap().entries.map((e) => _buildLandmarkMarker(e.value, e.key)).toList(),
                ),
            ],
          ),

          // ── Top Gradient Fade (For Status Bar visibility) ──
          Positioned(
            top: 0, left: 0, right: 0,
            child: IgnorePointer(
              child: Container(
                height: 110,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter, 
                    end: Alignment.bottomCenter, 
                    colors: [Colors.black45, Colors.transparent],
                  ),
                ),
              ),
            ),
          ),

          // ── Back Button ──
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 16,
            child: _buildGlassButton(Icons.arrow_back_ios_new_rounded, onTap: () => context.canPop() ? context.pop() : context.go('/explore')),
          ),

          // ── Campus Pill Indicator ──
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 70,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.black.withValues(alpha: 0.55) : Colors.white.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 8)],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.school_rounded, size: 16, color: Color(0xFFB86B00)),
                      const SizedBox(width: 8),
                      Text(
                        activeCampus.shortName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          
          // ── Satellite / Street View Toggle Button ──
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            right: 120,
            child: _buildGlassButton(
              _isSatellite ? Icons.map_rounded : Icons.satellite_alt_rounded,
              iconColor: _isSatellite ? const Color(0xFF10B981) : null,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _isSatellite = !_isSatellite);
              },
            ),
          ),
          
          // ── My GPS Location Button ──
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            right: 68,
            child: _buildGlassButton(
              _isLocatingUser ? Icons.hourglass_top_rounded : Icons.my_location_rounded,
              iconColor: _userLocation != null ? const Color(0xFF2563EB) : null,
              onTap: _locateUser,
            ),
          ),

          // ── Recenter on Campus Button ──
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            right: 16,
            child: _buildGlassButton(Icons.center_focus_strong_rounded, onTap: () {
              HapticFeedback.lightImpact();
              _animatedMapMove(campusCenter, 14.5);
              _clearSelection();
            }),
          ),

          // ── Draggable Bottom Sheet (Frosted Glass) ──
          DraggableScrollableSheet(
            controller: _sheetController,
            initialChildSize: 0.12,
            minChildSize: 0.12,
            maxChildSize: 0.9,
            snap: true,
            snapSizes: const [0.12, 0.4, 0.9],
            builder: (context, scrollController) {
              return ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isDark ? Colors.black.withValues(alpha: 0.7) : Colors.white.withValues(alpha: 0.8),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                      border: Border(top: BorderSide(color: Colors.white.withValues(alpha: 0.2))),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 20)],
                    ),
                    child: CustomScrollView(
                      controller: scrollController,
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        // Sheet Handle
                        SliverToBoxAdapter(
                          child: Column(
                            children: [
                              const SizedBox(height: 10),
                              Container(
                                width: 36,
                                height: 5,
                                decoration: BoxDecoration(color: isDark ? Colors.white30 : Colors.black26, borderRadius: BorderRadius.circular(2.5)),
                              ),
                              const SizedBox(height: AppSpacing.md),
                            ],
                          ),
                        ),
                        
                        if (_selectedItem != null)
                          SliverToBoxAdapter(child: _buildSelectedItemDetails(context))
                        else ...[
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                child: Row(
                                  children: [
                                    Icon(Icons.radar_rounded, color: isDark ? Colors.white54 : Colors.black54),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${activeCampus.shortName} Campus Radar',
                                      style: TextStyle(
                                        color: isDark ? Colors.white70 : Colors.black87,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          SliverToBoxAdapter(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.lg, AppSpacing.lg, 0),
                              child: Row(
                                children: [
                                  _buildFilterChip('All', MapFilter.all, Icons.layers_rounded, Colors.grey),
                                  const SizedBox(width: AppSpacing.sm),
                                  _buildFilterChip('Safe Spots', MapFilter.landmarks, Icons.verified_user_rounded, const Color(0xFF0D9488)),
                                  const SizedBox(width: AppSpacing.sm),
                                  _buildFilterChip('Housing', MapFilter.housing, Icons.house_rounded, Colors.blue),
                                  const SizedBox(width: AppSpacing.sm),
                                  _buildFilterChip('Market', MapFilter.marketplace, Icons.shopping_bag_rounded, Colors.orange),
                                ],
                              ),
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            sliver: SliverList(
                              delegate: SliverChildListDelegate(_buildListItems(housingList, marketList, landmarkList)),
                            ),
                          ),
                        ]
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Marker _buildMarker(dynamic listing, String type, int index) {
    final pos = _getListingPosition(listing, index);
    final isSelected = _selectedItem != null && _selectedType == type && 
        ((type == 'housing' && (_selectedItem as HousingListing).id == listing.id) || 
         (type == 'marketplace' && (_selectedItem as MarketplaceListing).id == listing.id));

    final color = type == 'housing' ? Colors.blue.shade500 : Colors.orange.shade500;
    final price = type == 'housing' ? (listing as HousingListing).rentAmount : (listing as MarketplaceListing).price;

    return Marker(
      point: pos,
      width: isSelected ? 130 : 100,
      height: 44,
      alignment: Alignment.topCenter,
      child: GestureDetector(
        onTap: () => _selectItem(listing, type, pos),
        child: _buildMarkerIcon(type == 'housing' ? Icons.house_rounded : Icons.shopping_bag_rounded, color, price, index: index, isSelected: isSelected),
      ),
    );
  }

  Marker _buildLandmarkMarker(CampusMeetupPoint spot, int index) {
    final isSelected = _selectedItem != null && 
        _selectedType == 'landmark' && 
        (_selectedItem as CampusMeetupPoint).id == spot.id;

    const color = Color(0xFF0D9488);

    return Marker(
      point: spot.position,
      width: isSelected ? 140 : 115,
      height: 44,
      alignment: Alignment.topCenter,
      child: GestureDetector(
        onTap: () => _selectItem(spot, 'landmark', spot.position),
        child: _AnimatedMapPin(
          delay: Duration(milliseconds: 30 * index),
          isSelected: isSelected,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: isSelected ? AppColors.darkAccent : Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: isSelected ? AppColors.darkAccent : color, width: 2),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 10, offset: const Offset(0, 5)),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.verified_user_rounded, color: isSelected ? Colors.white : color, size: 14),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    spot.name,
                    style: TextStyle(
                      color: isSelected ? Colors.white : color,
                      fontWeight: FontWeight.w800,
                      fontSize: isSelected ? 12 : 11,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMarkerIcon(IconData icon, Color color, int price, {required int index, bool isSelected = false}) {
    final selectedBg = AppColors.darkAccent;
    return _AnimatedMapPin(
      delay: Duration(milliseconds: 30 * index),
      isSelected: isSelected,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? selectedBg : Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: isSelected ? selectedBg : color, width: 2),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 10, offset: const Offset(0, 5)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: isSelected ? Colors.white : color, size: 14),
            const SizedBox(width: 4),
            Flexible(child: Text(
              PlazaCurrency.compact(price),
              style: TextStyle(
                color: isSelected ? Colors.white : color,
                fontWeight: FontWeight.w900,
                fontSize: isSelected ? 13 : 11,
              ),
              overflow: TextOverflow.ellipsis,
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildGlassButton(IconData icon, {required VoidCallback onTap, Color? iconColor}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            width: 44, height: 44,
            decoration: BoxDecoration(
              color: isDark ? Colors.black.withValues(alpha: 0.5) : Colors.white.withValues(alpha: 0.6),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 8)],
            ),
            child: Icon(icon, size: 20, color: iconColor ?? (isDark ? Colors.white : Colors.black87)),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String label, MapFilter filter, IconData icon, Color baseColor) {
    final isActive = _activeFilter == filter;
    final color = isActive ? baseColor : Colors.grey;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        setState(() => _activeFilter = filter);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? color.withValues(alpha: 0.15) : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isActive ? color.withValues(alpha: 0.5) : Colors.transparent),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: isActive ? color : (isDark ? Colors.white54 : Colors.black54)),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontWeight: FontWeight.bold, color: isActive ? color : (isDark ? Colors.white54 : Colors.black54))),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildListItems(
    List<HousingListing> housing, 
    List<MarketplaceListing> market,
    List<CampusMeetupPoint> landmarks,
  ) {
    final List<Widget> widgets = [];

    // Landmarks / Safe spots
    if (_activeFilter == MapFilter.all || _activeFilter == MapFilter.landmarks) {
      for (final spot in landmarks) {
        widgets.add(_buildListItem(
          title: spot.name,
          subtitle: '${spot.campusName} Safe Trade Zone',
          price: 'Safe Spot',
          imageUrl: null,
          icon: Icons.verified_user_rounded,
          color: const Color(0xFF0D9488),
          onTap: () => _selectItem(spot, 'landmark', spot.position),
        ));
      }
    }
    
    if (_activeFilter == MapFilter.all || _activeFilter == MapFilter.housing) {
      for (var i = 0; i < housing.length; i++) {
        final item = housing[i];
        widgets.add(_buildListItem(
          title: item.title,
          subtitle: item.address ?? 'Campus Environs',
          price: PlazaCurrency.compact(item.rentAmount, period: 'yr'),
          imageUrl: item.photos.isNotEmpty ? item.photos.first : null,
          icon: Icons.house_rounded,
          color: Colors.blue,
          onTap: () => _selectItem(item, 'housing'),
        ));
      }
    }
    
    if (_activeFilter == MapFilter.all || _activeFilter == MapFilter.marketplace) {
      for (var i = 0; i < market.length; i++) {
        final item = market[i];
        widgets.add(_buildListItem(
          title: item.title,
          subtitle: item.category,
          price: PlazaCurrency.compact(item.price),
          imageUrl: item.photos.isNotEmpty ? item.photos.first : null,
          icon: Icons.shopping_bag_rounded,
          color: Colors.orange,
          onTap: () => _selectItem(item, 'marketplace'),
        ));
      }
    }

    if (widgets.isEmpty) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Center(
            child: Text(
              'No items or landmarks found for this category',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 14),
            ),
          ),
        ),
      );
    }
    
    return widgets;
  }

  Widget _buildListItem({
    required String title,
    required String subtitle,
    required String price,
    String? imageUrl,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.md),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
        ),
        child: Row(
          children: [
            PlazaImage(
              imageUrl: imageUrl,
              width: 56,
              height: 56,
              borderRadius: BorderRadius.circular(14),
              fallbackIcon: icon,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: isDark ? Colors.white : Colors.black87), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(color: isDark ? Colors.white54 : Colors.black54, fontSize: 13), maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            Text(price, style: TextStyle(color: isDark ? Colors.white : Colors.black, fontWeight: FontWeight.w900, fontSize: 15)),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedItemDetails(BuildContext context) {
    if (_selectedItem == null) return const SizedBox.shrink();
    
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Landmark / Safe meetup spot detail view
    if (_selectedType == 'landmark') {
      final spot = _selectedItem as CampusMeetupPoint;
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D9488).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.shield_rounded, size: 14, color: Color(0xFF0D9488)),
                            SizedBox(width: 4),
                            Text(
                              'VERIFIED SAFE TRADE ZONE',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0D9488),
                                letterSpacing: 0.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        spot.name, 
                        style: TextStyle(
                          fontSize: 22, 
                          fontWeight: FontWeight.w900, 
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${spot.campusName} Official Campus Landmark', 
                        style: TextStyle(
                          fontSize: 14, 
                          color: isDark ? Colors.white54 : Colors.black54, 
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: _clearSelection,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05), 
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.close_rounded, size: 18, color: isDark ? Colors.white54 : Colors.black54),
                  ),
                )
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0D9488).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF0D9488).withValues(alpha: 0.2)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.verified_user_rounded, size: 32, color: Color(0xFF0D9488)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Designated high-traffic campus zone recommended for peer-to-peer student exchanges and safe inspections.',
                          style: TextStyle(
                            fontSize: 13,
                            color: isDark ? Colors.white70 : Colors.black87,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Row(
                    children: [
                      Icon(Icons.schedule_rounded, size: 16, color: isDark ? Colors.white60 : Colors.black54),
                      const SizedBox(width: 6),
                      Text(
                        'Daylight Trading Hours: 8:00 AM – 7:30 PM',
                        style: TextStyle(fontSize: 12, color: isDark ? Colors.white60 : Colors.black54, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    icon: const Icon(Icons.directions_rounded),
                    label: const Text('Get Directions', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                    onPressed: () async {
                      HapticFeedback.lightImpact();
                      final url = Uri.parse(
                        'https://www.google.com/maps/dir/?api=1&destination=${spot.position.latitude},${spot.position.longitude}',
                      );
                      if (await canLaunchUrl(url)) {
                        await launchUrl(url, mode: LaunchMode.externalApplication);
                      }
                    },
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0D9488),
                    side: const BorderSide(color: Color(0xFF0D9488)),
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  label: const Text('Copy Landmark', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Clipboard.setData(ClipboardData(text: spot.name));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Copied "${spot.name}" to clipboard!')),
                    );
                  },
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? Colors.white12 : Colors.black12,
                    foregroundColor: isDark ? Colors.white : Colors.black87,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    _animatedMapMove(spot.position, 17.0);
                  },
                  child: const Icon(Icons.center_focus_strong_rounded, size: 18),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxxl),
          ],
        ),
      );
    }

    final isHousing = _selectedType == 'housing';
    final title = isHousing ? (_selectedItem as HousingListing).title : (_selectedItem as MarketplaceListing).title;
    final subtitle = isHousing ? ((_selectedItem as HousingListing).address ?? 'Campus Area') : (_selectedItem as MarketplaceListing).category;
    final price = isHousing ? (_selectedItem as HousingListing).rentAmount : (_selectedItem as MarketplaceListing).price;
    final photos = isHousing ? (_selectedItem as HousingListing).photos : (_selectedItem as MarketplaceListing).photos;
    final color = isHousing ? Colors.blue : Colors.orange;

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black)),
                    const SizedBox(height: 4),
                    Text(subtitle, style: TextStyle(fontSize: 15, color: isDark ? Colors.white54 : Colors.black54, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              GestureDetector(
                onTap: _clearSelection,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05), shape: BoxShape.circle),
                  child: Icon(Icons.close_rounded, size: 18, color: isDark ? Colors.white54 : Colors.black54),
                ),
              )
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (photos.isNotEmpty)
            SizedBox(
              height: 200,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: photos.length,
                itemBuilder: (ctx, idx) => Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: PlazaImage(
                    imageUrl: photos[idx],
                    width: 280,
                    height: double.infinity,
                    borderRadius: BorderRadius.circular(20),
                    category: PlazaImageCategory.housing,
                  ),
                ),
              ),
            )
          else
            Container(
              height: 160, width: double.infinity,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
              child: Center(child: Icon(isHousing ? Icons.house_rounded : Icons.shopping_bag_rounded, size: 48, color: color)),
            ),
          const SizedBox(height: AppSpacing.md),
          // Commute guidance & walking directions
          Builder(builder: (context) {
            final activeCampus = ref.read(activeCampusProvider);
            final itemPos = _getListingPosition(_selectedItem, 0);
            final distKm = LocationUtils.distanceToCampusInKm(
              lat: itemPos.latitude,
              lng: itemPos.longitude,
              campus: activeCampus,
            );
            final commute = LocationUtils.formatCommuteGuidance(distKm);

            return Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: isDark ? Colors.white12 : Colors.black.withValues(alpha: 0.06)),
              ),
              child: Row(
                children: [
                  Icon(Icons.directions_walk_rounded, color: color, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      commute,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => LocationUtils.openWalkingDirections(itemPos.latitude, itemPos.longitude),
                    icon: const Icon(Icons.navigation_rounded, size: 14),
                    label: const Text('Directions', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: color,
                      side: BorderSide(color: color.withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              ),
            );
          }),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                isHousing ? PlazaCurrency.format(price, period: 'yr') : PlazaCurrency.format(price),
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: color),
              ),
              GestureDetector(
                onTap: () {
                  if (isHousing) {
                    context.push('/listing/${(_selectedItem as HousingListing).id}', extra: _selectedItem);
                  } else {
                    context.push('/marketplace/${(_selectedItem as MarketplaceListing).id}', extra: _selectedItem);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))],
                  ),
                  child: const Text('View Details', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                ),
              )
            ],
          ),
          const SizedBox(height: AppSpacing.xxxl),
        ],
      ),
    );
  }
}

class _AnimatedMapPin extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final bool isSelected;
  
  const _AnimatedMapPin({required this.child, required this.delay, required this.isSelected});

  @override
  State<_AnimatedMapPin> createState() => _AnimatedMapPinState();
}

class _AnimatedMapPinState extends State<_AnimatedMapPin> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));
    _scaleAnim = CurvedAnimation(parent: _controller, curve: Curves.elasticOut);
    Future.delayed(widget.delay, () {
      if (mounted) _controller.forward();
    });
  }
  
  @override
  void didUpdateWidget(_AnimatedMapPin oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected && !oldWidget.isSelected) {
      _controller.forward(from: 0.5);
    }
  }

  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(scale: _scaleAnim, child: widget.child);
  }
}
