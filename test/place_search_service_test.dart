import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raider/data/services/place_search_service.dart';

void main() {
  test('Photon search identifies Raider with an app-specific user agent', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'photon.komoot.io');
      expect(request.url.path, '/api/');
      expect(request.headers['user-agent'], 'Raider/1.0 (com.rupandhungana.raider)');
      expect(request.headers['accept'], 'application/json');
      return http.Response('{"features":[]}', 200);
    });
    addTearDown(client.close);

    expect(await PlaceSearchService(client: client).search('Kathmandu'), isEmpty);
  });
}
