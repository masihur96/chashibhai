import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/services/geocoding_service.dart';
import '../../../../core/services/upload_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/localization.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../account/presentation/state/app_state_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();

  late final TextEditingController _nameController;
  late final TextEditingController _districtController;
  late final TextEditingController _addressController;
  late final TextEditingController _latitudeController;
  late final TextEditingController _longitudeController;

  String _avatarUrl = '';
  Uint8List? _localAvatarBytes;
  String? _localAvatarPath;

  // Snapshot of initial values for dirty-state detection
  late final String _initialName;
  late final String _initialDistrict;
  late final String _initialAddress;
  late final String _initialLatitude;
  late final String _initialLongitude;
  late final String _initialAvatarUrl;

  bool _isUploadingAvatar = false;
  bool _isResolvingCoordinates = false;
  bool _isSaving = false;

  // Map state
  final MapController _mapController = MapController();
  static const LatLng _defaultCenter = LatLng(23.8103, 90.4125); // Dhaka
  LatLng? _pin;
  bool _mapReady = false;
  bool _syncingCoords = false;
  bool _isLocating = false;
  bool _isReverseGeocoding = false;
  int _reverseToken = 0;

  static const List<String> _featuredDistricts = [
    'Dhaka',
    'Gazipur',
    'Bogura',
    'Rajshahi',
    'Chattogram',
    'Sylhet',
    'Khulna',
    'Rangpur',
    'Mymensingh',
    'Cumilla',
    'Jashore',
    'Dinajpur',
  ];

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().currentUser;

    _initialName =
        (user?.name.isNotEmpty == true && user!.name != 'User') ? user.name : '';
    _initialDistrict = user?.district?.trim() ?? '';
    _initialAddress = user?.address?.trim() ?? '';
    _initialLatitude =
        user?.latitude != null ? user!.latitude!.toStringAsFixed(4) : '';
    _initialLongitude =
        user?.longitude != null ? user!.longitude!.toStringAsFixed(4) : '';
    _initialAvatarUrl = user?.avatarUrl?.trim() ?? '';

    _avatarUrl = _initialAvatarUrl;
    _nameController = TextEditingController(text: _initialName);
    _districtController = TextEditingController(text: _initialDistrict);
    _addressController = TextEditingController(text: _initialAddress);
    _latitudeController = TextEditingController(text: _initialLatitude);
    _longitudeController = TextEditingController(text: _initialLongitude);

    void onFieldChanged() {
      if (mounted) setState(() {});
    }

    _nameController.addListener(onFieldChanged);
    _districtController.addListener(onFieldChanged);
    _addressController.addListener(onFieldChanged);
    _latitudeController.addListener(onFieldChanged);
    _longitudeController.addListener(onFieldChanged);
    _latitudeController.addListener(_onCoordsTyped);
    _longitudeController.addListener(_onCoordsTyped);

    final savedLat = double.tryParse(_initialLatitude);
    final savedLng = double.tryParse(_initialLongitude);
    if (savedLat != null && savedLng != null) {
      _pin = LatLng(savedLat, savedLng);
    } else {
      // No saved position: start at the device's current location.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _locateCurrent(initial: true);
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _districtController.dispose();
    _addressController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges {
    return _nameController.text.trim() != _initialName ||
        _districtController.text.trim() != _initialDistrict ||
        _addressController.text.trim() != _initialAddress ||
        _latitudeController.text.trim() != _initialLatitude ||
        _longitudeController.text.trim() != _initialLongitude ||
        _avatarUrl.trim() != _initialAvatarUrl ||
        _localAvatarBytes != null;
  }

  double? get _parsedLatitude {
    final text = _latitudeController.text.trim();
    if (text.isEmpty) return null;
    final val = double.tryParse(text);
    if (val == null || val < -90 || val > 90) return null;
    return val;
  }

  double? get _parsedLongitude {
    final text = _longitudeController.text.trim();
    if (text.isEmpty) return null;
    final val = double.tryParse(text);
    if (val == null || val < -180 || val > 180) return null;
    return val;
  }

  // ─── Image Picking & Upload ──────────────────────────────────────────────────

  Future<void> _pickAndUploadImage(ImageSource source, bool isBn) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (file == null) return;

      final uploadItem = await UploadFileItem.fromXFile(file);

      if (!mounted) return;
      setState(() {
        _localAvatarBytes = uploadItem.bytes;
        _localAvatarPath = file.path;
        _isUploadingAvatar = true;
      });

      final authProvider = context.read<AuthProvider>();
      String? token = authProvider.token;
      if (token == null || token.isEmpty) {
        token = await StorageService().getAccessToken();
      }

      final urls = await UploadService().uploadFiles(
        items: [uploadItem],
        token: token,
      );

      if (!mounted) return;

      if (urls.isNotEmpty) {
        setState(() {
          _avatarUrl = urls.first;
          _isUploadingAvatar = false;
        });

        _showSnackBar(
          message: isBn
              ? 'প্রোফাইল ছবি সফলভাবে আপলোড হয়েছে'
              : 'Profile photo uploaded successfully',
          icon: Icons.check_circle_outline_rounded,
          color: AppColors.primary,
        );
      } else {
        setState(() => _isUploadingAvatar = false);
        _showSnackBar(
          message: isBn
              ? 'আপলোড হয়েছে কিন্তু ছবির লিংক পাওয়া যায়নি'
              : 'Upload succeeded, but no image URL was returned.',
          icon: Icons.warning_amber_rounded,
          color: AppColors.warning,
        );
      }
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
        _showSnackBar(
          message: isBn
              ? 'ক্যামেরা বা গ্যালারি অ্যাক্সেস করা যায়নি: ${e.message ?? ''}'
              : 'Could not access camera/gallery: ${e.message ?? ''}',
          icon: Icons.error_outline_rounded,
          color: AppColors.error,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isUploadingAvatar = false);
        final err = e.toString().replaceFirst('Exception: ', '');
        _showSnackBar(
          message: isBn ? 'ছবি আপলোড ব্যর্থ হয়েছে: $err' : 'Failed to upload photo: $err',
          icon: Icons.error_outline_rounded,
          color: AppColors.error,
        );
      }
    }
  }

  void _showPhotoOptionsSheet(bool isBn) {
    final hasPhoto = _avatarUrl.isNotEmpty || _localAvatarBytes != null;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  isBn ? 'প্রোফাইল ছবি পরিবর্তন করুন' : 'Change Profile Photo',
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isBn
                      ? 'আপনার অ্যাকাউন্টের জন্য একটি স্পষ্ট ছবি নির্বাচন করুন'
                      : 'Choose how you want to update your avatar',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                _buildSheetOptionTile(
                  icon: Icons.camera_alt_rounded,
                  iconColor: AppColors.primary,
                  iconBg: const Color(0xFFE8F5E9),
                  title: isBn ? 'ক্যামেরা দিয়ে তুলুন' : 'Take Photo',
                  subtitle: isBn
                      ? 'নতুন ছবি তুলে সরাসরি আপলোড করুন'
                      : 'Capture a photo with your camera',
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickAndUploadImage(ImageSource.camera, isBn);
                  },
                ),
                const SizedBox(height: 10),
                _buildSheetOptionTile(
                  icon: Icons.photo_library_rounded,
                  iconColor: const Color(0xFF0284C7),
                  iconBg: const Color(0xFFE0F2FE),
                  title: isBn ? 'গ্যালারি থেকে বাছাই করুন' : 'Choose from Gallery',
                  subtitle: isBn
                      ? 'ডিভাইস থেকে বিদ্যমান ছবি নির্বাচন করুন'
                      : 'Select an image from your device',
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickAndUploadImage(ImageSource.gallery, isBn);
                  },
                ),
                const SizedBox(height: 10),
                _buildSheetOptionTile(
                  icon: Icons.link_rounded,
                  iconColor: const Color(0xFFD97706),
                  iconBg: const Color(0xFFFEF3C7),
                  title: isBn ? 'ছবির URL যুক্ত করুন' : 'Use Image URL',
                  subtitle: isBn
                      ? 'একটি সরাসরি ছবির ওয়েব লিংক দিন'
                      : 'Paste a direct web image link',
                  onTap: () {
                    Navigator.pop(ctx);
                    _showUrlInputDialog(isBn);
                  },
                ),
                if (hasPhoto) ...[
                  const SizedBox(height: 10),
                  _buildSheetOptionTile(
                    icon: Icons.delete_outline_rounded,
                    iconColor: AppColors.error,
                    iconBg: const Color(0xFFFEE2E2),
                    title: isBn ? 'বর্তমান ছবি সরান' : 'Remove Photo',
                    subtitle: isBn
                        ? 'প্রোফাইল ছবি মুছে প্রাথমিক অক্ষর দেখান'
                        : 'Clear current avatar preview',
                    onTap: () {
                      Navigator.pop(ctx);
                      setState(() {
                        _avatarUrl = '';
                        _localAvatarBytes = null;
                        _localAvatarPath = null;
                      });
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSheetOptionTile({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: const Color(0xFFF8FAF9),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE9EEEC)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: iconColor, size: 21),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.outfit(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }

  void _showUrlInputDialog(bool isBn) {
    final tempController = TextEditingController(text: _avatarUrl);
    String? errorText;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final previewUrl = tempController.text.trim();
          final isValidPreview = previewUrl.startsWith('http://') ||
              previewUrl.startsWith('https://');

          return AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              isBn ? 'ছবির URL যুক্ত করুন' : 'Profile Image URL',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: AppColors.textPrimary,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isValidPreview)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: ClipOval(
                      child: Image.network(
                        previewUrl,
                        width: 68,
                        height: 68,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          width: 68,
                          height: 68,
                          color: const Color(0xFFF3F4F6),
                          child: const Icon(
                            Icons.broken_image_outlined,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ),
                  ),
                TextField(
                  controller: tempController,
                  keyboardType: TextInputType.url,
                  onChanged: (_) => setDialogState(() => errorText = null),
                  style: GoogleFonts.outfit(fontSize: 14),
                  decoration: InputDecoration(
                    labelText: isBn ? 'ইমেজ URL' : 'Image URL',
                    hintText: 'https://cdn.example.com/avatar.jpg',
                    errorText: errorText,
                    prefixIcon: const Icon(Icons.link_rounded, color: AppColors.primary),
                    filled: true,
                    fillColor: const Color(0xFFF8FAF9),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8E4)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFE2E8E4)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
                    ),
                  ),
                ),
              ],
            ),
            actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  isBn ? 'বাতিল' : 'Cancel',
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                ),
                onPressed: () {
                  final raw = tempController.text.trim();
                  if (raw.isEmpty) {
                    setDialogState(() {
                      errorText = isBn
                          ? 'অনুগ্রহ করে একটি URL দিন'
                          : 'Please enter an image URL';
                    });
                    return;
                  }
                  final parsed = Uri.tryParse(raw);
                  if (parsed == null ||
                      (!parsed.isScheme('http') && !parsed.isScheme('https')) ||
                      parsed.host.isEmpty) {
                    setDialogState(() {
                      errorText = isBn
                          ? 'সঠিক http/https URL দিন'
                          : 'Enter a valid http or https URL';
                    });
                    return;
                  }
                  setState(() {
                    _avatarUrl = raw;
                    _localAvatarBytes = null;
                    _localAvatarPath = null;
                  });
                  Navigator.pop(ctx);
                },
                child: Text(
                  isBn ? 'প্রয়োগ করুন' : 'Apply',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ─── Searchable District Picker ──────────────────────────────────────────────

  void _showDistrictPicker(bool isBn) {
    final searchController = TextEditingController();
    final allDistricts = GeocodingService.bangladeshDistricts.keys.toList()..sort();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final query = searchController.text.trim().toLowerCase();
            final filtered = query.isEmpty
                ? allDistricts
                : allDistricts
                    .where((d) => d.toLowerCase().contains(query))
                    .toList();

            return DraggableScrollableSheet(
              initialChildSize: 0.7,
              minChildSize: 0.45,
              maxChildSize: 0.9,
              expand: false,
              builder: (_, scrollController) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        isBn ? 'জেলা নির্বাচন করুন' : 'Select District',
                        style: GoogleFonts.outfit(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: searchController,
                        onChanged: (_) => setSheetState(() {}),
                        style: GoogleFonts.outfit(fontSize: 14),
                        decoration: InputDecoration(
                          hintText: isBn ? 'জেলা খুঁজুন...' : 'Search districts...',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: AppColors.textSecondary,
                            size: 20,
                          ),
                          suffixIcon: query.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () {
                                    searchController.clear();
                                    setSheetState(() {});
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: const Color(0xFFF5F7F6),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: filtered.isEmpty
                            ? Center(
                                child: Text(
                                  isBn ? 'কোনো জেলা পাওয়া যায়নি' : 'No district found',
                                  style: GoogleFonts.outfit(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                controller: scrollController,
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) => const Divider(
                                  height: 1,
                                  color: Color(0xFFF0F2F1),
                                ),
                                itemBuilder: (_, index) {
                                  final district = filtered[index];
                                  final isSelected =
                                      _districtController.text.trim().toLowerCase() ==
                                          district.toLowerCase();
                                  return ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    leading: Icon(
                                      Icons.location_on_outlined,
                                      size: 20,
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.textSecondary,
                                    ),
                                    title: Text(
                                      district,
                                      style: GoogleFonts.outfit(
                                        fontSize: 15,
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: isSelected
                                            ? AppColors.primary
                                            : AppColors.textPrimary,
                                      ),
                                    ),
                                    trailing: isSelected
                                        ? const Icon(
                                            Icons.check_circle_rounded,
                                            color: AppColors.primary,
                                            size: 20,
                                          )
                                        : null,
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      _selectDistrict(district);
                                    },
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  void _selectDistrict(String district) {
    setState(() => _districtController.text = district);
    final coords = GeocodingService().getDistrictCoordinates(district);
    if (coords != null) {
      _setPin(
        LatLng(coords['latitude']!, coords['longitude']!),
        reverse: false,
        zoom: 11,
      );
    }
  }

  // ─── Map & Current Location ──────────────────────────────────────────────────

  void _onCoordsTyped() {
    if (_syncingCoords) return;
    final lat = _parsedLatitude;
    final lng = _parsedLongitude;
    if (lat == null || lng == null) return;
    final point = LatLng(lat, lng);
    setState(() => _pin = point);
    if (_mapReady) {
      _mapController.move(point, _mapController.camera.zoom);
    }
  }

  /// Places the pin, syncs lat/lng fields and optionally fills district/address.
  Future<void> _setPin(
    LatLng point, {
    bool reverse = true,
    bool overwrite = true,
    double zoom = 15,
  }) async {
    _syncingCoords = true;
    setState(() {
      _pin = point;
      _latitudeController.text = point.latitude.toStringAsFixed(6);
      _longitudeController.text = point.longitude.toStringAsFixed(6);
    });
    _syncingCoords = false;

    if (_mapReady) _mapController.move(point, zoom);
    if (!reverse) return;

    final token = ++_reverseToken;
    setState(() => _isReverseGeocoding = true);
    final result = await GeocodingService()
        .reverseGeocode(point.latitude, point.longitude);
    if (!mounted || token != _reverseToken) return;

    setState(() {
      _isReverseGeocoding = false;
      if (result.district != null &&
          (overwrite || _districtController.text.trim().isEmpty)) {
        _districtController.text = result.district!;
      }
      if (result.address != null &&
          (overwrite || _addressController.text.trim().isEmpty)) {
        _addressController.text = result.address!;
      }
    });
  }

  Future<void> _locateCurrent({bool initial = false}) async {
    final isBn = context.read<AppStateProvider>().appLocale == 'bn';
    setState(() => _isLocating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (!initial) {
          _showSnackBar(
            message: isBn ? 'লোকেশন সার্ভিস চালু করুন' : 'Please turn on location services',
            icon: Icons.location_off_outlined,
            color: AppColors.warning,
          );
        }
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!initial) {
          _showSnackBar(
            message: isBn
                ? 'লোকেশন অনুমতি দেওয়া হয়নি। সেটিংস থেকে অনুমতি দিন।'
                : 'Location permission denied. Enable it in app settings.',
            icon: Icons.location_disabled_outlined,
            color: AppColors.warning,
          );
        }
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      // On first open only fill empty fields; on button press overwrite.
      await _setPin(
        LatLng(position.latitude, position.longitude),
        overwrite: !initial,
      );
    } catch (_) {
      if (mounted && !initial) {
        _showSnackBar(
          message: isBn
              ? 'বর্তমান অবস্থান পাওয়া যায়নি'
              : 'Could not get your current location',
          icon: Icons.error_outline_rounded,
          color: AppColors.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  Widget _buildMap(bool isBn) {
    final center = _pin ?? _defaultCenter;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 240,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8E4)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: center,
                    initialZoom: _pin != null ? 15 : 7,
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
                            width: 44,
                            height: 44,
                            alignment: Alignment.topCenter,
                            child: const Icon(
                              Icons.location_on_rounded,
                              color: AppColors.error,
                              size: 44,
                            ),
                          ),
                        ],
                      ),
                    SimpleAttributionLayer(
                      builder: (_) => const Text('© OpenStreetMap contributors'),
                    ),
                  ],
                ),
                if (_isLocating || _isReverseGeocoding)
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
                            _isLocating
                                ? (isBn ? 'অবস্থান খোঁজা হচ্ছে...' : 'Locating...')
                                : (isBn ? 'ঠিকানা খোঁজা হচ্ছে...' : 'Finding address...'),
                            style: GoogleFonts.outfit(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Positioned(
                  right: 10,
                  bottom: 26,
                  child: Material(
                    color: Colors.white,
                    elevation: 3,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _isLocating ? null : () => _locateCurrent(),
                      child: const Padding(
                        padding: EdgeInsets.all(10),
                        child: Icon(
                          Icons.my_location_rounded,
                          color: AppColors.primary,
                          size: 22,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(Icons.touch_app_outlined, size: 14, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                isBn
                    ? 'মানচিত্রে ট্যাপ করে অবস্থান বেছে নিন — জেলা, ঠিকানা ও স্থানাঙ্ক স্বয়ংক্রিয়ভাবে পূরণ হবে'
                    : 'Tap the map to set your location — district, address and coordinates fill in automatically',
                style: GoogleFonts.outfit(fontSize: 11.5, color: AppColors.textSecondary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  // ─── Coordinate Auto-fill from Address / District ────────────────────────────

  Future<void> _autoFillCoordinates(bool isBn) async {
    final address = _addressController.text.trim();
    final district = _districtController.text.trim();

    if (address.isEmpty && district.isEmpty) {
      _showSnackBar(
        message: isBn
            ? 'স্থানাঙ্ক নির্ণয় করতে আগে জেলা বা ঠিকানা লিখুন'
            : 'Enter your district or address first to detect coordinates',
        icon: Icons.info_outline_rounded,
        color: AppColors.info,
      );
      return;
    }

    setState(() => _isResolvingCoordinates = true);

    final coords = await GeocodingService().getCoordinatesFromAddress(
      address,
      district: district,
    );

    if (!mounted) return;
    setState(() => _isResolvingCoordinates = false);

    if (coords != null) {
      await _setPin(
        LatLng(coords['latitude']!, coords['longitude']!),
        reverse: false,
      );
      if (!mounted) return;
      _showSnackBar(
        message: isBn
            ? 'অবস্থানের স্থানাঙ্ক সফলভাবে যুক্ত হয়েছে'
            : 'Location coordinates filled automatically',
        icon: Icons.my_location_rounded,
        color: AppColors.primary,
      );
    } else {
      _showSnackBar(
        message: isBn
            ? 'এই ঠিকানার স্থানাঙ্ক পাওয়া যায়নি। অনুগ্রহ করে হাতে লিখুন।'
            : 'Could not resolve coordinates for this address. You can enter them manually.',
        icon: Icons.location_off_outlined,
        color: AppColors.warning,
      );
    }
  }

  // ─── Save Profile (PATCH /api/v1/users/profile) ──────────────────────────────

  Future<void> _saveProfile(bool isBn) async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_isUploadingAvatar) {
      _showSnackBar(
        message: isBn
            ? 'ছবি আপলোড সম্পন্ন হওয়া পর্যন্ত অপেক্ষা করুন...'
            : 'Please wait for photo upload to finish...',
        icon: Icons.hourglass_top_rounded,
        color: AppColors.warning,
      );
      return;
    }

    final latText = _latitudeController.text.trim();
    final lngText = _longitudeController.text.trim();
    final double? latitude = latText.isNotEmpty ? double.tryParse(latText) : null;
    final double? longitude = lngText.isNotEmpty ? double.tryParse(lngText) : null;

    setState(() => _isSaving = true);

    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.updateProfile(
      name: _nameController.text.trim(),
      avatarUrl: _avatarUrl.trim(),
      district: _districtController.text.trim(),
      address: _addressController.text.trim(),
      latitude: latitude,
      longitude: longitude,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (success) {
      _showSnackBar(
        message: isBn
            ? 'প্রোফাইল সফলভাবে আপডেট হয়েছে!'
            : 'Profile updated successfully!',
        icon: Icons.check_circle_outline_rounded,
        color: AppColors.primary,
      );
      Navigator.pop(context, true);
    } else {
      final error = authProvider.errorMessage ??
          (isBn
              ? 'প্রোফাইল আপডেট করতে ব্যর্থ হয়েছে। আবার চেষ্টা করুন।'
              : 'Failed to update profile. Please try again.');
      _showSnackBar(
        message: error,
        icon: Icons.error_outline_rounded,
        color: AppColors.error,
        durationSeconds: 4,
      );
    }
  }

  Future<void> _handleBackNavigation(bool isBn) async {
    if (!_hasUnsavedChanges || _isSaving) {
      Navigator.pop(context);
      return;
    }

    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          isBn ? 'অসংরক্ষিত পরিবর্তন' : 'Discard Changes?',
          style: GoogleFonts.outfit(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        content: Text(
          isBn
              ? 'আপনার করা পরিবর্তনগুলো এখনো সংরক্ষণ করা হয়নি। আপনি কি বের হতে চান?'
              : 'You have unsaved profile changes. Are you sure you want to leave without saving?',
          style: GoogleFonts.outfit(fontSize: 14, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              isBn ? 'থাকুন' : 'Keep Editing',
              style: GoogleFonts.outfit(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              isBn ? 'বাতিল করুন' : 'Discard',
              style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    if (discard == true && mounted) {
      Navigator.pop(context);
    }
  }

  void _showSnackBar({
    required String message,
    required IconData icon,
    required Color color,
    int durationSeconds = 2,
  }) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(icon, color: Colors.white, size: 19),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.w500,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: Duration(seconds: durationSeconds),
        ),
      );
  }

  // ─── Build UI ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final languageCode = context.watch<AppStateProvider>().appLocale;
    final isBn = languageCode == 'bn';
    final user = context.watch<AuthProvider>().currentUser;

    return PopScope(
      canPop: !_hasUnsavedChanges || _isSaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackNavigation(isBn);
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: const Color(0xFFF4F6F5),
          body: Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    _buildSliverAppBar(languageCode, isBn),
                    SliverToBoxAdapter(
                      child: _buildProfileHeroHeader(user, languageCode, isBn),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
                      sliver: SliverToBoxAdapter(
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildPersonalInfoCard(isBn),
                              const SizedBox(height: 16),
                              _buildLocationCard(isBn),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _buildStickyBottomBar(languageCode, isBn),
            ],
          ),
        ),
      ),
    );
  }

  // ─── App Bar & Hero Header ───────────────────────────────────────────────────

  Widget _buildSliverAppBar(String languageCode, bool isBn) {
    return SliverAppBar(
      pinned: true,
      elevation: 0,
      scrolledUnderElevation: 1,
      backgroundColor: const Color(0xFF1B5E20),
      foregroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        tooltip: isBn ? 'পেছনে' : 'Back',
        onPressed: () => _handleBackNavigation(isBn),
      ),
      centerTitle: true,
      title: Text(
        'edit_profile'.tr(languageCode),
        style: GoogleFonts.outfit(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _buildProfileHeroHeader(
    AppUser? user,
    String languageCode,
    bool isBn,
  ) {
    final displayName = _nameController.text.trim();
    final phone = user?.phone ?? '';
    final roleLabel = switch (user?.role) {
      UserRole.farmer => 'farmer'.tr(languageCode),
      UserRole.admin => 'Admin',
      _ => 'buyer'.tr(languageCode),
    };

    ImageProvider? imageProvider;
    if (_localAvatarBytes != null && _localAvatarBytes!.isNotEmpty) {
      imageProvider = MemoryImage(_localAvatarBytes!);
    } else if (_localAvatarPath != null && _localAvatarPath!.isNotEmpty) {
      imageProvider = FileImage(File(_localAvatarPath!));
    } else if (_avatarUrl.trim().isNotEmpty) {
      imageProvider = NetworkImage(_avatarUrl.trim());
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 26),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF1B5E20),
            Color(0xFF256F2B),
            Color(0xFF2E7D32),
          ],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: _isUploadingAvatar ? null : () => _showPhotoOptionsSheet(isBn),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 102,
                  height: 102,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    color: Colors.white.withValues(alpha: 0.18),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: imageProvider != null
                        ? Image(
                            image: imageProvider,
                            fit: BoxFit.cover,
                            width: 102,
                            height: 102,
                            errorBuilder: (_, __, ___) =>
                                _buildFallbackInitial(displayName, user),
                          )
                        : _buildFallbackInitial(displayName, user),
                  ),
                ),
                if (_isUploadingAvatar)
                  Container(
                    width: 102,
                    height: 102,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withValues(alpha: 0.55),
                    ),
                    child: const Center(
                      child: SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.8,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.22),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.camera_alt_rounded,
                      size: 17,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            displayName.isNotEmpty
                ? displayName
                : (user?.name ?? (isBn ? 'আপনার নাম' : 'Your Name')),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              if (phone.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 12,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        phone,
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      user?.isVerified == true
                          ? Icons.verified_rounded
                          : Icons.person_outline_rounded,
                      size: 12,
                      color: user?.isVerified == true
                          ? const Color(0xFF6EE7B7)
                          : Colors.white.withValues(alpha: 0.9),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      roleLabel,
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_isUploadingAvatar)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                isBn ? 'ছবি আপলোড হচ্ছে...' : 'Uploading photo...',
                style: GoogleFonts.outfit(
                  fontSize: 12,
                  color: const Color(0xFFFEF08A),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFallbackInitial(String displayName, AppUser? user) {
    final initial = displayName.isNotEmpty
        ? displayName[0].toUpperCase()
        : (user?.name.isNotEmpty == true ? user!.name[0].toUpperCase() : 'U');

    return Container(
      color: Colors.white,
      child: Center(
        child: Text(
          initial,
          style: GoogleFonts.outfit(
            fontSize: 38,
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }

  // ─── Section 1: Personal Information ─────────────────────────────────────────

  Widget _buildPersonalInfoCard(bool isBn) {
    return _buildSectionCard(
      icon: Icons.badge_outlined,
      title: isBn ? 'ব্যক্তিগত তথ্য' : 'Personal Information',
      subtitle: isBn
          ? 'ক্রেতা ও কৃষকদের কাছে আপনার প্রদর্শিত নাম'
          : 'Your public display name across the marketplace',
      child: _buildTextField(
        controller: _nameController,
        label: isBn ? 'পুরো নাম *' : 'Full Name *',
        hintText: isBn ? 'যেমন: রফিক আহমেদ' : 'e.g. Rafiq Ahmed',
        icon: Icons.person_outline_rounded,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        suffixIcon: _nameController.text.isNotEmpty
            ? IconButton(
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: Colors.grey.shade500,
                ),
                onPressed: () => _nameController.clear(),
              )
            : null,
        validator: (v) {
          if (v == null || v.trim().isEmpty) {
            return isBn ? 'অনুগ্রহ করে আপনার নাম লিখুন' : 'Please enter your full name';
          }
          if (v.trim().length < 2) {
            return isBn
                ? 'নাম কমপক্ষে ২ অক্ষরের হতে হবে'
                : 'Name must be at least 2 characters';
          }
          return null;
        },
      ),
    );
  }

  // ─── Section 2: Location & Coordinates ───────────────────────────────────────

  Widget _buildLocationCard(bool isBn) {
    final validLat = _parsedLatitude;
    final validLng = _parsedLongitude;
    final hasValidCoords = validLat != null && validLng != null;

    return _buildSectionCard(
      icon: Icons.location_on_outlined,
      title: isBn ? 'অবস্থান ও ঠিকানা' : 'Location & Address',
      subtitle: isBn
          ? 'ডেলিভারি ও নিকটবর্তী ট্রেডের জন্য আপনার জেলা ও ঠিকানা'
          : 'Used for local deliveries and regional marketplace matching',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildMap(isBn),

          // 1. District Field + Searchable 64-District Picker
          _buildTextField(
            controller: _districtController,
            label: isBn ? 'জেলা *' : 'District *',
            hintText: isBn ? 'ম্যাপ থেকে স্বয়ংক্রিয় বা তালিকা থেকে বাছুন' : 'Auto-filled from map or pick from list',
            icon: Icons.location_city_rounded,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            suffixIcon: IconButton(
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppColors.primary,
                size: 24,
              ),
              tooltip: isBn ? 'জেলা তালিকা দেখুন' : 'Browse districts',
              onPressed: () => _showDistrictPicker(isBn),
            ),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? (isBn ? 'অনুগ্রহ করে আপনার জেলা নির্বাচন করুন' : 'Please enter or select your district')
                : null,
          ),
          const SizedBox(height: 10),

          // Quick Popular District Chips
          SizedBox(
            height: 32,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _featuredDistricts.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, index) {
                final district = _featuredDistricts[index];
                final isSelected =
                    _districtController.text.trim().toLowerCase() ==
                        district.toLowerCase();
                return InkWell(
                  onTap: () => _selectDistrict(district),
                  borderRadius: BorderRadius.circular(16),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primary
                          : const Color(0xFFF2F5F3),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : const Color(0xFFE1E8E4),
                      ),
                    ),
                    child: Text(
                      district,
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected
                            ? Colors.white
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),

          // 2. Full Address
          _buildTextField(
            controller: _addressController,
            label: isBn ? 'পূর্ণ ঠিকানা' : 'Full Address',
            hintText: isBn
                ? 'বাড়ি/সড়ক, এলাকা, উপজেলা, জেলা'
                : 'House/Road, Area, Upazila, District',
            icon: Icons.home_outlined,
            minLines: 2,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 18),

          // 3. GPS Coordinates Sub-header + Auto-fill Action
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isBn ? 'জিপিএস স্থানাঙ্ক' : 'GPS Coordinates',
                      style: GoogleFonts.outfit(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      isBn
                          ? 'মানচিত্রে সঠিক অবস্থান চিহ্নিত করতে'
                          : 'Optional precise map pin for pickup & delivery',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _isResolvingCoordinates
                    ? null
                    : () => _autoFillCoordinates(isBn),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  side: BorderSide(
                    color: AppColors.primary.withValues(alpha: 0.35),
                  ),
                  backgroundColor: AppColors.primary.withValues(alpha: 0.05),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                icon: _isResolvingCoordinates
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.primary,
                        ),
                      )
                    : const Icon(Icons.my_location_rounded, size: 14),
                label: Text(
                  isBn ? 'ম্যাপে খুঁজুন' : 'Find on map',
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Paired Latitude & Longitude Inputs
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _buildTextField(
                  controller: _latitudeController,
                  label: isBn ? 'অক্ষাংশ (Lat)' : 'Latitude',
                  hintText: '24.8465',
                  icon: Icons.explore_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[-0-9.]')),
                  ],
                  textInputAction: TextInputAction.next,
                  validator: (v) {
                    final text = (v ?? '').trim();
                    final other = _longitudeController.text.trim();
                    if (text.isEmpty && other.isEmpty) return null;
                    if (text.isEmpty && other.isNotEmpty) {
                      return isBn ? 'অক্ষাংশ দিন' : 'Required';
                    }
                    final val = double.tryParse(text);
                    if (val == null || val < -90 || val > 90) {
                      return isBn ? '-৯০ থেকে ৯০' : '-90 to 90';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  controller: _longitudeController,
                  label: isBn ? 'দ্রাঘিমাংশ (Lng)' : 'Longitude',
                  hintText: '89.3773',
                  icon: Icons.public_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[-0-9.]')),
                  ],
                  textInputAction: TextInputAction.done,
                  validator: (v) {
                    final text = (v ?? '').trim();
                    final other = _latitudeController.text.trim();
                    if (text.isEmpty && other.isEmpty) return null;
                    if (text.isEmpty && other.isNotEmpty) {
                      return isBn ? 'দ্রাঘিমাংশ দিন' : 'Required';
                    }
                    final val = double.tryParse(text);
                    if (val == null || val < -180 || val > 180) {
                      return isBn ? '-১৮০ থেকে ১৮০' : '-180 to 180';
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),

          if (hasValidCoords) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F9F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.pin_drop_rounded,
                    size: 15,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${validLat.abs().toStringAsFixed(4)}° ${validLat >= 0 ? 'N' : 'S'}, '
                      '${validLng.abs().toStringAsFixed(4)}° ${validLng >= 0 ? 'E' : 'W'}',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _latitudeController.clear();
                        _longitudeController.clear();
                      });
                    },
                    child: Text(
                      isBn ? 'মুছুন' : 'Clear',
                      style: GoogleFonts.outfit(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ─── Reusable Styled Section Card & Text Field ───────────────────────────────

  Widget _buildSectionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE6ECE8)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppColors.primary, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.outfit(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: Color(0xFFF0F2F1)),
          ),
          child,
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hintText,
    Widget? suffixIcon,
    int minLines = 1,
    int maxLines = 1,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    TextInputAction? textInputAction,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      minLines: minLines,
      maxLines: maxLines,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      textInputAction: textInputAction,
      inputFormatters: inputFormatters,
      validator: validator,
      style: GoogleFonts.outfit(
        fontSize: 14.5,
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        alignLabelWithHint: maxLines > 1,
        prefixIcon: Padding(
          padding: EdgeInsets.only(bottom: maxLines > 1 ? 18 : 0),
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: const Color(0xFFF9FBFA),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        labelStyle: GoogleFonts.outfit(
          color: AppColors.textSecondary,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        hintStyle: GoogleFonts.outfit(
          color: Colors.grey.shade400,
          fontSize: 13.5,
        ),
        errorStyle: GoogleFonts.outfit(
          fontSize: 11.5,
          color: AppColors.error,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8E4)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8E4)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.error, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.error, width: 1.6),
        ),
      ),
    );
  }

  // ─── Sticky Bottom Save Bar ──────────────────────────────────────────────────

  Widget _buildStickyBottomBar(String languageCode, bool isBn) {
    final isDisabled = _isSaving || _isUploadingAvatar;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: Color(0xFFE8ECEA))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: isDisabled ? null : () => _saveProfile(isBn),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                disabledBackgroundColor: AppColors.primary.withValues(alpha: 0.55),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: _isSaving
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.2,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          isBn ? 'সংরক্ষণ হচ্ছে...' : 'Saving Changes...',
                          style: GoogleFonts.outfit(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check_circle_outline_rounded, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'save_changes'.tr(languageCode),
                          style: GoogleFonts.outfit(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
