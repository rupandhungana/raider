import '../domain/models/app_settings.dart';

const _kmToMiles = 0.621371;
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String formatDistance(double km, Units units) => (units == Units.metric ? km : km * _kmToMiles).toStringAsFixed(1);

String distanceUnit(Units units) => units == Units.metric ? 'km' : 'mi';

String formatSpeed(double kmh, Units units) => (units == Units.metric ? kmh : kmh * _kmToMiles).round().toString();

String speedUnit(Units units) => units == Units.metric ? 'km/h' : 'mph';

String _two(int n) => n.toString().padLeft(2, '0');

/// A running clock: "24:18", or "1:04:22" past the hour.
String formatClock(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  return h > 0 ? '$h:${_two(m)}:${_two(s)}' : '$m:${_two(s)}';
}

/// Hours and minutes for totals: "11:42".
String formatHours(Duration d) => '${d.inHours}:${_two(d.inMinutes % 60)}';

/// "24 min" or "1 h 04 min".
String formatMinutes(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60;
  return h > 0 ? '$h h ${_two(m)} min' : '$m min';
}

String formatTime(DateTime t) {
  final hour = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$hour:${_two(t.minute)} ${t.hour < 12 ? 'AM' : 'PM'}';
}

/// "Today, 6:24 PM", "Yesterday, 6:24 PM", otherwise "Sun, 14 Sep".
String formatRideDate(DateTime t, {DateTime? now}) {
  final today = _day(now ?? DateTime.now());
  final days = today.difference(_day(t)).inDays;
  if (days == 0) return 'Today, ${formatTime(t)}';
  if (days == 1) return 'Yesterday, ${formatTime(t)}';
  return '${_weekdays[t.weekday - 1]}, ${t.day} ${_months[t.month - 1]}';
}

String monthName(int month) => _monthNames[month - 1];

String weekdayInitial(DateTime t) => _weekdays[t.weekday - 1].substring(0, 1);

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

/// Travel time for a route: "25 min", "1 h 5 min".
String formatTravelTime(double seconds) {
  final minutes = (seconds / 60).round().clamp(1, 1 << 30);
  if (minutes < 60) return '$minutes min';
  final rest = minutes % 60;
  return rest == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h $rest min';
}

const _litresPerGallon = 3.785411;

/// Volume of fuel: "4.2 L" or "1.11 gal".
String formatFuel(double litres, Units units) =>
    units == Units.metric ? '${litres.toStringAsFixed(1)} L' : '${(litres / _litresPerGallon).toStringAsFixed(2)} gal';

String fuelUnit(Units units) => units == Units.metric ? 'Litres' : 'Gallons';

/// Converts what the rider typed in their units back to litres.
double litresFrom(double value, Units units) => units == Units.metric ? value : value * _litresPerGallon;

/// Fuel economy: "38.5 km/L" or "90.6 mpg".
String formatEconomy(double kmPerLitre, Units units) => units == Units.metric
    ? '${kmPerLitre.toStringAsFixed(1)} km/L'
    : '${(kmPerLitre * _kmToMiles * _litresPerGallon).toStringAsFixed(1)} mpg';

/// Distance in the rider's units, rounded to a whole number with thousands separators: "12,480".
String formatWholeDistance(double km, Units units) {
  final value = (units == Units.metric ? km : km * _kmToMiles).round();
  return value.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
}

/// Converts a distance the rider typed in their units back to kilometres.
double kmFrom(double value, Units units) => units == Units.metric ? value : value / _kmToMiles;

/// Seconds as "45 s" or "3 min 05 s", for time lost in traffic.
String formatSeconds(double seconds) {
  final s = seconds.round();
  return s >= 60 ? '${s ~/ 60} min ${_two(s % 60)} s' : '$s s';
}
