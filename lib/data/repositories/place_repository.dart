import 'package:latlong2/latlong.dart';

import '../../domain/logic/map_links.dart';
import '../../domain/models/place.dart';
import '../services/place_search_service.dart';

/// Finds destinations: by name, by a dropped pin, or from a pasted maps link.
class PlaceRepository {
  PlaceRepository(this._service);

  final PlaceSearchService _service;

  Future<List<Place>> search(String query, {LatLng? near}) => _service.search(query, near: near);

  /// A name and address for a point, or null when the lookup finds nothing or fails.
  Future<({String name, String address})?> describe(LatLng point) async {
    try {
      return await _service.reverse(point);
    } on PlaceSearchException {
      return null;
    }
  }

  /// The destination in a pasted Apple Maps or Google Maps link, geo: URI or
  /// "lat, lon"; for a bare name, the best search match. Null if none.
  Future<Place?> fromShared(String text, {LatLng? near}) async {
    final shared = await resolveSharedPlace(text, _service.load);
    switch (shared) {
      case SharedPoint(:final point, :final name):
        final coords = '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';
        final described = name == null ? await describe(point) : null;
        return Place(
          id: 'shared:${point.latitude},${point.longitude}',
          name: name ?? described?.name ?? 'Shared place',
          address: described?.address ?? coords,
          point: point,
        );
      case SharedQuery(:final query):
        final matches = await search(query, near: near);
        return matches.firstOrNull;
      case null:
        return null;
    }
  }
}
