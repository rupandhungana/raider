import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/logic/ride_analysis.dart';
import '../../domain/models/app_settings.dart';
import '../../shared/format.dart';

const _ink = PdfColor.fromInt(0xFF15171C);
const _muted = PdfColor.fromInt(0xFF5B616D);
const _rule = PdfColor.fromInt(0xFFE2E5EA);
const _accent = PdfColor.fromInt(0xFF2A5BE8);
const _day = PdfColor.fromInt(0xFF9A5B00);

/// A one-to-two page PDF of the rider's rides: when traffic slows them, where
/// they stop, how fast they ride, and a ride log.
Future<Uint8List> buildRideReport(RideAnalysis a, {required Units units, required String bike, DateTime? now}) {
  final unit = speedUnit(units);
  final dist = distanceUnit(units);
  String speed(double? kmh) => kmh == null ? '–' : formatSpeed(kmh, units);
  final first = a.rides.firstOrNull?.ride.startedAt;
  final last = a.rides.lastOrNull?.ride.startedAt;
  final range = first == null
      ? ''
      : _date(first) == _date(last!)
      ? _date(first)
      : '${_date(first)} to ${_date(last)}';
  final meta = [
    if (bike.trim().isNotEmpty) bike.trim(),
    if (range.isNotEmpty) range,
    'made ${_longDate(now ?? DateTime.now())}',
  ].join(' · ');

  pw.Widget card(String value, String label, {PdfColor color = _ink, double size = 17}) => pw.Expanded(
    child: pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: pw.BoxDecoration(border: pw.Border.all(color: _rule), borderRadius: pw.BorderRadius.circular(6)),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(value, style: pw.TextStyle(fontSize: size, fontWeight: pw.FontWeight.bold, color: color)),
          pw.SizedBox(height: 2),
          pw.Text(label, style: const pw.TextStyle(fontSize: 9, color: _muted)),
        ],
      ),
    ),
  );

  // Return a flat list so MultiPage can split long tables across pages.
  List<pw.Widget> section(String title, List<pw.Widget> children) => [
    pw.Padding(
      padding: const pw.EdgeInsets.only(top: 20, bottom: 8),
      child: pw.Text(title, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
    ),
    ...children,
  ];

  pw.Widget table(List<String> headers, List<List<String>> rows, {Set<int> numeric = const {}}) => pw.TableHelper.fromTextArray(
    headers: headers,
    data: rows,
    border: null,
    headerStyle: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold, color: _muted),
    cellStyle: const pw.TextStyle(fontSize: 9.5),
    headerDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _rule))),
    rowDecoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _rule, width: 0.5))),
    cellAlignments: {for (final i in numeric) i: pw.Alignment.centerRight},
    headerAlignments: {for (final i in numeric) i: pw.Alignment.centerRight},
    cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
  );

  pw.Widget note(String text) =>
      pw.Padding(padding: const pw.EdgeInsets.only(top: 6), child: pw.Text(text, style: const pw.TextStyle(fontSize: 9, color: _muted)));

  final total = a.histogram.fold<double>(0, (s, x) => s + x);
  final bars = a.histogram.take(11).toList();
  final peak = bars.fold<double>(0, (m, x) => x > m ? x : m);

  final doc = pw.Document(title: 'Raider ride report', author: 'Raider');
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.copyWith(marginLeft: 40, marginRight: 40, marginTop: 36, marginBottom: 36),
      theme: pw.ThemeData.withFont().copyWith(defaultTextStyle: const pw.TextStyle(fontSize: 10, color: _ink)),
      footer: (context) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 8),
        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: _rule))),
        child: pw.Text(
          'Raider · from GPS recorded on this phone, about one fix per second. Place names © OpenStreetMap '
          'contributors. Page ${context.pageNumber} of ${context.pagesCount}.',
          style: const pw.TextStyle(fontSize: 8, color: _muted),
        ),
      ),
      build: (context) => [
        pw.Text('Ride report', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
        pw.Text(meta, style: const pw.TextStyle(color: _muted)),
        pw.SizedBox(height: 14),
        pw.Row(
          children: [
            card('${a.rides.length}', 'rides'),
            pw.SizedBox(width: 8),
            card('${formatDistance(a.totalKm, units)} $dist', 'ridden'),
            pw.SizedBox(width: 8),
            card(formatClock(a.moving), 'moving'),
            pw.SizedBox(width: 8),
            card(formatSeconds(a.stoppedSeconds), 'stopped in traffic'),
          ],
        ),
        ...section('Day and night', [
          pw.Row(
            children: [
              card('${speed(a.dayKmh)} $unit', 'average moving speed by day · ${a.dayRides.length} rides', color: _day, size: 24),
              pw.SizedBox(width: 8),
              card(
                '${speed(a.nightKmh)} $unit',
                'at night (after about 6:15 PM) · ${a.nightRides.length} rides',
                color: _accent,
                size: 24,
              ),
            ],
          ),
        ]),
        ...section('Speed by start time', [
          table(
            ['TIME OF DAY', 'HOURS', 'RIDES', 'AVG MOVING SPEED'],
            [
              for (final b in a.bands)
                [b.label, b.hours, '${b.rides}', b.rides == 0 ? 'no rides' : '${speed(b.kmh)} $unit'],
            ],
            numeric: {2, 3},
          ),
        ]),
        ...section('Chokepoints', [
          if (a.chokepoints.isEmpty)
            pw.Text('No stops of 15 seconds or more.', style: const pw.TextStyle(color: _muted))
          else
            table(
              ['WHERE YOU STOPPED', 'STOPS', 'TIME LOST', 'WHEN'],
              [
                for (final c in a.chokepoints)
                  [
                    c.name ?? '${c.point.latitude.toStringAsFixed(4)}, ${c.point.longitude.toStringAsFixed(4)}',
                    '${c.count}',
                    formatSeconds(c.seconds),
                    _whenList(c.times),
                  ],
              ],
              numeric: {1, 2, 3},
            ),
          if (a.crawls.isNotEmpty)
            note(
              'Longest stop-and-go crawls (5 to 15 km/h): '
              '${a.crawls.map((c) => '${formatSeconds(c.seconds)} on ${_date(c.at)} at ${formatTime(c.at)}').join('; ')}.',
            ),
          note('A stop is under 5 km/h for 15 seconds or more. Stops within 150 m are grouped.'),
        ]),
        ...section('Share of riding time by speed ($unit)', [
          pw.SizedBox(
            height: 120,
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < bars.length; i++)
                  pw.Expanded(
                    child: pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(horizontal: 3),
                      child: pw.Column(
                        mainAxisAlignment: pw.MainAxisAlignment.end,
                        children: [
                          if (total > 0 && bars[i] / total >= 0.01)
                            pw.Text('${(bars[i] / total * 100).round()}%', style: const pw.TextStyle(fontSize: 7, color: _muted)),
                          pw.Container(
                            height: peak == 0 ? 0 : bars[i] / peak * 90,
                            decoration: pw.BoxDecoration(
                              color: i >= 4 ? _accent : const PdfColor.fromInt(0xFF9AA8C7),
                              borderRadius: pw.BorderRadius.circular(2),
                            ),
                          ),
                          pw.SizedBox(height: 3),
                          pw.Text(formatSpeed(i * 10.0, units), style: const pw.TextStyle(fontSize: 7, color: _muted)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          note(
            'Top speed ${speed(a.topKmh)} $unit · ${a.hardBrakes} hard stops · ${a.hardLaunches} hard launches · '
            'max lean ${a.maxLeanLeft}° left, ${a.maxLeanRight}° right.',
          ),
        ]),
        ...section('Rides', [
          if (a.rides.isEmpty)
            pw.Text('No rides recorded yet.', style: const pw.TextStyle(color: _muted))
          else
            table(
              ['DATE', 'START', '', 'DISTANCE', 'AVG MOVING', 'TOP', 'STOPPED'],
              [
                for (final r in a.rides)
                  [
                    _date(r.ride.startedAt),
                    formatTime(r.ride.startedAt),
                    r.night ? 'Night' : 'Day',
                    '${formatDistance(r.ride.distanceKm, units)} $dist',
                    '${speed(r.ride.averageKmh)} $unit',
                    '${speed(r.ride.topKmh)} $unit',
                    r.stoppedSeconds > 0 ? formatSeconds(r.stoppedSeconds) : '–',
                  ],
              ],
              numeric: {3, 4, 5, 6},
            ),
          if (a.excluded.isNotEmpty)
            note(
              '${a.excluded.length} ${a.excluded.length == 1 ? 'ride' : 'rides'} left out: '
              '${a.excluded.map((e) => '${_date(e.ride.startedAt)} ${formatTime(e.ride.startedAt)} (${e.reason.toLowerCase()})').join('; ')}.',
            ),
        ]),
      ],
    ),
  );
  return doc.save();
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _date(DateTime t) => '${_weekdays[t.weekday - 1]} ${t.day} ${_months[t.month - 1]}';
String _longDate(DateTime t) => '${t.day} ${monthName(t.month)} ${t.year}';

String _whenList(List<DateTime> times) {
  if (times.isEmpty) return '–';
  if (times.length <= 6) return times.map(formatTime).join(', ');
  return '${times.take(6).map(formatTime).join(', ')} (+${times.length - 6} more)';
}
