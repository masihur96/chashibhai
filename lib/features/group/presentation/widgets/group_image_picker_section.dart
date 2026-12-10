import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../../core/presentation/widgets/product_image_view.dart';
import '../../../../core/services/upload_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../state/group_provider.dart';

/// Shared group image picker & uploader supporting Camera, Gallery, and URL entry.
class GroupImagePickerSection extends StatefulWidget {
  final String imageUrl;
  final ValueChanged<String> onImageUrlChanged;
  final ValueChanged<bool>? onUploadingChanged;
  final Future<String?> Function()? resolveToken;
  final bool enabled;

  const GroupImagePickerSection({
    super.key,
    required this.imageUrl,
    required this.onImageUrlChanged,
    this.onUploadingChanged,
    this.resolveToken,
    this.enabled = true,
  });

  @override
  State<GroupImagePickerSection> createState() =>
      _GroupImagePickerSectionState();
}

class _GroupImagePickerSectionState extends State<GroupImagePickerSection> {
  static const String sampleGroupImageUrl =
      'https://cdn.example.com/groups/potato-group.jpg';

  final ImagePicker _picker = ImagePicker();
  UploadFileItem? _selectedImage;
  String _sourceType = 'none';
  bool _isUploading = false;
  String? _uploadError;

  @override
  void didUpdateWidget(covariant GroupImagePickerSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.imageUrl != oldWidget.imageUrl) {
      if (widget.imageUrl.isEmpty && !_isUploading && _uploadError == null) {
        _selectedImage = null;
        _sourceType = 'none';
      } else if (widget.imageUrl.isNotEmpty && _sourceType != 'uploaded') {
        _selectedImage = null;
        _uploadError = null;
      }
    }
  }

  Future<String?> _resolveAuthToken() async {
    if (widget.resolveToken != null) {
      return widget.resolveToken!();
    }
    String? token = context.read<AuthProvider>().token;
    if (token == null || token.isEmpty) {
      try {
        token = await StorageService().getAccessToken();
      } catch (_) {}
    }
    return token;
  }

  void _setUploading(bool value) {
    _isUploading = value;
    widget.onUploadingChanged?.call(value);
  }

  Future<void> _uploadItem(UploadFileItem item) async {
    if (!mounted) return;
    setState(() {
      _setUploading(true);
      _uploadError = null;
    });

    try {
      final token = await _resolveAuthToken();
      if (!mounted) return;
      final uploadedUrls = await context.read<GroupProvider>().uploadImages(
        files: [item],
        token: token,
      );

      if (!mounted) return;
      if (uploadedUrls.isNotEmpty) {
        setState(() {
          _sourceType = 'uploaded';
          _setUploading(false);
          _uploadError = null;
        });
        widget.onImageUrlChanged(uploadedUrls.first);
        return;
      }

      setState(() {
        _setUploading(false);
        _uploadError =
            'Upload completed but server did not return an image URL.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _setUploading(false);
        _uploadError = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _pickImage(ImageSource source) async {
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
        _selectedImage = uploadItem;
        _sourceType = source == ImageSource.camera ? 'camera' : 'gallery';
        _uploadError = null;
      });
      widget.onImageUrlChanged('');

      await _uploadItem(uploadItem);
    } on PlatformException catch (e) {
      if (source == ImageSource.camera) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Camera unavailable on device. Opening Gallery instead...',
              ),
              duration: Duration(seconds: 2),
            ),
          );
        }
        await _pickImage(ImageSource.gallery);
        return;
      }
      if (!mounted) return;
      setState(() {
        _uploadError =
            'Could not access photos (${e.code}): ${e.message ?? 'Permission or plugin error'}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _uploadError = 'Failed to pick image: $e';
      });
    }
  }

  Future<void> _showUrlDialog() async {
    final urlController = TextEditingController(text: widget.imageUrl);
    final result = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Group Image URL',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: urlController,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Image URL',
                hintText: sampleGroupImageUrl,
                prefixIcon: Icon(Icons.link_rounded),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            ActionChip(
              avatar: const Icon(Icons.bolt_rounded, size: 16),
              label: const Text('Use Potato Group Sample'),
              onPressed: () {
                urlController.text = sampleGroupImageUrl;
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2E7D32),
              foregroundColor: Colors.white,
            ),
            onPressed: () =>
                Navigator.pop(dialogCtx, urlController.text.trim()),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    urlController.dispose();

    if (result != null && result.isNotEmpty && mounted) {
      setState(() {
        _selectedImage = null;
        _sourceType = 'url';
        _uploadError = null;
      });
      widget.onImageUrlChanged(result);
    }
  }

  void _clearImage() {
    setState(() {
      _selectedImage = null;
      _sourceType = 'none';
      _uploadError = null;
    });
    widget.onImageUrlChanged('');
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = widget.imageUrl.trim();
    final hasImage = _selectedImage != null || imageUrl.isNotEmpty;
    final canInteract = widget.enabled && !_isUploading;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _uploadError != null
              ? AppColors.error
              : hasImage
                  ? const Color(0xFF2E7D32)
                  : Colors.grey.shade300,
          width: hasImage || _uploadError != null ? 1.4 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.add_photo_alternate_outlined,
                size: 18,
                color: Color(0xFF2E7D32),
              ),
              const SizedBox(width: 8),
              Text(
                'Group Image (Optional)',
                style: GoogleFonts.outfit(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              if (_isUploading)
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF2E7D32),
                      ),
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Uploading...',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2E7D32),
                      ),
                    ),
                  ],
                )
              else if (imageUrl.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2E7D32).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _sourceType == 'uploaded' ? 'Uploaded' : 'Ready',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2E7D32),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (hasImage) ...[
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 64,
                    height: 64,
                    color: Colors.grey.shade200,
                    child: _selectedImage != null
                        ? Image.memory(
                            _selectedImage!.bytes,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.broken_image_outlined),
                          )
                        : ProductImageView(
                            imageUrl: imageUrl,
                            width: 64,
                            height: 64,
                            fit: BoxFit.cover,
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isUploading
                            ? 'Uploading to server...'
                            : imageUrl.isNotEmpty
                                ? 'Image URL attached'
                                : (_selectedImage?.name ?? 'Image selected'),
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        imageUrl.isNotEmpty
                            ? imageUrl
                            : _selectedImage != null
                                ? '${(_selectedImage!.bytes.length / 1024).toStringAsFixed(1)} KB • ${_selectedImage!.mimeType}'
                                : '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove group image',
                  onPressed: canInteract ? _clearImage : null,
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: Colors.red,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          if (_uploadError != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 16,
                    color: AppColors.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _uploadError!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.error,
                      ),
                    ),
                  ),
                  if (_selectedImage != null && canInteract)
                    TextButton(
                      onPressed: () => _uploadItem(_selectedImage!),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        'Retry',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      canInteract ? () => _pickImage(ImageSource.camera) : null,
                  icon: const Icon(Icons.camera_alt_outlined, size: 16),
                  label: const Text('Camera', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF2E7D32),
                    side: BorderSide(color: Colors.grey.shade300),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      canInteract ? () => _pickImage(ImageSource.gallery) : null,
                  icon: const Icon(Icons.photo_library_outlined, size: 16),
                  label: const Text('Gallery', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF2E7D32),
                    side: BorderSide(color: Colors.grey.shade300),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: canInteract ? _showUrlDialog : null,
                icon: const Icon(Icons.link_rounded, size: 16),
                label: const Text('URL', style: TextStyle(fontSize: 12)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.grey.shade700,
                  side: BorderSide(color: Colors.grey.shade300),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
