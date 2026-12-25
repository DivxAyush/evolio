import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../core/theme/evolio_colors.dart';

enum EvolioPermissionKind {
  notifications,
  exactAlarm,
  location,
  camera,
}

/// Compact animated pre-permission and Settings recovery card shown before
/// invoking Android/iOS OS system permission dialogs.
class EvolioPermissionPrompt {
  EvolioPermissionPrompt._();

  static bool _isShowing = false;

  static Future<bool> show(
    BuildContext context, {
    required EvolioPermissionKind kind,
    bool openSettingsMode = false,
    String? title,
    String? message,
    String? allowLabel,
    String notNowLabel = 'Not now',
  }) async {
    if (_isShowing || !context.mounted) return false;
    _isShowing = true;
    try {
      final result = await showGeneralDialog<bool>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Dismiss permission prompt',
        barrierColor: Colors.black.withValues(alpha: 0.56),
        transitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (dialogContext, _, __) => _EvolioPermissionCard(
          kind: kind,
          openSettingsMode: openSettingsMode,
          title: title,
          message: message,
          allowLabel: allowLabel,
          notNowLabel: notNowLabel,
        ),
        transitionBuilder: (context, animation, _, child) => child,
      );
      return result ?? false;
    } finally {
      _isShowing = false;
    }
  }
}

class _PermissionCopy {
  const _PermissionCopy({
    required this.icon,
    required this.title,
    required this.message,
    required this.allowLabel,
  });

  final IconData icon;
  final String title;
  final String message;
  final String allowLabel;
}

_PermissionCopy _copyFor(
  EvolioPermissionKind kind, {
  required bool openSettingsMode,
}) {
  return switch (kind) {
    EvolioPermissionKind.notifications => _PermissionCopy(
        icon: LucideIcons.bellRing,
        title: openSettingsMode
            ? 'Enable notifications in Settings'
            : 'Never miss a routine.',
        message: openSettingsMode
            ? 'Notification access is currently off. Open Settings to turn on task and habit reminders.'
            : 'Allow notifications for task reminders, streak alerts, and daily check-ins.',
        allowLabel: openSettingsMode ? 'Open Settings' : 'Allow',
      ),
    EvolioPermissionKind.exactAlarm => _PermissionCopy(
        icon: LucideIcons.alarmClock,
        title: 'On-time reminder alarms',
        message:
            'Allow Alarms & Reminders so scheduled tasks notify you right on time even when Evolio is closed.',
        allowLabel: openSettingsMode ? 'Open Settings' : 'Enable',
      ),
    EvolioPermissionKind.location => _PermissionCopy(
        icon: LucideIcons.mapPin,
        title: openSettingsMode
            ? 'Location access required'
            : 'Track live runs with GPS.',
        message: openSettingsMode
            ? 'Turn on Location permission in Settings to record your EvoPace route, distance, and pace.'
            : 'Allow location access so EvoPace can map your route and track distance accurately.',
        allowLabel: openSettingsMode ? 'Open Settings' : 'Allow GPS',
      ),
    EvolioPermissionKind.camera => _PermissionCopy(
        icon: LucideIcons.camera,
        title: openSettingsMode
            ? 'Camera access is turned off'
            : 'Scan meals with EvoBite AI.',
        message: openSettingsMode
            ? 'Allow camera access in Settings to snap food directly, or pick an image from your gallery.'
            : 'Allow camera access to snap your meal and get instant calories and macros.',
        allowLabel: openSettingsMode ? 'Open Settings' : 'Allow Camera',
      ),
  };
}

class _EvolioPermissionCard extends StatefulWidget {
  const _EvolioPermissionCard({
    required this.kind,
    required this.openSettingsMode,
    this.title,
    this.message,
    this.allowLabel,
    required this.notNowLabel,
  });

  final EvolioPermissionKind kind;
  final bool openSettingsMode;
  final String? title;
  final String? message;
  final String? allowLabel;
  final String notNowLabel;

  @override
  State<_EvolioPermissionCard> createState() => _EvolioPermissionCardState();
}

class _EvolioPermissionCardState extends State<_EvolioPermissionCard>
    with TickerProviderStateMixin {
  late final AnimationController _entryController;
  late final AnimationController _pulseController;
  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _haloScale;
  late final Animation<double> _haloOpacity;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 185),
    );
    _fadeAnim = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.28),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );
    _scaleAnim = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    _haloScale = Tween<double>(begin: 0.78, end: 1.32).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeOutCubic),
    );
    _haloOpacity = Tween<double>(begin: 0.45, end: 0.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeOut),
    );

    _entryController.forward();
    _pulseController.forward();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _entryController.dispose();
    super.dispose();
  }

  Future<void> _closeWith(bool result) async {
    if (_closing || !mounted) return;
    _closing = true;
    await _entryController.reverse();
    if (mounted) {
      Navigator.of(context).pop(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.evolioColors;
    final defaults = _copyFor(
      widget.kind,
      openSettingsMode: widget.openSettingsMode,
    );
    final resolvedTitle = widget.title ?? defaults.title;
    final resolvedMessage = widget.message ?? defaults.message;
    final resolvedAllow = widget.allowLabel ?? defaults.allowLabel;

    final cardBg = colors.isDark ? const Color(0xFF171817) : colors.surface;
    final accentColor =
        colors.isDark ? const Color(0xFFBEFA51) : colors.accent;
    final accentText =
        colors.isDark ? const Color(0xFF0E100E) : colors.accentText;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _closeWith(false);
        }
      },
      child: Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 392),
                child: FadeTransition(
                  opacity: _fadeAnim,
                  child: SlideTransition(
                    position: _slideAnim,
                    child: ScaleTransition(
                      scale: _scaleAnim,
                      child: Container(
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: colors.isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : colors.border,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: colors.isDark ? 0.55 : 0.18,
                              ),
                              blurRadius: 24,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  accentColor.withValues(
                                    alpha: colors.isDark ? 0.08 : 0.07,
                                  ),
                                  Colors.transparent,
                                ],
                                stops: const [0.0, 0.55],
                              ),
                            ),
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: 44,
                                      height: 44,
                                      child: Stack(
                                        alignment: Alignment.center,
                                        children: [
                                          AnimatedBuilder(
                                            animation: _pulseController,
                                            builder: (_, __) {
                                              return Transform.scale(
                                                scale: _haloScale.value,
                                                child: Opacity(
                                                  opacity: _haloOpacity.value,
                                                  child: Container(
                                                    width: 42,
                                                    height: 42,
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              14),
                                                      border: Border.all(
                                                        color: accentColor,
                                                        width: 2,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                          Container(
                                            width: 42,
                                            height: 42,
                                            decoration: BoxDecoration(
                                              color: accentColor.withValues(
                                                alpha: colors.isDark
                                                    ? 0.16
                                                    : 0.14,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              border: Border.all(
                                                color: accentColor.withValues(
                                                  alpha: 0.35,
                                                ),
                                              ),
                                            ),
                                            child: Icon(
                                              defaults.icon,
                                              size: 20,
                                              color: accentColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            resolvedTitle,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w700,
                                              height: 1.2,
                                              letterSpacing: -0.2,
                                              color: colors.primaryText,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            resolvedMessage,
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.6,
                                              fontWeight: FontWeight.w500,
                                              height: 1.35,
                                              color: colors.secondaryText,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      flex: 2,
                                      child: SizedBox(
                                        height: 40,
                                        child: OutlinedButton(
                                          onPressed: () => _closeWith(false),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor:
                                                colors.secondaryText,
                                            side: BorderSide(
                                              color: colors.isDark
                                                  ? Colors.white
                                                      .withValues(alpha: 0.14)
                                                  : colors.border,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                            ),
                                          ),
                                          child: Text(
                                            widget.notNowLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      flex: 3,
                                      child: SizedBox(
                                        height: 40,
                                        child: FilledButton(
                                          onPressed: () => _closeWith(true),
                                          style: FilledButton.styleFrom(
                                            backgroundColor: accentColor,
                                            foregroundColor: accentText,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                widget.openSettingsMode
                                                    ? LucideIcons.settings
                                                    : LucideIcons.check,
                                                size: 15,
                                              ),
                                              const SizedBox(width: 6),
                                              Flexible(
                                                child: Text(
                                                  resolvedAllow,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
