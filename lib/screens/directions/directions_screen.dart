import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:iconsax/iconsax.dart';
import 'package:latlong2/latlong.dart';
import '../../core/constants.dart';
import '../../services/map_services.dart';
import '../../services/location_service.dart';
import '../search/search_screen.dart';

enum TransportMode { driving, walking, cycling }

class DirectionsScreen extends StatefulWidget {
  final LatLng? origin;
  final LatLng? destination;
  final String? destinationName;

  const DirectionsScreen({
    super.key,
    this.origin,
    this.destination,
    this.destinationName,
  });

  @override
  State<DirectionsScreen> createState() => _DirectionsScreenState();
}

class _DirectionsScreenState extends State<DirectionsScreen> {
  final MapController _mapController = MapController();
  final MapServices _mapServices = MapServices();
  final LocationService _locationService = LocationService();
  
  final TextEditingController _originController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  
  LatLng? _origin;
  LatLng? _destination;
  Place? _originPlace;
  Place? _destinationPlace;
  
  RouteInfo? _route;
  bool _isLoading = false;
  TransportMode _transportMode = TransportMode.driving;
  bool _showSteps = false;
  
  @override
  void initState() {
    super.initState();
    _origin = widget.origin;
    _destination = widget.destination;
    
    if (widget.origin != null) {
      _originController.text = 'Vị trí của tôi';
    }
    if (widget.destinationName != null) {
      _destinationController.text = widget.destinationName!;
    }
    
    if (_origin != null && _destination != null) {
      _getDirections();
    }
  }

  @override
  void dispose() {
    _originController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  String _getTransportProfile() {
    switch (_transportMode) {
      case TransportMode.driving:
        return 'driving';
      case TransportMode.walking:
        return 'foot';
      case TransportMode.cycling:
        return 'bike';
    }
  }

  Future<void> _getDirections() async {
    if (_origin == null || _destination == null) return;

    setState(() => _isLoading = true);

    final route = await _mapServices.getDirections(
      origin: _origin!,
      destination: _destination!,
      profile: _getTransportProfile(),
    );

    if (mounted) {
      setState(() {
        _route = route;
        _isLoading = false;
      });

      if (route != null && route.points.isNotEmpty) {
        final bounds = LatLngBounds.fromPoints(route.points);
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.fromLTRB(50, 200, 50, 300),
          ),
        );
      }
    }
  }

  void _onTransportModeChanged(TransportMode mode) {
    HapticFeedback.selectionClick();
    setState(() => _transportMode = mode);
    if (_origin != null && _destination != null) {
      _getDirections();
    }
  }

  void _swapLocations() {
    HapticFeedback.lightImpact();
    setState(() {
      final tempLocation = _origin;
      final tempPlace = _originPlace;
      final tempText = _originController.text;
      
      _origin = _destination;
      _originPlace = _destinationPlace;
      _originController.text = _destinationController.text;
      
      _destination = tempLocation;
      _destinationPlace = tempPlace;
      _destinationController.text = tempText;
    });
    
    if (_origin != null && _destination != null) {
      _getDirections();
    }
  }

  Future<void> _selectOrigin() async {
    final result = await Navigator.push<Place>(
      context,
      MaterialPageRoute(
        builder: (context) => SearchScreen(
          currentLocation: _locationService.lastKnownLatLng,
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _origin = result.location;
        _originPlace = result;
        _originController.text = result.name;
      });
      if (_destination != null) {
        _getDirections();
      }
    }
  }

  Future<void> _selectDestination() async {
    final result = await Navigator.push<Place>(
      context,
      MaterialPageRoute(
        builder: (context) => SearchScreen(
          currentLocation: _locationService.lastKnownLatLng,
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _destination = result.location;
        _destinationPlace = result;
        _destinationController.text = result.name;
      });
      if (_origin != null) {
        _getDirections();
      }
    }
  }

  void _useCurrentLocation() async {
    final position = await _locationService.getCurrentPosition();
    if (position != null && mounted) {
      setState(() {
        _origin = LatLng(position.latitude, position.longitude);
        _originController.text = 'Vị trí của tôi';
      });
      if (_destination != null) {
        _getDirections();
      }
    }
  }

  void _startNavigation() {
    HapticFeedback.mediumImpact();
    if (_route != null) {
      Navigator.pop(context, _route);
    }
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
              initialCenter: _origin ?? _destination ?? AppConfig.defaultLocation,
              initialZoom: 14,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all,
              ),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.minh',
              ),
              
              // Route polyline
              if (_route != null)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: _route!.points,
                      color: AppColors.routeColor,
                      strokeWidth: 6,
                    ),
                  ],
                ),
              
              // Markers
              MarkerLayer(
                markers: [
                  if (_origin != null)
                    Marker(
                      point: _origin!,
                      width: 24,
                      height: 24,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                  if (_destination != null)
                    Marker(
                      point: _destination!,
                      width: 40,
                      height: 50,
                      alignment: Alignment.topCenter,
                      child: const Icon(
                        Icons.location_pin,
                        color: AppColors.red,
                        size: 50,
                      ),
                    ),
                ],
              ),
            ],
          ),

          // Top panel
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: SafeArea(
                bottom: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.arrow_back),
                          ),
                          const Expanded(
                            child: Text(
                              'Chỉ đường',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    // Origin/Destination inputs
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Dots and line
                          Column(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              Container(
                                width: 2,
                                height: 30,
                                color: Colors.grey[300],
                              ),
                              Container(
                                width: 12,
                                height: 12,
                                decoration: const BoxDecoration(
                                  color: AppColors.red,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 12),
                          
                          // Inputs
                          Expanded(
                            child: Column(
                              children: [
                                _LocationInput(
                                  controller: _originController,
                                  hint: 'Chọn điểm đi',
                                  onTap: _selectOrigin,
                                  onCurrentLocation: _useCurrentLocation,
                                ),
                                const SizedBox(height: 8),
                                _LocationInput(
                                  controller: _destinationController,
                                  hint: 'Chọn điểm đến',
                                  onTap: _selectDestination,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          
                          // Swap button
                          IconButton(
                            onPressed: _swapLocations,
                            icon: const Icon(Iconsax.arrow_swap_horizontal),
                            color: Colors.grey[600],
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                    
                    // Transport modes
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          _TransportButton(
                            icon: Iconsax.car,
                            label: 'Xe hơi',
                            isSelected: _transportMode == TransportMode.driving,
                            onTap: () => _onTransportModeChanged(TransportMode.driving),
                          ),
                          const SizedBox(width: 12),
                          _TransportButton(
                            icon: Icons.directions_walk,
                            label: 'Đi bộ',
                            isSelected: _transportMode == TransportMode.walking,
                            onTap: () => _onTransportModeChanged(TransportMode.walking),
                          ),
                          const SizedBox(width: 12),
                          _TransportButton(
                            icon: Icons.directions_bike,
                            label: 'Xe đạp',
                            isSelected: _transportMode == TransportMode.cycling,
                            onTap: () => _onTransportModeChanged(TransportMode.cycling),
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),

          // Bottom panel
          if (_route != null)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, -2),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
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
                      
                      // Route info
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _route!.durationText,
                                        style: const TextStyle(
                                          fontSize: 28,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${_route!.distanceText} • Tuyến đường nhanh nhất',
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () {
                                    setState(() => _showSteps = !_showSteps);
                                  },
                                  icon: Icon(
                                    _showSteps ? Iconsax.arrow_up_2 : Iconsax.arrow_down_1,
                                  ),
                                  color: Colors.grey[600],
                                ),
                              ],
                            ),
                            
                            // Steps
                            if (_showSteps && _route!.steps.isNotEmpty) ...[
                              const SizedBox(height: 16),
                              const Divider(),
                              SizedBox(
                                height: 200,
                                child: ListView.builder(
                                  padding: const EdgeInsets.symmetric(vertical: 8),
                                  itemCount: _route!.steps.length,
                                  itemBuilder: (context, index) {
                                    final step = _route!.steps[index];
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 8),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            width: 32,
                                            height: 32,
                                            decoration: BoxDecoration(
                                              color: Colors.grey[100],
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Center(
                                              child: Text(
                                                '${index + 1}',
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.grey[700],
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  step.instruction,
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                  ),
                                                ),
                                                Text(
                                                  step.distanceText,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.grey[500],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                            
                            const SizedBox(height: 16),
                            
                            // Start button
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: _startNavigation,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 16),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Iconsax.send_1),
                                    SizedBox(width: 8),
                                    Text(
                                      'Bắt đầu',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Loading indicator
          if (_isLoading)
            Positioned(
              top: MediaQuery.of(context).size.height * 0.4,
              left: 0,
              right: 0,
              child: const Center(
                child: CircularProgressIndicator(
                  color: AppColors.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LocationInput extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final VoidCallback onTap;
  final VoidCallback? onCurrentLocation;

  const _LocationInput({
    required this.controller,
    required this.hint,
    required this.onTap,
    this.onCurrentLocation,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                controller.text.isNotEmpty ? controller.text : hint,
                style: TextStyle(
                  color: controller.text.isNotEmpty ? Colors.black : Colors.grey[500],
                  fontSize: 15,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (onCurrentLocation != null && controller.text.isEmpty)
              InkWell(
                onTap: onCurrentLocation,
                child: Icon(
                  Iconsax.gps,
                  size: 20,
                  color: AppColors.primary,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TransportButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _TransportButton({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.grey[100],
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected ? Colors.white : Colors.grey[700],
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: isSelected ? Colors.white : Colors.grey[700],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
