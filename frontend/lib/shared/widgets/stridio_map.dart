import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../core/theme/evolio_colors.dart';
import '../models/run_model.dart';

class StridioRouteMap extends StatefulWidget {
  const StridioRouteMap({
    super.key,
    required this.points,
    this.centerOverride,
    this.height = 240,
    this.borderRadius = 20,
    this.interactive = true,
    this.followLatest = false,
  });

  final List<RunPoint> points;
  final LatLng? centerOverride;
  final double height;
  final double borderRadius;
  final bool interactive;
  final bool followLatest;

  @override
  State<StridioRouteMap> createState() => _StridioRouteMapState();
}

class _StridioRouteMapState extends State<StridioRouteMap> {
  final MapController _mapController = MapController();
  bool _mapReady = false;
  bool _userPannedAway = false;

  // Cached projected coordinates & camera fit so 1Hz run timer ticks don't
  // re-allocate thousands of LatLng objects or recompute bounds unnecessarily.
  int _cachedSourceCount = -1;
  double _cachedFirstLat = 0;
  double _cachedFirstLng = 0;
  double _cachedLastLat = 0;
  double _cachedLastLng = 0;
  bool _cachedIsMini = false;
  List<LatLng> _cachedPoints = const [];
  CameraFit? _cachedFit;

  // Soft refined athletic lime — crisp on dark map tiles without harsh neon glare.
  static const Color _routeColor = Color(0xFFB3E362);

  List<LatLng> _syncCache() {
    final src = widget.points;
    final isMini = widget.height < 150;
    final len = src.length;
    final firstLat = len > 0 ? src.first.lat : 0.0;
    final firstLng = len > 0 ? src.first.lng : 0.0;
    final lastLat = len > 0 ? src.last.lat : 0.0;
    final lastLng = len > 0 ? src.last.lng : 0.0;

    if (len == _cachedSourceCount &&
        isMini == _cachedIsMini &&
        firstLat == _cachedFirstLat &&
        firstLng == _cachedFirstLng &&
        lastLat == _cachedLastLat &&
        lastLng == _cachedLastLng) {
      return _cachedPoints;
    }

    _cachedSourceCount = len;
    _cachedIsMini = isMini;
    _cachedFirstLat = firstLat;
    _cachedFirstLng = firstLng;
    _cachedLastLat = lastLat;
    _cachedLastLng = lastLng;

    if (len == 0) {
      _cachedPoints = const [];
      _cachedFit = null;
      return _cachedPoints;
    }

    // Light stride downsampling on dense mini-maps keeps polyline rendering snappy
    // while always keeping the exact start and end coordinates.
    const maxMiniPoints = 200;
    final step = isMini && len > maxMiniPoints ? (len / maxMiniPoints).ceil() : 1;
    final list = <LatLng>[];
    for (int i = 0; i < len; i += step) {
      list.add(LatLng(src[i].lat, src[i].lng));
    }
    if ((len - 1) % step != 0) {
      list.add(LatLng(src.last.lat, src.last.lng));
    }

    _cachedPoints = list;
    _cachedFit = _hasSpan(list)
        ? CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(list),
            padding: _fitPadding,
            maxZoom: 17.0,
          )
        : null;
    return _cachedPoints;
  }

  bool _hasSpan(List<LatLng> pts) {
    if (pts.length < 2) return false;
    final first = pts.first;
    return pts.any(
      (p) =>
          (p.latitude - first.latitude).abs() > 1e-6 ||
          (p.longitude - first.longitude).abs() > 1e-6,
    );
  }

  EdgeInsets get _fitPadding => widget.height < 140
      ? const EdgeInsets.symmetric(horizontal: 20, vertical: 14)
      : widget.height < 200
          ? const EdgeInsets.all(22)
          : const EdgeInsets.all(30);

  LatLng _computeInitialCenter(List<LatLng> pts) {
    if (pts.isNotEmpty) return pts.last;
    if (widget.centerOverride != null) return widget.centerOverride!;
    return const LatLng(28.6139, 77.2090);
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant StridioRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_mapReady) return;

    final pts = _syncCache();

    if (widget.followLatest && !oldWidget.followLatest) {
      _userPannedAway = false;
    }

    if (widget.followLatest) {
      final latestChanged = oldWidget.points.isEmpty ||
          widget.points.isEmpty ||
          widget.points.last.lat != oldWidget.points.last.lat ||
          widget.points.last.lng != oldWidget.points.last.lng;
      // Only follow automatically while user has NOT manually dragged the map.
      if (!_userPannedAway && latestChanged && pts.isNotEmpty) {
        try {
          _mapController.move(pts.last, _mapController.camera.zoom);
        } catch (_) {}
      }
      return;
    }

    if (widget.points.length != oldWidget.points.length && pts.isNotEmpty) {
      _fitRouteBounds(pts);
    } else if (pts.isEmpty &&
        widget.centerOverride != null &&
        widget.centerOverride != oldWidget.centerOverride) {
      try {
        _mapController.move(widget.centerOverride!, 15.8);
      } catch (_) {}
    }
  }

  void _fitRouteBounds([List<LatLng>? overridePts]) {
    final pts = overridePts ?? _syncCache();
    if (pts.isEmpty) return;
    final fit = _cachedFit;
    try {
      if (fit != null) {
        _mapController.fitCamera(fit);
      } else {
        _mapController.move(pts.last, 16.0);
      }
    } catch (_) {}
  }

  void _recenter() {
    final pts = _syncCache();
    if (widget.followLatest) {
      if (_userPannedAway) {
        setState(() => _userPannedAway = false);
      }
      final target = pts.isNotEmpty ? pts.last : widget.centerOverride;
      if (target != null) {
        try {
          _mapController.move(
            target,
            _mapController.camera.zoom < 14.5 ? 16.0 : _mapController.camera.zoom,
          );
        } catch (_) {}
      }
      return;
    }
    if (pts.isEmpty && widget.centerOverride != null) {
      try {
        _mapController.move(widget.centerOverride!, 15.8);
      } catch (_) {}
      return;
    }
    _fitRouteBounds(pts);
  }

  @override
  Widget build(BuildContext context) {
    final pts = _syncCache();
    final isMini = widget.height < 150;
    final initialFit = widget.followLatest ? null : _cachedFit;
    final showRecenter = widget.interactive &&
        (pts.length >= 2 ||
            (widget.followLatest && pts.isNotEmpty) ||
            widget.centerOverride != null);

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Container(
        height: widget.height,
        width: double.infinity,
        color: const Color(0xFF111417),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const CustomPaint(painter: _SubtleMapBackdropPainter()),
            RepaintBoundary(
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _computeInitialCenter(pts),
                  initialZoom: 15.8,
                  initialCameraFit: initialFit,
                  minZoom: 3,
                  maxZoom: 19,
                  backgroundColor: Colors.transparent,
                  interactionOptions: InteractionOptions(
                    flags: widget.interactive
                        ? InteractiveFlag.all & ~InteractiveFlag.rotate
                        : InteractiveFlag.none,
                  ),
                  onPositionChanged: (camera, hasGesture) {
                    if (hasGesture && widget.followLatest && !_userPannedAway) {
                      setState(() => _userPannedAway = true);
                    }
                  },
                  onMapReady: () {
                    _mapReady = true;
                    // Re-fit after first layout pass so mini-maps inside sheets/lists
                    // always settle on exact route bounds without clipping.
                    if (!widget.followLatest && pts.isNotEmpty) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) _fitRouteBounds();
                      });
                    }
                  },
                ),
                children: [
                  TileLayer(
                    // Native dark vector-styled raster tiles via Esri World Dark
                    // Gray Base (no API key required, no ColorFilter inversion).
                    // Esri REST tiles use {z}/{y}/{x} order and go up to zoom 16.
                    urlTemplate:
                        'https://services.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}',
                    userAgentPackageName: 'com.trivon.evolio',
                    retinaMode: false,
                    maxZoom: 19,
                    maxNativeZoom: 16,
                    keepBuffer: isMini ? 1 : 2,
                    panBuffer: isMini ? 0 : 1,
                    tileDisplay: const TileDisplay.fadeIn(
                      duration: Duration(milliseconds: 180),
                    ),
                    evictErrorTileStrategy:
                        EvictErrorTileStrategy.notVisibleRespectMargin,
                    errorTileCallback: (tile, error, stackTrace) {},
                  ),
                  if (pts.length >= 2)
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: pts,
                          color: _routeColor,
                          strokeWidth: isMini ? 2.5 : 3.2,
                          borderColor: Colors.black.withValues(alpha: 0.65),
                          borderStrokeWidth: isMini ? 1.4 : 1.8,
                          strokeCap: StrokeCap.round,
                          strokeJoin: StrokeJoin.round,
                        ),
                      ],
                    ),
                  if (pts.isNotEmpty)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: pts.first,
                          width: isMini ? 9 : 11,
                          height: isMini ? 9 : 11,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: EvolioColors.matteBlack,
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                        if (pts.length >= 2 || widget.followLatest)
                          Marker(
                            point: pts.last,
                            width: isMini ? 22 : 34,
                            height: isMini ? 22 : 34,
                            child: _LiveLocationBeacon(
                              color: _routeColor,
                              dotSize: isMini ? 11 : 14,
                            ),
                          ),
                      ],
                    )
                  else if (widget.centerOverride != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: widget.centerOverride!,
                          width: 34,
                          height: 34,
                          child: _LiveLocationBeacon(
                            color: _routeColor,
                            dotSize: 14,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            if (showRecenter)
              Positioned(
                right: 10,
                bottom: 10,
                child: Material(
                  color: EvolioColors.matteBlack.withValues(alpha: 0.88),
                  shape: CircleBorder(
                    side: BorderSide(
                      color: widget.followLatest && _userPannedAway
                          ? _routeColor.withValues(alpha: 0.65)
                          : Colors.white.withValues(alpha: 0.14),
                      width: 1,
                    ),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _recenter,
                    child: Padding(
                      padding: const EdgeInsets.all(9),
                      child: Icon(
                        Icons.my_location_rounded,
                        size: 18,
                        color: widget.followLatest && !_userPannedAway
                            ? Colors.white.withValues(alpha: 0.65)
                            : _routeColor,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LiveLocationBeacon extends StatelessWidget {
  const _LiveLocationBeacon({
    required this.color,
    this.dotSize = 14,
  });

  final Color color;
  final double dotSize;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: dotSize * 2.2,
        height: dotSize * 2.2,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.24),
          shape: BoxShape.circle,
          border: Border.all(
            color: color.withValues(alpha: 0.45),
            width: 1,
          ),
        ),
        alignment: Alignment.center,
        child: Container(
          width: dotSize,
          height: dotSize,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white,
              width: 2.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 5,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubtleMapBackdropPainter extends CustomPainter {
  const _SubtleMapBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final dotPaint = Paint()
      ..color = const Color(0xFF1E2329)
      ..style = PaintingStyle.fill;
    const step = 24.0;
    for (double x = step * 0.5; x < size.width; x += step) {
      for (double y = step * 0.5; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 0.9, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
