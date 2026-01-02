import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iconsax/iconsax.dart';
import 'package:latlong2/latlong.dart';
import '../../core/constants.dart';
import '../../services/map_services.dart';

class SearchScreen extends StatefulWidget {
  final LatLng? currentLocation;
  
  const SearchScreen({
    super.key,
    this.currentLocation,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final MapServices _mapServices = MapServices();
  
  List<Place> _searchResults = [];
  List<Place> _recentSearches = [];
  List<Place> _nearbyPlaces = [];
  bool _isSearching = false;
  bool _isLoadingNearby = false;
  String _lastQuery = '';

  final List<_QuickAction> _quickActions = [
    _QuickAction(icon: Iconsax.coffee, label: 'Quán cà phê', query: 'cafe'),
    _QuickAction(icon: Iconsax.gas_station, label: 'Trạm xăng', query: 'gas station'),
    _QuickAction(icon: Iconsax.shop, label: 'Cửa hàng', query: 'shop'),
    _QuickAction(icon: Iconsax.hospital, label: 'Bệnh viện', query: 'hospital'),
    _QuickAction(icon: Iconsax.bank, label: 'Ngân hàng', query: 'bank'),
    _QuickAction(icon: Icons.local_parking, label: 'Bãi đỗ xe', query: 'parking'),
    _QuickAction(icon: Iconsax.teacher, label: 'Trường học', query: 'school'),
    _QuickAction(icon: Icons.restaurant, label: 'Nhà hàng', query: 'restaurant'),
  ];

  @override
  void initState() {
    super.initState();
    _searchFocusNode.requestFocus();
    _searchController.addListener(_onSearchChanged);
    _loadNearbyPlaces();
  }

  Future<void> _loadNearbyPlaces() async {
    if (widget.currentLocation == null) return;
    
    setState(() => _isLoadingNearby = true);
    
    // Search for various nearby places
    final queries = ['restaurant', 'cafe', 'shop', 'atm', 'pharmacy'];
    final List<Place> allPlaces = [];
    
    for (final query in queries) {
      final results = await _mapServices.searchPlaces(
        query,
        near: widget.currentLocation,
      );
      allPlaces.addAll(results.take(3));
    }
    
    // Remove duplicates based on placeId
    final seen = <String>{};
    final uniquePlaces = allPlaces.where((p) => seen.add(p.placeId)).toList();
    
    if (mounted) {
      setState(() {
        _nearbyPlaces = uniquePlaces.take(15).toList();
        _isLoadingNearby = false;
      });
    }
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim();
    if (query != _lastQuery) {
      _lastQuery = query;
      _performSearch(query);
    }
  }

  Future<void> _performSearch(String query) async {
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    setState(() => _isSearching = true);

    final results = await _mapServices.searchPlaces(
      query,
      near: widget.currentLocation,
    );

    if (mounted && query == _lastQuery) {
      setState(() {
        _searchResults = results;
        _isSearching = false;
      });
    }
  }

  void _onQuickActionTap(_QuickAction action) {
    _searchController.text = action.query;
    _performSearch(action.query);
  }

  void _selectPlace(Place place) {
    HapticFeedback.selectionClick();
    // Add to recent searches
    _recentSearches.removeWhere((p) => p.placeId == place.placeId);
    _recentSearches.insert(0, place);
    if (_recentSearches.length > 10) {
      _recentSearches = _recentSearches.take(10).toList();
    }
    
    Navigator.pop(context, place);
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _searchResults = [];
      _isSearching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            // Search header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back),
                    color: Colors.grey[700],
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      focusNode: _searchFocusNode,
                      decoration: InputDecoration(
                        hintText: 'Tìm địa điểm',
                        hintStyle: TextStyle(color: Colors.grey[500]),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: _clearSearch,
                                icon: const Icon(Icons.close),
                                color: Colors.grey[500],
                              )
                            : null,
                      ),
                      style: const TextStyle(fontSize: 16),
                      textInputAction: TextInputAction.search,
                      onSubmitted: (value) => _performSearch(value),
                    ),
                  ),
                  if (_isSearching)
                    const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    ),
                ],
              ),
            ),

            // Content
            Expanded(
              child: _searchController.text.isEmpty
                  ? _buildQuickActions()
                  : _buildSearchResults(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActions() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Quick actions grid
          const Text(
            'Khám phá',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.9,
            ),
            itemCount: _quickActions.length,
            itemBuilder: (context, index) {
              final action = _quickActions[index];
              return _QuickActionButton(
                action: action,
                onTap: () => _onQuickActionTap(action),
              );
            },
          ),

          // Nearby places
          if (_nearbyPlaces.isNotEmpty || _isLoadingNearby) ...[
            const SizedBox(height: 24),
            Row(
              children: [
                Icon(Iconsax.location, size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                const Text(
                  'Địa điểm gần đây',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_isLoadingNearby)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.primary,
                  ),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _nearbyPlaces.length,
                itemBuilder: (context, index) {
                  final place = _nearbyPlaces[index];
                  return _PlaceListTile(
                    place: place,
                    icon: Icons.location_on,
                    onTap: () => _selectPlace(place),
                    showDistance: true,
                    currentLocation: widget.currentLocation,
                  );
                },
              ),
          ],

          // Recent searches
          if (_recentSearches.isNotEmpty) ...[
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Tìm kiếm gần đây',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() => _recentSearches.clear());
                  },
                  child: const Text('Xóa'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _recentSearches.length,
              itemBuilder: (context, index) {
                final place = _recentSearches[index];
                return _PlaceListTile(
                  place: place,
                  icon: Iconsax.clock,
                  onTap: () => _selectPlace(place),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSearchResults() {
    if (_searchResults.isEmpty && !_isSearching) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Iconsax.search_normal,
              size: 64,
              color: Colors.grey[300],
            ),
            const SizedBox(height: 16),
            Text(
              'Không tìm thấy kết quả',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Thử tìm kiếm với từ khóa khác',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[400],
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _searchResults.length,
      itemBuilder: (context, index) {
        final place = _searchResults[index];
        return _PlaceListTile(
          place: place,
          icon: Icons.location_on,
          onTap: () => _selectPlace(place),
        );
      },
    );
  }
}

class _QuickAction {
  final IconData icon;
  final String label;
  final String query;

  _QuickAction({
    required this.icon,
    required this.label,
    required this.query,
  });
}

class _QuickActionButton extends StatelessWidget {
  final _QuickAction action;
  final VoidCallback onTap;

  const _QuickActionButton({
    required this.action,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              action.icon,
              color: AppColors.primary,
              size: 24,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            action.label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey[700],
            ),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _PlaceListTile extends StatelessWidget {
  final Place place;
  final IconData icon;
  final VoidCallback onTap;
  final bool showDistance;
  final LatLng? currentLocation;

  const _PlaceListTile({
    required this.place,
    required this.icon,
    required this.onTap,
    this.showDistance = false,
    this.currentLocation,
  });

  String _formatDistance(double meters) {
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(1)} km';
    }
    return '${meters.toInt()} m';
  }

  double? _calculateDistance() {
    if (!showDistance || currentLocation == null) return null;
    const distance = Distance();
    return distance.as(
      LengthUnit.Meter,
      currentLocation!,
      place.location,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dist = _calculateDistance();
    
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: AppColors.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    place.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (place.address != null) ...[
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (dist != null) ...[
                          Text(
                            _formatDistance(dist),
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            ' • ',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[400],
                            ),
                          ),
                        ],
                        Expanded(
                          child: Text(
                            place.address!,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[600],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              Iconsax.arrow_right_3,
              color: Colors.grey[400],
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}
