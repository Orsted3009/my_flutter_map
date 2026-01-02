import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

class AppColors {
  AppColors._();
  
  // Google Maps colors
  static const Color primary = Color(0xFF4285F4); // Google Blue
  static const Color secondary = Color(0xFF34A853); // Google Green
  static const Color warning = Color(0xFFFBBC05); // Google Yellow
  static const Color error = Color(0xFFEA4335); // Google Red
  static const Color red = Color(0xFFEA4335); // Alias for error
  static const Color green = Color(0xFF34A853); // Alias for secondary
  
  // UI colors
  static const Color background = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFF8F9FA);
  static const Color surfaceVariant = Color(0xFFE8EAED);
  static const Color textPrimary = Color(0xFF202124);
  static const Color textSecondary = Color(0xFF5F6368);
  static const Color textHint = Color(0xFF9AA0A6);
  static const Color divider = Color(0xFFDADCE0);
  static const Color shadow = Color(0x1A000000);
  
  // Map marker colors
  static const Color markerRed = Color(0xFFEA4335);
  static const Color markerBlue = Color(0xFF4285F4);
  static const Color markerGreen = Color(0xFF34A853);
  static const Color markerOrange = Color(0xFFFA7B17);
  static const Color markerPurple = Color(0xFFA142F4);
  
  // Route colors
  static const Color routeColor = Color(0xFF4285F4); // Default route color
  static const Color routeDriving = Color(0xFF4285F4);
  static const Color routeWalking = Color(0xFF5F6368);
  static const Color routeBiking = Color(0xFF34A853);
}

class AppConfig {
  AppConfig._();
  
  // Default location (Ho Chi Minh City, Vietnam)
  static const double defaultLatitude = 10.8231;
  static const double defaultLongitude = 106.6297;
  static final LatLng defaultLocation = LatLng(defaultLatitude, defaultLongitude);
  
  // Map settings
  static const double defaultZoom = 15.0;
  static const double minZoom = 3.0;
  static const double maxZoom = 19.0;
  
  // Search radius (meters)
  static const int searchRadius = 50000;
  
  // OSRM API for routing (free, no API key needed)
  static const String osrmBaseUrl = 'https://router.project-osrm.org';
  
  // Nominatim API for geocoding (free, no API key needed)
  static const String nominatimBaseUrl = 'https://nominatim.openstreetmap.org';
}
