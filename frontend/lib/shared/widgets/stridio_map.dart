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

  List<LatLng> get _latLngs =>
      widget.points.map((p) => LatLng(p.lat, p.lng)).toList();

  LatLng get _initialCenter {
    if (_latLngs.isNotEmpty) return _latLngs.last;
    if (widget.centerOverride != null) return widget.centerOverride!;
    return const LatLng(28.6139, 77.2090);
  }

  @override
  void didUpdateWidget(covariant StridioRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_mapReady) return;

    if (widget.followLatest && _latLngs.isNotEmpty) {
      _mapController.move(_latLngs.last, _mapController.camera.zoom);
    } else if (!widget.followLatest &&
        widget.points.length != oldWidget.points.length &&
        _latLngs.length >= 2) {
      _fitRouteBounds();
    } else if (_latLngs.isEmpty &&
        widget.centerOverride != null &&
        widget.centerOverride != oldWidget.centerOverride) {
      _mapController.move(widget.centerOverride!, 15.8);
    }
  }

  void _fitRouteBounds() {
    if (_latLngs.length < 2) return;
    final bounds = LatLngBounds.fromPoints(_latLngs);
    try {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.all(28),
          maxZoom: 17.5,
        ),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final pts = _latLngs;

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Container(
        height: widget.height,
        width: double.infinity,
        color: const Color(0xFF0C0E10),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const CustomPaint(painter: _DarkTacticalGridPainter()),
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _initialCenter,
                initialZoom: pts.length >= 2 ? 15.5 : 15.8,
                backgroundColor: Colors.transparent,
                interactionOptions: InteractionOptions(
                  flags: widget.interactive
                      ? InteractiveFlag.all & ~InteractiveFlag.rotate
                      : InteractiveFlag.none,
                ),
                onMapReady: () {
                  _mapReady = true;
                  if (!widget.followLatest && pts.length >= 2) {
                    _fitRouteBounds();
                  }
                },
              ),
              children: [
                TileLayer(
                  urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.trivon.evolio',
                  maxZoom: 19,
                  tileBuilder: (context, tileWidget, tile) {
                    return ColorFiltered(
                      colorFilter: const ColorFilter.matrix([
                        -0.166, -0.558, -0.056, 0, 210,
                        -0.166, -0.558, -0.056, 0, 214,
                        -0.166, -0.558, -0.056, 0, 220,
                        0,      0,      0,      1, 0,
                      ]),
                      child: tileWidget,
                    );
                  },
                  errorTileCallback: (tile, error, stackTrace) {},
                ),
                if (pts.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: pts,
                        color: EvolioColors.limeGreen.withValues(alpha: 0.28),
                        strokeWidth: 11,
                      ),
                      Polyline(
                        points: pts,
                        color: EvolioColors.limeGreen,
                        strokeWidth: 4.5,
                      ),
                    ],
                  ),
                if (pts.isNotEmpty)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: pts.first,
                        width: 14,
                        height: 14,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: EvolioColors.matteBlack,
                              width: 2.5,
                            ),
                          ),
                        ),
                      ),
                      if (pts.length >= 2 || widget.followLatest)
                        Marker(
                          point: pts.last,
                          width: 20,
                          height: 20,
                          child: Container(
                            decoration: BoxDecoration(
                              color: EvolioColors.limeGreen,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: EvolioColors.matteBlack,
                                width: 3,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: EvolioColors.limeGreen
                                      .withValues(alpha: 0.6),
                                  blurRadius: 10,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  )
                else if (widget.centerOverride != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: widget.centerOverride!,
                        width: 18,
                        height: 18,
                        child: Container(
                          decoration: BoxDecoration(
                            color: EvolioColors.limeGreen,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: EvolioColors.matteBlack,
                              width: 2.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            if (widget.interactive && pts.length >= 2)
              Positioned(
                right: 10,
                bottom: 10,
                child: Material(
                  color: EvolioColors.matteBlack.withValues(alpha: 0.85),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _fitRouteBounds,
                    child: const Padding(
                      padding: EdgeInsets.all(9),
                      child: Icon(
                        Icons.my_location_rounded,
                        size: 18,
                        color: EvolioColors.limeGreen,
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

class _DarkTacticalGridPainter extends CustomPainter {
  const _DarkTacticalGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final minorPaint = Paint()
      ..color = const Color(0xFF171B1F)
      ..strokeWidth = 0.7;
    const step = 28.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), minorPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), minorPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
