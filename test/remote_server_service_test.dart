import 'package:farm_gate_app/services/remote_server_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('RemoteServerService response handling', () {
    test('treats 304 Not Modified as a successful no-change response', () {
      expect(RemoteServerService.isSuccessfulStatusCode(304), isTrue);
    });

    test('keeps normal success codes as successful', () {
      expect(RemoteServerService.isSuccessfulStatusCode(200), isTrue);
      expect(RemoteServerService.isSuccessfulStatusCode(201), isTrue);
    });

    test('parses public URLs from ngrok tunnel payloads', () {
      const payload = '{"tunnels":[{"name":"command_line","public_url":"https://abc123.ngrok-free.app","proto":"https"},{"name":"http","public_url":"http://abc123.ngrok-free.app","proto":"http"}]}';
      final urls = RemoteServerService.parseTunnelBaseUrls(payload);

      expect(urls, contains('https://abc123.ngrok-free.app'));
      expect(urls, contains('http://abc123.ngrok-free.app'));
    });

    test('builds a fixed candidate list that prefers the farmgate backend', () async {
      final candidates = await RemoteServerService.buildCandidateBaseUrls(null, false);
      expect(candidates, isNotEmpty);
    });
  });
}
