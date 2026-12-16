import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/evolio_colors.dart';
import '../providers/core_providers.dart';

class ProtectedMediaImage extends ConsumerWidget {
  const ProtectedMediaImage({
    super.key,
    required this.contentPath,
    required this.fallbackIcon,
    this.width,
    this.height,
    this.borderRadius = 14,
    this.fit = BoxFit.cover,
    this.iconSize = 22,
  });

  final String? contentPath;
  final IconData fallbackIcon;
  final double? width;
  final double? height;
  final double borderRadius;
  final BoxFit fit;
  final double iconSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.evolioColors;

    Widget buildFallback() {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: colors.neutralCalendar,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        alignment: Alignment.center,
        child: Icon(
          fallbackIcon,
          size: iconSize,
          color: colors.secondaryText,
        ),
      );
    }

    if (contentPath == null || contentPath!.isEmpty) {
      return buildFallback();
    }

    final cleanPath = contentPath!.startsWith('/api/v1')
        ? contentPath!.substring('/api/v1'.length)
        : contentPath!;
    final url = '${AppConfig.apiBaseUrl}$cleanPath';

    return FutureBuilder<String?>(
      future: ref.read(secureStorageServiceProvider).getAccessToken(),
      builder: (context, snapshot) {
        final token = snapshot.data;
        if (token == null || token.isEmpty) {
          return buildFallback();
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: CachedNetworkImage(
            imageUrl: url,
            httpHeaders: {'Authorization': 'Bearer $token'},
            width: width,
            height: height,
            fit: fit,
            memCacheWidth: width != null && width!.isFinite
                ? (width! * 2.5).round()
                : 720,
            maxWidthDiskCache: 900,
            placeholder: (_, __) => buildFallback(),
            errorWidget: (_, __, ___) => buildFallback(),
          ),
        );
      },
    );
  }
}

class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    this.contentPath,
    this.size = 40,
    this.onTap,
  });

  final String? contentPath;
  final double size;
  final VoidCallback? onTap;

  static void showPreviewDialog(
    BuildContext context, {
    String? contentPath,
    String? userName,
    String? subtitle,
  }) {
    final colors = context.evolioColors;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.84),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (userName != null && userName.isNotEmpty)
                              ? userName
                              : 'Profile Photo',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(ctx).textTheme.titleMedium,
                        ),
                        if (subtitle != null && subtitle.isNotEmpty)
                          Text(
                            subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(ctx).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: Icon(LucideIcons.x, color: colors.primaryText, size: 20),
                    tooltip: 'Close',
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ClipOval(
                child: SizedBox(
                  width: 240,
                  height: 240,
                  child: (contentPath == null || contentPath.isEmpty)
                      ? Container(
                          color: colors.progressCard,
                          alignment: Alignment.center,
                          child: const Icon(
                            LucideIcons.userRound,
                            size: 92,
                            color: EvolioColors.offWhite,
                          ),
                        )
                      : InteractiveViewer(
                          minScale: 1,
                          maxScale: 3.5,
                          child: ProtectedMediaImage(
                            contentPath: contentPath,
                            fallbackIcon: LucideIcons.userRound,
                            width: 240,
                            height: 240,
                            borderRadius: 120,
                            iconSize: 92,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final Widget avatar = (contentPath == null || contentPath!.isEmpty)
        ? Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: colors.progressCard,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              LucideIcons.userRound,
              size: size * 0.48,
              color: EvolioColors.offWhite,
            ),
          )
        : ProtectedMediaImage(
            contentPath: contentPath,
            fallbackIcon: LucideIcons.userRound,
            width: size,
            height: size,
            borderRadius: size / 2,
            iconSize: size * 0.48,
          );

    if (onTap == null) return avatar;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: avatar,
    );
  }
}
