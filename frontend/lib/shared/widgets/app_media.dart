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
  });

  final String? contentPath;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    if (contentPath == null || contentPath!.isEmpty) {
      return Container(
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
      );
    }

    return ProtectedMediaImage(
      contentPath: contentPath,
      fallbackIcon: LucideIcons.userRound,
      width: size,
      height: size,
      borderRadius: size / 2,
      iconSize: size * 0.48,
    );
  }
}
