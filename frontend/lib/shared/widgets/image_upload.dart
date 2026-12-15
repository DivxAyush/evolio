import 'dart:io';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/evolio_colors.dart';
import 'app_bottom_sheet.dart';
import 'app_media.dart';

class ImageUpload extends StatelessWidget {
  const ImageUpload({
    super.key,
    this.localFile,
    this.existingMediaContentPath,
    this.placeholderLabel = 'Add photograph',
    required this.onPickCamera,
    required this.onPickGallery,
    required this.onRemove,
  });

  final File? localFile;
  final String? existingMediaContentPath;
  final String placeholderLabel;
  final VoidCallback onPickCamera;
  final VoidCallback onPickGallery;
  final VoidCallback onRemove;

  bool get _hasImage =>
      localFile != null ||
      (existingMediaContentPath != null && existingMediaContentPath!.isNotEmpty);

  void _showSourceSheet(BuildContext context) {
    final colors = context.evolioColors;
    AppBottomSheet.show(
      context: context,
      builder: (ctx) => AppBottomSheet(
        title: _hasImage ? 'Update photograph' : 'Select photograph',
        maxHeightFactor: 0.42,
        child: Column(
          children: [
            ListTile(
              leading: Icon(LucideIcons.camera, color: colors.primaryText),
              title: const Text('Take Photo'),
              onTap: () {
                Navigator.of(ctx).pop();
                onPickCamera();
              },
            ),
            ListTile(
              leading: Icon(LucideIcons.image, color: colors.primaryText),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.of(ctx).pop();
                onPickGallery();
              },
            ),
            if (_hasImage)
              ListTile(
                leading: Icon(LucideIcons.trash2, color: colors.failure),
                title: Text(
                  'Remove Image',
                  style: TextStyle(color: colors.failure),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  onRemove();
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;

    return GestureDetector(
      onTap: () => _showSourceSheet(context),
      child: Container(
        height: 112,
        width: double.infinity,
        decoration: BoxDecoration(
          color: colors.elevatedSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: colors.border,
            width: 1.2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: localFile != null
            ? Stack(
                fit: StackFit.expand,
                children: [
                  Image.file(localFile!, fit: BoxFit.cover),
                  _OverlayEditBadge(onTap: () => _showSourceSheet(context)),
                ],
              )
            : (existingMediaContentPath != null &&
                    existingMediaContentPath!.isNotEmpty)
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      ProtectedMediaImage(
                        contentPath: existingMediaContentPath,
                        fallbackIcon: LucideIcons.imagePlus,
                        width: double.infinity,
                        height: 112,
                        borderRadius: 14,
                      ),
                      _OverlayEditBadge(onTap: () => _showSourceSheet(context)),
                    ],
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        LucideIcons.imagePlus,
                        size: 24,
                        color: colors.accentText == EvolioColors.matteBlack &&
                                colors.isDark
                            ? colors.accent
                            : colors.secondaryText,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        placeholderLabel,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colors.secondaryText,
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                    ],
                  ),
      ),
    );
  }
}

class _OverlayEditBadge extends StatelessWidget {
  const _OverlayEditBadge({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: 10,
      bottom: 10,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: EvolioColors.matteBlack.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(999),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.pencil, size: 12, color: Colors.white),
              SizedBox(width: 5),
              Text(
                'Change',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
