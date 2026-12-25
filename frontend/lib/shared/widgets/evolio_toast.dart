import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_theme.dart';
import 'evolio_logo.dart';

/// Compact bottom-anchored pill toast that slides up from the bottom edge and
/// slides back down on dismissal, inspired by native Android compact toasts.
class EvolioToast {
  EvolioToast._();

  static _EvolioToastEntry? _active;

  static void show(
    BuildContext context,
    String message, {
    bool isError = false,
    Duration? duration,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    dismiss(immediate: true);

    final effectiveDuration = duration ??
        (isError || actionLabel != null
            ? const Duration(milliseconds: 3000)
            : const Duration(milliseconds: 2200));

    late final _EvolioToastEntry holder;
    final key = GlobalKey<_EvolioToastViewState>();

    final entry = OverlayEntry(
      builder: (overlayCtx) => _EvolioToastView(
        key: key,
        message: message,
        isError: isError,
        duration: effectiveDuration,
        actionLabel: actionLabel,
        onAction: onAction,
        onDismissed: () {
          if (identical(_active, holder)) {
            _active = null;
          }
          holder.remove();
        },
      ),
    );

    holder = _EvolioToastEntry(entry: entry, stateKey: key);
    _active = holder;
    overlay.insert(entry);
  }

  static void error(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    show(
      context,
      message,
      isError: true,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  static void dismiss({bool immediate = false}) {
    final active = _active;
    if (active == null) return;
    _active = null;
    if (immediate) {
      active.remove();
    } else {
      active.stateKey.currentState?.dismissOut();
    }
  }
}

class _EvolioToastEntry {
  _EvolioToastEntry({required this.entry, required this.stateKey});

  final OverlayEntry entry;
  final GlobalKey<_EvolioToastViewState> stateKey;
  bool _removed = false;

  void remove() {
    if (_removed) return;
    _removed = true;
    try {
      if (entry.mounted) {
        entry.remove();
      }
    } catch (_) {}
  }
}

class _EvolioToastView extends StatefulWidget {
  const _EvolioToastView({
    super.key,
    required this.message,
    required this.isError,
    required this.duration,
    required this.onDismissed,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final bool isError;
  final Duration duration;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onDismissed;

  @override
  State<_EvolioToastView> createState() => _EvolioToastViewState();
}

class _EvolioToastViewState extends State<_EvolioToastView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slideAnim;
  late final Animation<double> _fadeAnim;
  Timer? _autoTimer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      reverseDuration: const Duration(milliseconds: 210),
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 1.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );
    _fadeAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );

    _controller.forward();
    _autoTimer = Timer(widget.duration, dismissOut);
  }

  Future<void> dismissOut() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _autoTimer?.cancel();
    try {
      await _controller.reverse();
    } catch (_) {}
    if (mounted) {
      widget.onDismissed();
    }
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final bottomInset = math.max(mq.padding.bottom, mq.viewInsets.bottom);

    return Positioned(
      left: 20,
      right: 20,
      bottom: bottomInset + 22,
      child: IgnorePointer(
        ignoring: widget.actionLabel == null,
        child: SafeArea(
          top: false,
          bottom: false,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SlideTransition(
              position: _slideAnim,
              child: FadeTransition(
                opacity: _fadeAnim,
                child: Material(
                  color: Colors.transparent,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: math.max(220.0, mq.size.width - 40),
                    ),
                    child: Container(
                      padding: EdgeInsets.fromLTRB(
                        11,
                        9,
                        widget.actionLabel != null ? 10 : 15,
                        9,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xF21C1E1C),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.11),
                          width: 1,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x66000000),
                            blurRadius: 18,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: widget.isError
                                  ? const Color(0xFFE5484D)
                                  : const Color(0xFF39CE63),
                            ),
                            child: Center(
                              child: widget.isError
                                  ? const Icon(
                                      LucideIcons.circleAlert,
                                      size: 13.5,
                                      color: Colors.white,
                                    )
                                  : const EvolioLogo(
                                      size: 15,
                                      backgroundColor: Colors.transparent,
                                      strokeColor: Colors.white,
                                      paddingFraction: 0.08,
                                    ),
                            ),
                          ),
                          const SizedBox(width: 9),
                          Flexible(
                            child: Text(
                              widget.message,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: AppTheme.fontFamily,
                                color: Color(0xFFF6F7F5),
                                fontSize: 13.2,
                                fontWeight: FontWeight.w500,
                                height: 1.25,
                                letterSpacing: -0.1,
                              ),
                            ),
                          ),
                          if (widget.actionLabel != null &&
                              widget.onAction != null) ...[
                            const SizedBox(width: 10),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                final cb = widget.onAction;
                                dismissOut();
                                cb?.call();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0x26BEFA51),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  widget.actionLabel!,
                                  style: const TextStyle(
                                    fontFamily: AppTheme.fontFamily,
                                    color: Color(0xFFBEFA51),
                                    fontSize: 12.2,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ],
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
    );
  }
}
