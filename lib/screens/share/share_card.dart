import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../domain/models/app_settings.dart';
import '../../domain/models/ride.dart';
import '../../shared/format.dart';
import '../../shared/theme.dart';
import '../../shared/widgets/line_chart.dart';
import '../../shared/widgets/osm_map.dart';

/// Instagram shapes, laid out 360 points wide and exported at 3x: 1080 × 1920, 1080 × 1350, 1080 × 1080.
enum ShareFormat {
  story('Story', Size(360, 640)),
  post('Post', Size(360, 450)),
  square('Square', Size(360, 360));

  const ShareFormat(this.label, this.size);

  final String label;
  final Size size;
}

/// What leads the image.
enum ShareTemplate {
  route('Route'),
  map('Map'),
  stats('Stats'),
  speed('Speed'),
  lean('Lean');

  const ShareTemplate(this.label);

  final String label;
}

enum ShareBackground {
  dark('Dark'),
  light('Light'),
  cyber('Cyber'),
  vice('Vice'),
  clear('Clear'),
  photo('Photo');

  const ShareBackground(this.label);

  final String label;
}

/// Fixed colours: the image is artwork that leaves the app, so it doesn't follow the appearance setting.
class _Look {
  const _Look({
    required this.background,
    required this.text,
    required this.muted,
    required this.line,
    required this.faint,
    this.shadow = false,
    this.glow,
    this.cyber = false,
    this.vice = false,
  });

  final Color background, text, muted, line, faint;

  /// Soft drop shadow under text and lines, for photos and transparent stickers.
  final bool shadow;

  /// Neon glow for text and lines.
  final Color? glow;
  final bool cyber;

  /// 80s sunset: italic numbers with a hard pink shadow.
  final bool vice;
}

const _neonPink = Color(0xFFFF2BD6);
const _neonCyan = Color(0xFF00F0FF);
const _vicePink = Color(0xFFFF2E88);
const _viceCyan = Color(0xFF3CE3F5);

const _looks = {
  ShareBackground.dark: _Look(
    background: Color(0xFF0A0A0B),
    text: Color(0xFFF4F4F5),
    muted: Color(0xFFA0A0A8),
    line: Color(0xFF5F87FA),
    faint: Color(0x24FFFFFF),
  ),
  ShareBackground.light: _Look(
    background: Color(0xFFFAFAFA),
    text: Color(0xFF111113),
    muted: Color(0xFF63636B),
    line: Color(0xFF2A5BE8),
    faint: Color(0x1A000000),
  ),
  ShareBackground.cyber: _Look(
    background: Color(0xFF07000E),
    text: Color(0xFFFFFFFF),
    muted: _neonCyan,
    line: _neonCyan,
    faint: Color(0x59FF2BD6),
    glow: _neonPink,
    cyber: true,
  ),
  ShareBackground.vice: _Look(
    background: Color(0xFF1B0B33),
    text: Color(0xFFFFFFFF),
    muted: _viceCyan,
    line: Color(0xFFFFFFFF),
    faint: Color(0x4DFFFFFF),
    glow: _vicePink,
    vice: true,
  ),
  ShareBackground.clear: _Look(
    background: Color(0x00000000),
    text: Color(0xFFFFFFFF),
    muted: Color(0xE6FFFFFF),
    line: Color(0xFFFFFFFF),
    faint: Color(0x66FFFFFF),
    shadow: true,
  ),
  ShareBackground.photo: _Look(
    background: Color(0xFF000000),
    text: Color(0xFFFFFFFF),
    muted: Color(0xE6FFFFFF),
    line: Color(0xFFFFFFFF),
    faint: Color(0x66FFFFFF),
    shadow: true,
  ),
};

/// Sizes per shape: padding, hero number, stat number, art height, bike height, map height.
({double pad, double hero, double stat, double art, double bike, double map}) _sizes(ShareFormat f) => switch (f) {
  ShareFormat.story => (pad: 28, hero: 68, stat: 28, art: 250, bike: 150, map: 300),
  ShareFormat.post => (pad: 24, hero: 54, stat: 24, art: 160, bike: 104, map: 168),
  ShareFormat.square => (pad: 22, hero: 42, stat: 20, art: 104, bike: 78, map: 118),
};

/// A Strava-style picture of one ride: [template] picks what leads, [background] the look, [format] the shape.
class ShareCard extends StatelessWidget {
  const ShareCard({
    super.key,
    required this.ride,
    required this.points,
    required this.units,
    required this.bikeModel,
    required this.format,
    required this.template,
    required this.background,
    this.photoPath,
  });

  final Ride ride;
  final List<RoutePoint> points;
  final Units units;
  final BikeModel bikeModel;
  final ShareFormat format;
  final ShareTemplate template;
  final ShareBackground background;
  final String? photoPath;

  @override
  Widget build(BuildContext context) {
    final usePhoto = background == ShareBackground.photo && photoPath != null;
    final look = _looks[background == ShareBackground.photo && !usePhoto ? ShareBackground.dark : background]!;
    final s = _sizes(format);
    final size = format.size;
    final speed = speedUnit(units);
    final track = [for (final p in points) LatLng(p.lat, p.lon)];

    List<Shadow>? fx() {
      if (look.vice) return const [Shadow(color: _vicePink, offset: Offset(2.5, 2.5))];
      if (look.glow != null) return [Shadow(color: look.glow!, blurRadius: 10)];
      if (look.shadow) return const [Shadow(color: Color(0x80000000), blurRadius: 6, offset: Offset(0, 1))];
      return null;
    }

    final mono = look.cyber ? 'Menlo' : null;
    TextStyle style(double size, FontWeight weight, Color color, {double spacing = 0, bool shadow = true}) => TextStyle(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: spacing,
      fontFamily: mono,
      fontStyle: look.vice ? FontStyle.italic : FontStyle.normal,
      fontFeatures: TextStyles.tabular,
      shadows: shadow ? fx() : null,
      height: 1.1,
    );

    Widget label(String text) => Text(
      look.cyber ? '// ${text.toUpperCase()}' : text.toUpperCase(),
      maxLines: 1,
      style: style(11, FontWeight.w700, look.muted, spacing: 1.3, shadow: look.shadow),
    );

    Widget value(String text, String? unit, double fontSize) => Text.rich(
      TextSpan(
        text: text,
        children: [
          if (unit != null) TextSpan(text: ' $unit', style: style(fontSize * 0.45, FontWeight.w600, look.muted)),
        ],
      ),
      maxLines: 1,
      style: style(fontSize, FontWeight.w700, look.text, spacing: -0.5),
    );

    Widget hero(String caption, String text, [String? unit]) {
      final main = value(text, unit, s.hero);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          label(caption),
          if (look.cyber)
            // Chromatic split: offset pink and cyan copies behind the white number.
            Stack(
              children: [
                Transform.translate(
                  offset: const Offset(2.5, 0),
                  child: Text(text, maxLines: 1, style: style(s.hero, FontWeight.w800, _neonPink, shadow: false)),
                ),
                Transform.translate(
                  offset: const Offset(-2.5, 0),
                  child: Text(text, maxLines: 1, style: style(s.hero, FontWeight.w800, _neonCyan, shadow: false)),
                ),
                main,
              ],
            )
          else
            main,
        ],
      );
    }

    Widget grid(List<(String, String, String?)> stats, int columns) => LayoutBuilder(
      builder: (context, constraints) => Wrap(
        runSpacing: format == ShareFormat.square ? 10 : 16,
        children: [
          for (final (caption, text, unit) in stats)
            SizedBox(
              width: constraints.maxWidth / columns,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [label(caption), const SizedBox(height: 2), value(text, unit, s.stat)],
              ),
            ),
        ],
      ),
    );

    final distance = ('Distance', formatDistance(ride.distanceKm, units), distanceUnit(units));
    final time = ('Moving time', formatClock(ride.moving), null);
    final avg = ('Avg speed', formatSpeed(ride.averageKmh, units), speed);
    final top = ('Top speed', formatSpeed(ride.topKmh, units), speed);
    final lean = ('Max lean L · R', '${ride.maxLeanLeft}° · ${ride.maxLeanRight}°', null);
    final chartSamples = math.min(120, math.max(2, points.length));

    final List<Widget> body = switch (template) {
      ShareTemplate.route => [
        SizedBox(
          height: s.art,
          child: _RouteArt(points: track, look: look),
        ),
        hero('Distance', distance.$2, distance.$3),
        grid([time, avg, top, lean], 2),
      ],
      ShareTemplate.map => [
        Transform.translate(
          offset: Offset(-s.pad, 0),
          child: SizedBox(
            width: size.width,
            height: s.map,
            child: track.length < 2
                ? ColoredBox(color: look.faint)
                : _MapArt(points: track, dark: background != ShareBackground.light),
          ),
        ),
        hero(ride.bikeName.isEmpty ? 'Distance' : ride.bikeName, distance.$2, distance.$3),
        grid([time, avg, top, lean], 2),
      ],
      ShareTemplate.stats => [
        if (bikeModel.image != null)
          SizedBox(
            height: s.bike,
            child: Image.asset(
              look.cyber ? bikeModel.image!.replaceFirst('.png', '-neon.png') : bikeModel.image!,
              fit: BoxFit.contain,
            ),
          ),
        hero('Distance', distance.$2, distance.$3),
        grid([time, avg, top, lean], 2),
      ],
      ShareTemplate.speed => [
        hero('Top speed', top.$2, speed),
        SizedBox(
          height: s.art * 0.8,
          child: LineChart(
            values: _sample([for (final p in points) p.speedKmh], chartSamples),
            color: look.line,
            gridColor: look.faint,
            height: s.art * 0.8,
            strokeWidth: 3,
          ),
        ),
        grid([avg, distance, time], 3),
      ],
      ShareTemplate.lean => [
        hero('Max lean', '${math.max(ride.maxLeanLeft, ride.maxLeanRight)}°'),
        SizedBox(
          height: s.art * 0.8,
          child: LineChart(
            values: _sample([for (final p in points) p.lean ?? 0], chartSamples),
            color: look.line,
            gridColor: look.faint,
            centered: true,
            height: s.art * 0.8,
            strokeWidth: 3,
          ),
        ),
        grid([('Left', '${ride.maxLeanLeft}°', null), ('Right', '${ride.maxLeanRight}°', null), top], 3),
      ],
    };

    return SizedBox.fromSize(
      size: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (usePhoto) ...[
            Image.file(File(photoPath!), fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x59000000), Color(0x00000000), Color(0x99000000)],
                ),
              ),
            ),
          ] else if (look.vice)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF1B0B33), Color(0xFF5A1A6E), Color(0xFFE2457A), Color(0xFFFF9A3D)],
                  stops: [0, 0.5, 0.82, 1],
                ),
              ),
            )
          else if (look.cyber)
            CustomPaint(painter: _CyberGrid(look.background, look.faint))
          else
            ColoredBox(color: look.background),
          Padding(
            padding: EdgeInsets.all(s.pad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('RAIDER', style: style(15, FontWeight.w900, look.text, spacing: 3)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        formatRideDate(ride.startedAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: style(12, FontWeight.w600, look.muted),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                for (var i = 0; i < body.length; i++) ...[
                  if (i > 0) SizedBox(height: format == ShareFormat.square ? 10 : 18),
                  body[i],
                ],
                const Spacer(),
                Text(
                  ride.bikeName.isEmpty ? ride.route : '${ride.bikeName} · ${ride.route}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style(12, FontWeight.w600, look.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static List<double> _sample(List<double> values, int count) {
    if (values.length <= count) return values;
    final step = (values.length - 1) / (count - 1);
    return List.generate(count, (i) => values[(i * step).round()]);
  }
}

/// The ride's shape, drawn as a line on its own: no map, just the route.
class _RouteArt extends StatelessWidget {
  const _RouteArt({required this.points, required this.look});

  final List<LatLng> points;
  final _Look look;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _RoutePainter(points, look), size: Size.infinite);
}

class _RoutePainter extends CustomPainter {
  _RoutePainter(this.points, this.look);

  final List<LatLng> points;
  final _Look look;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    // Flat projection, squashing longitude by latitude so the shape isn't stretched.
    final k = math.cos(points.first.latitude * math.pi / 180);
    final xs = [for (final p in points) p.longitude * k], ys = [for (final p in points) -p.latitude];
    final minX = xs.reduce(math.min),
        maxX = xs.reduce(math.max),
        minY = ys.reduce(math.min),
        maxY = ys.reduce(math.max);
    final span = math.max(maxX - minX, maxY - minY);
    if (span == 0) return;
    final scale = math.min(size.width / math.max(maxX - minX, 1e-9), size.height / math.max(maxY - minY, 1e-9)) * 0.92;
    final ox = (size.width - (maxX - minX) * scale) / 2, oy = (size.height - (maxY - minY) * scale) / 2;
    Offset at(int i) => Offset(ox + (xs[i] - minX) * scale, oy + (ys[i] - minY) * scale);
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(at(i).dx, at(i).dy);
    }
    Paint stroke(Color c, double w, [double blur = 0]) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null;
    if (look.glow != null) canvas.drawPath(path, stroke(look.glow!, 8, 6));
    if (look.shadow) canvas.drawPath(path, stroke(const Color(0x59000000), 9));
    canvas.drawPath(path, stroke(look.line, 4.5));
    canvas.drawCircle(at(0), 6, Paint()..color = look.text);
    canvas.drawCircle(at(points.length - 1), 6, Paint()..color = look.line);
  }

  @override
  bool shouldRepaint(_RoutePainter old) => old.points != points || old.look != look;
}

/// The route over OpenStreetMap tiles, for the Map layout.
class _MapArt extends StatelessWidget {
  const _MapArt({required this.points, required this.dark});

  final List<LatLng> points;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: dark ? AppTheme.dark : AppTheme.light,
      child: Builder(
        builder: (context) => OsmMap(
          options: MapOptions(
            initialCameraFit: CameraFit.coordinates(
              coordinates: points,
              padding: const EdgeInsets.all(28),
              maxZoom: 17,
            ),
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
          ),
          children: [
            routeLayer(context, points, width: 5),
            MarkerLayer(markers: [startMarker(context, points.first), flagMarker(context, points.last)]),
          ],
        ),
      ),
    );
  }
}

/// A neon grid fading towards the horizon, for the Cyber look.
class _CyberGrid extends CustomPainter {
  _CyberGrid(this.background, this.line);

  final Color background, line;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    final paint = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (var x = 0.0; x <= size.width; x += 24) {
      canvas.drawLine(Offset(x, size.height * 0.55), Offset(x, size.height), paint);
    }
    for (var i = 0; i < 12; i++) {
      final y = size.height * 0.55 + math.pow(i / 11, 1.8) * size.height * 0.45;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(_CyberGrid old) => false;
}
