import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:plaza/core/theme/app_spacing.dart';
import 'package:plaza/core/constants/app_constants.dart';
import '../../core/utils/cloudinary_url_helper.dart';
import '../housing/providers/housing_provider.dart';
import '../housing/models/housing_listing.dart';
import '../marketplace/providers/marketplace_provider.dart';
import '../marketplace/models/marketplace_listing.dart';

String get _mapboxStyle {
  final token = AppConstants.mapboxToken;
  if (token.isEmpty) {
    return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  }
  return 'https://api.mapbox.com/styles/v1/mapbox/outdoors-v12/tiles/{z}/{x}/{y}@2x?access_token=$token';
}

const LatLng _campusCenter = LatLng(8.4966, 8.5156);

enum MapFilter { all, housing, marketplace }

class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  final DraggableScrollableController _sheetController = DraggableScrollableController();
  
  MapFilter _activeFilter = MapFilter.all;
  dynamic _selectedItem;
  String? _selectedType;
  bool _markersVisible = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _markersVisible = true);
    });
  }

  @override
  void dispose() {
    _sheetController.dispose();
    super.dispose();
  }

  LatLng _getListingPosition(dynamic listing, int index) {
    final lat = listing is HousingListing
        ? (listing.latitude ?? _campusCenter.latitude + (index * 0.0015 - 0.005))
        : (listing is MarketplaceListing
            ? (listing.latitude ?? _campusCenter.latitude + (index * 0.0012 + 0.002))
            : _campusCenter.latitude);
    final lng = listing is HousingListing
        ? (listing.longitude ?? _campusCenter.longitude + (index * 0.0018 - 0.003))
        : (listing is MarketplaceListing
            ? (listing.longitude ?? _campusCenter.longitude + (index * 0.001 + 0.003))
            : _campusCenter.longitude);
    return LatLng(lat, lng);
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
    final targetPos = pos ?? _getListingPosition(item, 0);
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
    final latTween = Tween<double>(begin: _mapController.camera.center.latitude, end: dest.latitude);
    final lngTween = Tween<double>(begin: _mapController.camera.center.longitude, end: dest.longitude);
    final zoomTween = Tween<double>(begin: _mapController.camera.zoom, end: destZoom);
    final controller = AnimationController(duration: const Duration(milliseconds: 800), vsync: this);
    final curve = CurvedAnimation(parent: controller, curve: Curves.fastOutSlowIn);

    controller.addListener(() {
      _mapController.move(LatLng(latTween.evaluate(curve), lngTween.evaluate(curve)), zoomTween.evaluate(curve));
    });
    controller.addStatusListener((s) { if (s == AnimationStatus.completed) controller.dispose(); });
    controller.forward();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    final housingAsync = ref.watch(listingsProvider);
    final marketplaceState = ref.watch(marketplaceListingsProvider((query: '', category: 'All')));
    
    final housingList = housingAsync.valueOrNull ?? [];
    final marketList = marketplaceState.valueOrNull ?? [];

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F7), // Apple Maps light gray background
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          // ── The Mapbox Map ──
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _campusCenter,
              initialZoom: 14.0,
              onTap: (tapPosition, point) => _clearSelection(),
            ),
            children: [
              TileLayer(
                urlTemplate: _mapboxStyle,
                userAgentPackageName: 'com.plaza.app',
                maxZoom: 19,
                tileSize: 512,
                zoomOffset: -1,
                retinaMode: true,
              ),

              // ── Markers ──
              if (_activeFilter != MapFilter.marketplace && _markersVisible)
                MarkerLayer(
                  markers: housingList.asMap().entries.map((e) => _buildMarker(e.value, 'housing', e.key)).toList(),
                ),

              if (_activeFilter != MapFilter.housing && _markersVisible)
                MarkerLayer(
                  markers: marketList.asMap().entries.map((e) => _buildMarker(e.value, 'marketplace', e.key)).toList(),
                ),
            ],
          ),

          // ── Top Gradient Fade (For Status Bar visibility) ──
          Positioned(
            top: 0, left: 0, right: 0,
            child: IgnorePointer(
              child: Container(
                height: 100,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black38, Colors.transparent]),
                ),
              ),
            ),
          ),

          // ── Floating Action Buttons (Top/Right) with Glassmorphism ──
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 16,
            child: _buildGlassButton(Icons.arrow_back_ios_new_rounded, onTap: () => context.pop()),
          ),
          
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            right: 16,
            child: _buildGlassButton(Icons.location_searching_rounded, onTap: () {
              HapticFeedback.lightImpact();
              _animatedMapMove(_campusCenter, 14.0);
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
                      color: isDark ? Colors.black.withValues(alpha: 0.65) : Colors.white.withValues(alpha: 0.75),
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
                                    Icon(Icons.search_rounded, color: isDark ? Colors.white54 : Colors.black54),
                                    const SizedBox(width: 8),
                                    Text('Search Campus Radar', style: TextStyle(color: isDark ? Colors.white54 : Colors.black54, fontSize: 16)),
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
                              delegate: SliverChildListDelegate(_buildListItems(housingList, marketList)),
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
      width: isSelected ? 120 : 44,
      height: 44,
      alignment: Alignment.topCenter,
      child: GestureDetector(
        onTap: () => _selectItem(listing, type, pos),
        child: _buildMarkerIcon(type == 'housing' ? Icons.house_rounded : Icons.shopping_bag_rounded, color, price, index: index, isSelected: isSelected),
      ),
    );
  }

  Widget _buildMarkerIcon(IconData icon, Color color, int price, {required int index, bool isSelected = false}) {
    return _AnimatedMapPin(
      delay: Duration(milliseconds: 30 * index),
      isSelected: isSelected,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: isSelected ? 10 : 8, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : color,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white, width: isSelected ? 0 : 2.5),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 10, offset: const Offset(0, 5)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: isSelected ? color : Colors.white, size: 16),
            if (isSelected) ...[
              const SizedBox(width: 4),
              Flexible(child: Text('₦${NumberFormat.compact().format(price)}', style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 13), overflow: TextOverflow.ellipsis)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildGlassButton(IconData icon, {required VoidCallback onTap}) {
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
            child: Icon(icon, size: 20, color: isDark ? Colors.white : Colors.black87),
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

  List<Widget> _buildListItems(List<HousingListing> housing, List<MarketplaceListing> market) {
    final List<Widget> widgets = [];
    
    if (_activeFilter == MapFilter.all || _activeFilter == MapFilter.housing) {
      for (var i = 0; i < housing.length; i++) {
        final item = housing[i];
        widgets.add(_buildListItem(
          title: item.title,
          subtitle: item.address ?? 'FULAFIA Environs',
          price: '₦${NumberFormat.compact().format(item.rentAmount)}/yr',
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
          price: '₦${NumberFormat.compact().format(item.price)}',
          imageUrl: item.photos.isNotEmpty ? item.photos.first : null,
          icon: Icons.shopping_bag_rounded,
          color: Colors.orange,
          onTap: () => _selectItem(item, 'marketplace'),
        ));
      }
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
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
                image: imageUrl != null ? DecorationImage(image: CachedNetworkImageProvider(CloudinaryUrl.thumbnail(imageUrl)), fit: BoxFit.cover) : null,
              ),
              child: imageUrl == null ? Icon(icon, color: color) : null,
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
    final isHousing = _selectedType == 'housing';
    final title = isHousing ? (_selectedItem as HousingListing).title : (_selectedItem as MarketplaceListing).title;
    final subtitle = isHousing ? ((_selectedItem as HousingListing).address ?? 'FULAFIA') : (_selectedItem as MarketplaceListing).category;
    final price = isHousing ? (_selectedItem as HousingListing).rentAmount : (_selectedItem as MarketplaceListing).price;
    final photos = isHousing ? (_selectedItem as HousingListing).photos : (_selectedItem as MarketplaceListing).photos;
    final color = isHousing ? Colors.blue : Colors.orange;
    
    final fmt = NumberFormat.currency(symbol: '₦', decimalDigits: 0);
    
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
                itemBuilder: (ctx, idx) => Container(
                  width: 280,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 5))],
                    image: DecorationImage(image: CachedNetworkImageProvider(CloudinaryUrl.thumbnail(photos[idx])), fit: BoxFit.cover),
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
          const SizedBox(height: AppSpacing.xl),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(fmt.format(price), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: color)),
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
      _controller.forward(from: 0.5); // bounce when selected
    }
  }

  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(scale: _scaleAnim, child: widget.child);
  }
}
