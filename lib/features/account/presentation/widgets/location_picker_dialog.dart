import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/services/geocoding_service.dart';
import '../../../../core/services/location_service.dart';
import '../../../../core/theme/app_colors.dart';

class MapPickResult {
  final LatLng point;
  final String? address;
  final String? district;
  const MapPickResult({required this.point, this.address, this.district});
}

/// Full map dialog to pick a delivery location by tapping or using GPS.
class LocationPickerDialog extends StatefulWidget {
  final LatLng? initial;
  final bool isBn;

  const LocationPickerDialog({super.key, this.initial, required this.isBn});

  @override
  State<LocationPickerDialog> createState() => _LocationPickerDialogState();
}

class _LocationPickerDialogState extends State<LocationPickerDialog> {
  static const LatLng _defaultCenter = LatLng(23.8103, 90.4125);

  final MapController _mapController = MapController();
  bool _mapReady = false;
  LatLng? _pin;
  String? _address;
  String? _district;
  bool _isLocating = false;
  bool _isResolving = false;
  int _token = 0;

  bool get _isBn => widget.isBn;

  @override
  void initState() {
    super.initState();
    _pin = widget.initial;
    if (_pin != null) {
      _resolve(_pin!);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _useCurrentLocation(silent: true);
      });
    }
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _resolve(LatLng point) async {
    final token = ++_token;
    setState(() => _isResolving = true);
    final result = await GeocodingService()
        .reverseGeocode(point.latitude, point.longitude);
    if (!mounted || token != _token) return;
    setState(() {
      _address = result.address;
      _district = result.district;
      _isResolving = false;
    });
  }

  void _setPin(LatLng point, {double? zoom}) {
    setState(() => _pin = point);
    if (_mapReady) {
      _mapController.move(point, zoom ?? _mapController.camera.zoom);
    }
    _resolve(point);
  }

  Future<void> _useCurrentLocation({bool silent = false}) async {
    setState(() => _isLocating = true);
    try {
      final position = await LocationService.getCurrentPosition();
      if (!mounted) return;
      _setPin(LatLng(position.latitude, position.longitude), zoom: 16);
    } on LocationException catch (e) {
      if (mounted && !silent) _toast(e.message(_isBn));
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message, style: GoogleFonts.outfit()),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.error,
        ),
      );
  }

  void _confirm() {
    final pin = _pin;
    if (pin == null) return;
    Navigator.pop(
      context,
      MapPickResult(point: pin, address: _address, district: _district),
    );
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.82;

    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: height,
        child: Scaffold(
          backgroundColor: Colors.white,
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 8, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isBn ? 'ম্যাপ থেকে অবস্থান বাছুন' : 'Pick Delivery Location',
                            style: GoogleFonts.outfit(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            _isBn
                                ? 'অবস্থান চিহ্নিত করতে ম্যাপে ট্যাপ করুন'
                                : 'Tap on the map to drop the pin',
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapController,
                      options: MapOptions(
                        initialCenter: _pin ?? _defaultCenter,
                        initialZoom: _pin != null ? 16 : 7,
                        minZoom: 4,
                        maxZoom: 18,
                        interactionOptions: const InteractionOptions(
                          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                        ),
                        onMapReady: () => _mapReady = true,
                        onTap: (_, point) => _setPin(point),
                      ),
                      children: [
                        TileLayer(
                          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.example.chashibhai',
                        ),
                        if (_pin != null)
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: _pin!,
                                width: 46,
                                height: 46,
                                alignment: Alignment.topCenter,
                                child: const Icon(
                                  Icons.location_on_rounded,
                                  color: AppColors.error,
                                  size: 46,
                                ),
                              ),
                            ],
                          ),
                        SimpleAttributionLayer(
                          builder: (_) => const Text('© OpenStreetMap contributors'),
                        ),
                      ],
                    ),
                    if (_isLocating)
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const SizedBox(
                                width: 12,
                                height: 12,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _isBn ? 'অবস্থান খোঁজা হচ্ছে...' : 'Locating...',
                                style: GoogleFonts.outfit(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Positioned(
                      right: 12,
                      bottom: 28,
                      child: FloatingActionButton.small(
                        heroTag: 'picker_my_location',
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primary,
                        onPressed: _isLocating ? null : () => _useCurrentLocation(),
                        child: const Icon(Icons.my_location_rounded),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFE8ECEA))),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.place_outlined, size: 18, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _pin == null
                                ? (_isBn ? 'কোনো অবস্থান বাছা হয়নি' : 'No location selected yet')
                                : _isResolving
                                    ? (_isBn ? 'ঠিকানা খোঁজা হচ্ছে...' : 'Finding address...')
                                    : [
                                        if (_district != null) _district!,
                                        _address ??
                                            '${_pin!.latitude.toStringAsFixed(5)}, ${_pin!.longitude.toStringAsFixed(5)}',
                                      ].join(' • '),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 12.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: _pin == null ? null : _confirm,
                        icon: const Icon(Icons.check_rounded, size: 20),
                        label: Text(
                          _isBn ? 'এই অবস্থান নিশ্চিত করুন' : 'Confirm Location',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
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
    );
  }
}
