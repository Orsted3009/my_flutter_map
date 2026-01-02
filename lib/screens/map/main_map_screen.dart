import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:iconsax/iconsax.dart';
import '../../core/constants.dart';
import '../../services/location_service.dart';
import '../../services/map_services.dart';
import '../search/search_screen.dart';
import '../directions/directions_screen.dart';

class MainMapScreen extends StatefulWidget {
  const MainMapScreen({super.key});

  @override
  State<MainMapScreen> createState() => _MainMapScreenState();
}

class _MainMapScreenState extends State<MainMapScreen> with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  final LocationService _locationService = LocationService();
  final MapServices _mapServices = MapServices();
  
  LatLng? _currentLocation;
  LatLng? _selectedLocation;
  Place? _selectedPlace;
  bool _isLoading = true;
  bool _isLoadingPlace = false;
  int _currentMapLayer = 0; // 0: Standard, 1: Satellite, 2: Terrain
  
  // Route display
  RouteInfo? _currentRoute;
  LatLng? _routeOrigin;
  LatLng? _routeDestination;
  
  final List<String> _mapTileUrls = [
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png', // Standard
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}', // Satellite
    'https://tile.opentopomap.org/{z}/{x}/{y}.png', // Terrain/Topo
  ];

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  Future<void> _initLocation() async {
    setState(() => _isLoading = true);
    
    final position = await _locationService.getCurrentPosition();
    
    if (mounted) {
      setState(() {
        if (position != null) {
          _currentLocation = LatLng(position.latitude, position.longitude);
        } else {
          _currentLocation = AppConfig.defaultLocation;
        }
        _isLoading = false;
      });
      
      if (_currentLocation != null) {
        _animatedMapMove(_currentLocation!, AppConfig.defaultZoom);
      }
    }
  }

  void _animatedMapMove(LatLng destLocation, double destZoom) {
    final latTween = Tween<double>(
      begin: _mapController.camera.center.latitude,
      end: destLocation.latitude,
    );
    final lngTween = Tween<double>(
      begin: _mapController.camera.center.longitude,
      end: destLocation.longitude,
    );
    final zoomTween = Tween<double>(
      begin: _mapController.camera.zoom,
      end: destZoom,
    );

    final controller = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    
    final Animation<double> animation = CurvedAnimation(
      parent: controller,
      curve: Curves.easeInOut,
    );

    controller.addListener(() {
      _mapController.move(
        LatLng(latTween.evaluate(animation), lngTween.evaluate(animation)),
        zoomTween.evaluate(animation),
      );
    });

    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        controller.dispose();
      }
    });

    controller.forward();
  }

  void _goToCurrentLocation() async {
    HapticFeedback.lightImpact();
    final position = await _locationService.getCurrentPosition();
    if (position != null && mounted) {
      final location = LatLng(position.latitude, position.longitude);
      setState(() => _currentLocation = location);
      _animatedMapMove(location, 16);
    }
  }

  void _onMapTap(LatLng location) async {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedLocation = location;
      _isLoadingPlace = true;
      _selectedPlace = null;
    });
    
    final place = await _mapServices.reverseGeocode(location);
    if (mounted) {
      setState(() {
        _selectedPlace = place;
        _isLoadingPlace = false;
      });
      
      if (place != null) {
        _showPlaceBottomSheet(place);
      }
    }
  }

  void _showPlaceBottomSheet(Place place) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _PlaceDetailSheet(
        place: place,
        onDirections: () {
          Navigator.pop(context);
          _navigateToDirections(place);
        },
        onClose: () {
          Navigator.pop(context);
          setState(() {
            _selectedLocation = null;
            _selectedPlace = null;
          });
        },
      ),
    );
  }

  void _navigateToSearch() async {
    final result = await Navigator.push<Place>(
      context,
      MaterialPageRoute(
        builder: (context) => SearchScreen(
          currentLocation: _currentLocation,
        ),
      ),
    );
    
    if (result != null && mounted) {
      setState(() {
        _selectedLocation = result.location;
        _selectedPlace = result;
      });
      _animatedMapMove(result.location, 16);
      _showPlaceBottomSheet(result);
    }
  }

  void _navigateToDirections(Place? destination) async {
    final result = await Navigator.push<RouteInfo>(
      context,
      MaterialPageRoute(
        builder: (context) => DirectionsScreen(
          origin: _currentLocation,
          destination: destination?.location,
          destinationName: destination?.name,
        ),
      ),
    );
    
    if (result != null && mounted) {
      setState(() {
        _currentRoute = result;
        if (destination != null) {
          _routeDestination = destination.location;
        }
        _routeOrigin = _currentLocation;
      });
      
      // Fit bounds to show entire route
      if (result.points.isNotEmpty) {
        final bounds = LatLngBounds.fromPoints(result.points);
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.all(50),
          ),
        );
      }
    }
  }

  void _clearRoute() {
    setState(() {
      _currentRoute = null;
      _routeOrigin = null;
      _routeDestination = null;
    });
  }

  void _changeMapLayer() {
    HapticFeedback.lightImpact();
    setState(() {
      _currentMapLayer = (_currentMapLayer + 1) % _mapTileUrls.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // Map
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _currentLocation ?? AppConfig.defaultLocation,
              initialZoom: AppConfig.defaultZoom,
              minZoom: AppConfig.minZoom,
              maxZoom: AppConfig.maxZoom,
              onTap: (tapPosition, point) => _onMapTap(point),
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all,
              ),
            ),
            children: [
              // Map tiles
              TileLayer(
                urlTemplate: _mapTileUrls[_currentMapLayer],
                userAgentPackageName: 'com.example.minh',
                maxZoom: 19,
              ),
              
              // Route polyline
              if (_currentRoute != null)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _currentRoute!.points,
                      color: AppColors.routeColor,
                      strokeWidth: 5,
                    ),
                  ],
                ),
              
              // Markers
              MarkerLayer(
                markers: [
                  // Current location marker
                  if (_currentLocation != null)
                    Marker(
                      point: _currentLocation!,
                      width: 24,
                      height: 24,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primary.withOpacity(0.3),
                              blurRadius: 8,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ),
                  
                  // Selected location marker
                  if (_selectedLocation != null)
                    Marker(
                      point: _selectedLocation!,
                      width: 40,
                      height: 50,
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.location_pin,
                        color: AppColors.red,
                        size: 50,
                      ),
                    ),
                  
                  // Route destination marker
                  if (_routeDestination != null && _selectedLocation == null)
                    Marker(
                      point: _routeDestination!,
                      width: 40,
                      height: 50,
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.location_pin,
                        color: AppColors.green,
                        size: 50,
                      ),
                    ),
                ],
              ),
            ],
          ),
          
          // Loading overlay
          if (_isLoading)
            Container(
              color: Colors.white,
              child: const Center(
                child: CircularProgressIndicator(
                  color: AppColors.primary,
                ),
              ),
            ),
          
          // Search bar
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: 16,
            right: 16,
            child: _buildSearchBar(),
          ),
          
          // Route info card
          if (_currentRoute != null)
            Positioned(
              top: MediaQuery.of(context).padding.top + 80,
              left: 16,
              right: 16,
              child: _buildRouteInfoCard(),
            ),
          
          // Map controls
          Positioned(
            right: 16,
            bottom: 120,
            child: _buildMapControls(),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(28),
      shadowColor: Colors.black26,
      child: InkWell(
        onTap: _navigateToSearch,
        borderRadius: BorderRadius.circular(28),
        child: Container(
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Row(
            children: [
              Icon(
                Icons.menu,
                color: Colors.grey[700],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  'Tìm kiếm ở đây',
                  style: TextStyle(
                    color: Colors.grey[600],
                    fontSize: 16,
                  ),
                ),
              ),
              InkWell(
                onTap: () => _navigateToDirections(null),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  child: Icon(
                    Iconsax.routing,
                    color: AppColors.primary,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primary.withOpacity(0.1),
                ),
                child: const Icon(
                  Icons.person,
                  color: AppColors.primary,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRouteInfoCard() {
    return Material(
      elevation: 4,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Iconsax.car,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _currentRoute!.durationText,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '(${_currentRoute!.distanceText})',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tuyến đường nhanh nhất',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: _clearRoute,
              icon: const Icon(Icons.close),
              color: Colors.grey[600],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMapControls() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Layer toggle
        _MapControlButton(
          icon: _currentMapLayer == 0
              ? Iconsax.map
              : _currentMapLayer == 1
                  ? Icons.satellite
                  : Iconsax.map_1,
          onTap: _changeMapLayer,
          tooltip: 'Đổi lớp bản đồ',
        ),
        const SizedBox(height: 12),
        
        // Zoom in
        _MapControlButton(
          icon: Icons.add,
          onTap: () {
            HapticFeedback.lightImpact();
            final currentZoom = _mapController.camera.zoom;
            if (currentZoom < AppConfig.maxZoom) {
              _animatedMapMove(
                _mapController.camera.center,
                currentZoom + 1,
              );
            }
          },
          tooltip: 'Phóng to',
        ),
        const SizedBox(height: 8),
        
        // Zoom out
        _MapControlButton(
          icon: Icons.remove,
          onTap: () {
            HapticFeedback.lightImpact();
            final currentZoom = _mapController.camera.zoom;
            if (currentZoom > AppConfig.minZoom) {
              _animatedMapMove(
                _mapController.camera.center,
                currentZoom - 1,
              );
            }
          },
          tooltip: 'Thu nhỏ',
        ),
        const SizedBox(height: 12),
        
        // Current location
        _MapControlButton(
          icon: Iconsax.gps,
          onTap: _goToCurrentLocation,
          tooltip: 'Vị trí của tôi',
          isAccent: true,
        ),
      ],
    );
  }
}

class _MapControlButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String tooltip;
  final bool isAccent;

  const _MapControlButton({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.isAccent = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        elevation: 3,
        borderRadius: BorderRadius.circular(12),
        color: isAccent ? AppColors.primary : Colors.white,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            child: Icon(
              icon,
              color: isAccent ? Colors.white : Colors.grey[700],
              size: 22,
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaceDetailSheet extends StatelessWidget {
  final Place place;
  final VoidCallback onDirections;
  final VoidCallback onClose;

  const _PlaceDetailSheet({
    required this.place,
    required this.onDirections,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.35,
      minChildSize: 0.2,
      maxChildSize: 0.6,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SingleChildScrollView(
            controller: scrollController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 12),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Place name
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.location_pin,
                            color: AppColors.red,
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  place.name,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (place.address != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    place.address!,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: onClose,
                            icon: const Icon(Icons.close),
                            color: Colors.grey[600],
                          ),
                        ],
                      ),
                      
                      const SizedBox(height: 8),
                      
                      // Coordinates
                      Text(
                        '${place.location.latitude.toStringAsFixed(6)}, ${place.location.longitude.toStringAsFixed(6)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey[500],
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Action buttons
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: onDirections,
                              icon: const Icon(Iconsax.routing),
                              label: const Text('Chỉ đường'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey[300]!),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: IconButton(
                              onPressed: () {
                                // Save place
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Đã lưu địa điểm'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              },
                              icon: const Icon(Iconsax.bookmark),
                              color: Colors.grey[700],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey[300]!),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: IconButton(
                              onPressed: () {
                                // Share
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Đã sao chép liên kết'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              },
                              icon: const Icon(Iconsax.share),
                              color: Colors.grey[700],
                            ),
                          ),
                        ],
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Quick actions
                      if (place.type != null || place.category != null)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (place.category != null)
                              _InfoChip(
                                icon: Iconsax.category,
                                label: place.category!,
                              ),
                            if (place.type != null)
                              _InfoChip(
                                icon: Iconsax.tag,
                                label: place.type!,
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.grey[600]),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey[700],
            ),
          ),
        ],
      ),
    );
  }
}
