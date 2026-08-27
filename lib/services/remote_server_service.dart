import 'dart:convert';
import 'dart:io';
import 'dart:developer' as developer;

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:farm_gate_app/models/order.dart';
import 'package:farm_gate_app/models/commitment.dart';
import 'package:farm_gate_app/models/farmer.dart';

class RemoteServerService {
  // Local backend repository path used for development and as the default
  // server fallback when the app is running on the same machine.
  final String serverPath = r'D:\MULEKS\farmgate_serve';
  DateTime? _lastNewOrdersRequestAtUtc;

  static const String forwardedServerBaseUrl = 'http://192.168.137.1:3000';

  static bool isSuccessfulStatusCode(int statusCode) {
    return statusCode >= 200 && statusCode < 300 || statusCode == 304;
  }

  static List<String> parseTunnelBaseUrls(String payload) {
    final urls = <String>{};
    try {
      final decoded = jsonDecode(payload);
      if (decoded is Map<String, dynamic>) {
        final tunnels = decoded['tunnels'];
        if (tunnels is List) {
          for (final tunnel in tunnels) {
            if (tunnel is Map) {
              final publicUrl = tunnel['public_url'];
              if (publicUrl is String && publicUrl.trim().isNotEmpty) {
                urls.add(publicUrl.trim().replaceAll(RegExp(r'\/$'), ''));
              }
            }
          }
        }
      }
    } catch (_) {
      // ignore malformed tunnel payloads
    }
    return urls.toList();
  }

  static Future<List<String>> _discoverTunnelBaseUrls() async {
    final urls = <String>{};
    const endpoints = <String>[
      'http://127.0.0.1:4040/api/tunnels',
      'http://localhost:4040/api/tunnels',
    ];

    for (final endpoint in endpoints) {
      try {
        final response = await http.get(Uri.parse(endpoint)).timeout(const Duration(seconds: 1));
        if (response.statusCode >= 200 && response.statusCode < 300) {
          urls.addAll(parseTunnelBaseUrls(response.body));
        }
      } catch (_) {
        // ignore unavailable tunnel dashboard
      }
    }

    return urls.toList();
  }

  static Future<List<String>> buildCandidateBaseUrls(String? configured, bool localPathExists) async {
    final candidates = <String>{};
    final normalizedConfigured = configured?.trim().replaceAll(RegExp(r'\/$'), '');
    if (normalizedConfigured != null && normalizedConfigured.isNotEmpty) {
      candidates.add(normalizedConfigured);
    }

    candidates.addAll(await _discoverTunnelBaseUrls());

    // Always include the main remote server URL
    candidates.add(forwardedServerBaseUrl);

    if (candidates.isEmpty) {
      candidates.add(forwardedServerBaseUrl);
    }

    return candidates.toList();
  }

  Future<String> _baseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final configured = prefs.getString('server_base_url')?.trim();
    final normalizedConfigured = configured?.replaceAll(RegExp(r'\/$'), '');
    final baseUrl = (normalizedConfigured != null && normalizedConfigured.isNotEmpty)
        ? normalizedConfigured
        : forwardedServerBaseUrl;

    developer.log('Using server base URL: $baseUrl', name: 'RemoteServerService');
    return baseUrl;
  }

  Future<bool> isAvailable() async {
    final base = await _baseUrl();
    try {
      final uri = Uri.parse('$base/api/health');
      final resp = await http.get(uri).timeout(const Duration(seconds: 2));
      if (isSuccessfulStatusCode(resp.statusCode)) return true;
    } catch (_) {
      // ignore
    }

    try {
      final dir = Directory(serverPath);
      return await dir.exists();
    } catch (_) {
      return false;
    }
  }

  Future<String> getBaseUrl() async {
    return await _baseUrl();
  }

  Future<void> setBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    final normalizedUrl = url.trim().replaceAll(RegExp(r'\/$'), '');
    await prefs.setString('server_base_url', normalizedUrl);
  }

  List<Order> _filterDemoOrders(List<Order> orders) {
    return orders.where((order) {
      final source = order.serverId?.toUpperCase() ?? '';
      if (source.contains('ICM-2026-')) {
        return false;
      }
      return true;
    }).toList();
  }

  void _logOrderArrival(String source, List<Order> orders) {
    final now = DateTime.now().toUtc();
    for (final order in orders) {
      final createdAt = order.createdAt.toUtc();
      final latencyMs = now.difference(createdAt).inMilliseconds;
      developer.log(
        '[order-latency] client-fetched source=$source order=${order.serverId ?? order.id} createdAt=${order.createdAt.toIso8601String()} receivedAt=${now.toIso8601String()} latencyMs=$latencyMs',
        name: 'OrderLatency',
      );
    }
  }

  Future<List<Order>> fetchOpenOrders() async {
    final base = await _baseUrl();
    final uri = Uri.parse('$base/api/orders');
    try {
      developer.log('Fetching orders from: $uri', name: 'RemoteServerService');
      final resp = await http.get(uri).timeout(const Duration(seconds: 4));
      developer.log('Orders response status: ${resp.statusCode}', name: 'RemoteServerService');
      developer.log('Orders response body: ${resp.body}', name: 'RemoteServerService');
      if (isSuccessfulStatusCode(resp.statusCode)) {
        final decoded = jsonDecode(resp.body);
        developer.log('Decoded response type: ${decoded.runtimeType}', name: 'RemoteServerService');
        developer.log('Decoded response keys (if Map): ${decoded is Map ? decoded.keys : 'N/A'}', name: 'RemoteServerService');
        
        if (decoded is Map<String, dynamic>) {
          final orders = decoded['orders'] as List<dynamic>?;
          if (orders != null) {
            developer.log('Found ${orders.length} orders in "orders" field', name: 'RemoteServerService');
            final results = <Order>[];
            for (final e in orders) {
              try {
                final item = Map<String, dynamic>.from(e as Map);
                results.add(Order.fromTraceMarkBackend(item));
              } catch (err, st2) {
                developer.log('Failed to parse order item: $e', name: 'RemoteServerService', error: err, stackTrace: st2);
              }
            }
            return _filterDemoOrders(results);
          }
          if (decoded['data'] is List) {
            developer.log('Found ${(decoded['data'] as List).length} orders in "data" field', name: 'RemoteServerService');
            final filtered = _filterDemoOrders((decoded['data'] as List<dynamic>)
                .map((e) => Order.fromJson(e as Map<String, dynamic>))
                .toList());
            _logOrderArrival('fetchOpenOrders', filtered);
            return filtered;
          }
          developer.log('Map keys found: ${decoded.keys.toList()}', name: 'RemoteServerService');
        }
        if (decoded is List) {
          developer.log('Found ${decoded.length} orders in root list', name: 'RemoteServerService');
          final filtered = _filterDemoOrders(decoded
              .map((e) => Order.fromJson(e as Map<String, dynamic>))
              .toList());
          _logOrderArrival('fetchOpenOrders', filtered);
          return filtered;
        }
      }
      developer.log('Unable to parse orders response - status: ${resp.statusCode}', name: 'RemoteServerService');
    } catch (e, st) {
      developer.log('Error fetching orders: $e\nStacktrace: $st', name: 'RemoteServerService', error: e, stackTrace: st);
    }
    return [];
  }

  /// Fetch orders directly from a full URL. Useful for targeting
  /// alternative endpoints (e.g. a nav endpoint on a separate server).
  Future<List<Order>> fetchOrdersFromUrl(String url) async {
    try {
      final uri = Uri.parse(url);
      developer.log('Fetching orders from custom URL: $uri', name: 'RemoteServerService');
      final resp = await http.get(uri).timeout(const Duration(seconds: 4));
      developer.log('Custom orders response status: ${resp.statusCode}', name: 'RemoteServerService');
      if (isSuccessfulStatusCode(resp.statusCode)) {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map<String, dynamic>) {
          final orders = decoded['orders'] as List<dynamic>?;
          if (orders != null) {
            final results = <Order>[];
            for (final e in orders) {
              try {
                final item = Map<String, dynamic>.from(e as Map);
                results.add(Order.fromTraceMarkBackend(item));
              } catch (err, st2) {
                developer.log('Failed to parse order item: $e', name: 'RemoteServerService', error: err, stackTrace: st2);
              }
            }
            return results;
          }
          if (decoded['data'] is List) {
            return (decoded['data'] as List<dynamic>)
                .map((e) => Order.fromJson(e as Map<String, dynamic>))
                .toList();
          }
        }
        if (decoded is List) {
          return decoded
              .map((e) => Order.fromJson(e as Map<String, dynamic>))
              .toList();
        }
      }
      developer.log('Unable to parse custom orders response - status: ${resp.statusCode}', name: 'RemoteServerService');
    } catch (e, st) {
      developer.log('Error fetching custom orders: $e\nStacktrace: $st', name: 'RemoteServerService', error: e, stackTrace: st);
    }
    return [];
  }

  Future<List<Order>> fetchNewOrders() async {
    final base = await _baseUrl();
    final queryParameters = <String, String>{};
    if (_lastNewOrdersRequestAtUtc != null) {
      queryParameters['since'] = _lastNewOrdersRequestAtUtc!.toUtc().toIso8601String();
    }
    final uri = Uri.parse('$base/api/orders/new').replace(queryParameters: queryParameters.isEmpty ? null : queryParameters);
    try {
      developer.log('Fetching new orders from: $uri', name: 'RemoteServerService');
      final resp = await http.get(uri).timeout(const Duration(seconds: 4));
      developer.log('New orders response status: ${resp.statusCode}', name: 'RemoteServerService');
      developer.log('New orders response body: ${resp.body}', name: 'RemoteServerService');
      if (isSuccessfulStatusCode(resp.statusCode)) {
        final decoded = jsonDecode(resp.body);
        developer.log('Decoded response type: ${decoded.runtimeType}', name: 'RemoteServerService');
        developer.log('Decoded response keys (if Map): ${decoded is Map ? decoded.keys : 'N/A'}', name: 'RemoteServerService');
        
        if (decoded is Map<String, dynamic>) {
          final orders = decoded['orders'] as List<dynamic>?;
          if (orders != null) {
            developer.log('Found ${orders.length} new orders in "orders" field', name: 'RemoteServerService');
            final results = <Order>[];
            for (final e in orders) {
              try {
                final item = Map<String, dynamic>.from(e as Map);
                results.add(Order.fromTraceMarkBackend(item));
              } catch (err, st2) {
                developer.log('Failed to parse new order item: $e', name: 'RemoteServerService', error: err, stackTrace: st2);
              }
            }
            if (results.isNotEmpty) {
              _lastNewOrdersRequestAtUtc = DateTime.now().toUtc();
            }
            return _filterDemoOrders(results);
          }
          if (decoded['data'] is List) {
            developer.log('Found ${(decoded['data'] as List).length} new orders in "data" field', name: 'RemoteServerService');
            final results = (decoded['data'] as List<dynamic>)
                .map((e) => Order.fromJson(e as Map<String, dynamic>))
                .toList();
            if (results.isNotEmpty) {
              _lastNewOrdersRequestAtUtc = DateTime.now().toUtc();
            }
            return _filterDemoOrders(results);
          }
          developer.log('Map keys found: ${decoded.keys.toList()}', name: 'RemoteServerService');
        }
        if (decoded is List) {
          developer.log('Found ${decoded.length} new orders in root list', name: 'RemoteServerService');
          final results = decoded
              .map((e) => Order.fromJson(e as Map<String, dynamic>))
              .toList();
          if (results.isNotEmpty) {
            _lastNewOrdersRequestAtUtc = DateTime.now().toUtc();
          }
          final filtered = _filterDemoOrders(results);
          _logOrderArrival('fetchNewOrders', filtered);
          return filtered;
        }
      }
      developer.log('Unable to parse new orders response - status: ${resp.statusCode}', name: 'RemoteServerService');
    } catch (e, st) {
      developer.log('Error fetching new orders: $e\nStacktrace: $st', name: 'RemoteServerService', error: e, stackTrace: st);
    }
    return [];
  }

  /// Fetch commitments from remote server
  Future<List<Commitment>> fetchCommitments() async {
    final base = await _baseUrl();
    final uri = Uri.parse('$base/api/commitments');
    try {
      developer.log('Fetching commitments from: $uri', name: 'RemoteServerService');
      final resp = await http.get(uri).timeout(const Duration(seconds: 4));
      developer.log('Commitments response status: ${resp.statusCode}', name: 'RemoteServerService');
      if (isSuccessfulStatusCode(resp.statusCode)) {
        final decoded = jsonDecode(resp.body);
        if (decoded is List) {
          return decoded.map((e) => Commitment.fromJson(e as Map<String, dynamic>)).toList();
        }
        if (decoded is Map && decoded['data'] is List) {
          return (decoded['data'] as List).map((e) => Commitment.fromJson(e as Map<String, dynamic>)).toList();
        }
      }
    } catch (e, st) {
      developer.log('Error fetching commitments: $e', name: 'RemoteServerService', error: e, stackTrace: st);
    }
    return [];
  }

  /// Fetch products from remote server
  Future<List<Map<String, dynamic>>> fetchProducts() async {
    final base = await _baseUrl();
    final uri = Uri.parse('$base/api/products');
    try {
      developer.log('Fetching products from: $uri', name: 'RemoteServerService');
      final resp = await http.get(uri).timeout(const Duration(seconds: 4));
      developer.log('Products response status: ${resp.statusCode}', name: 'RemoteServerService');
      if (isSuccessfulStatusCode(resp.statusCode)) {
        final decoded = jsonDecode(resp.body);
        if (decoded is List) {
          return List<Map<String, dynamic>>.from(decoded);
        }
        if (decoded is Map && decoded['data'] is List) {
          return List<Map<String, dynamic>>.from(decoded['data']);
        }
      }
    } catch (e, st) {
      developer.log('Error fetching products: $e', name: 'RemoteServerService', error: e, stackTrace: st);
    }
    return [];
  }

  Future<Farmer?> loginFarmer(String phone, String password) async {
    if (phone.isEmpty || password.isEmpty) return null;
    final base = await _baseUrl();
    final endpoints = [
      '/api/auth/login',
      '/api/login',
      '/api/authenticate',
      '/api/farmers/login',
    ];
    developer.log('Attempting login for $phone at base URL: $base', name: 'RemoteServerService');
    
    for (final path in endpoints) {
      try {
        final uri = Uri.parse('$base$path');
        developer.log('Trying login endpoint: $uri', name: 'RemoteServerService');
        final resp = await http.post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'phone': phone, 'password': password}),
        ).timeout(const Duration(seconds: 5));
        
        developer.log('Login response status: ${resp.statusCode}', name: 'RemoteServerService');
        developer.log('Login response body: ${resp.body}', name: 'RemoteServerService');
        
        if (!isSuccessfulStatusCode(resp.statusCode)) {
          developer.log('Status code not successful, trying next endpoint', name: 'RemoteServerService');
          continue;
        }
        
        final decoded = jsonDecode(resp.body);
        developer.log('Decoded response, attempting to parse farmer', name: 'RemoteServerService');
        final farmer = _parseFarmerFromResponse(decoded);
        if (farmer != null) {
          developer.log('Successfully logged in: ${farmer.name}', name: 'RemoteServerService');
          return farmer;
        }
        developer.log('Parser returned null, trying next endpoint', name: 'RemoteServerService');
      } catch (e, st) {
        developer.log('Login endpoint error: $e\n$st', name: 'RemoteServerService', error: e, stackTrace: st);
        continue;
      }
    }
    developer.log('All login endpoints failed', name: 'RemoteServerService');
    return null;
  }

  Future<Farmer?> registerFarmer(Farmer farmer, String password) async {
    final base = await _baseUrl();
    final endpoints = [
      '/api/auth/register',
      '/api/register',
      '/api/farmers/register',
    ];
    for (final path in endpoints) {
      try {
        final uri = Uri.parse('$base$path');
        // Send a minimal payload for registration to avoid sending local-only fields
        final body = {
          'name': farmer.name,
          'phone': farmer.phone,
          'nationalId': farmer.nationalId,
          'email': farmer.email,
          'address': farmer.address,
          'gpsLatitude': farmer.gpsLatitude,
          'gpsLongitude': farmer.gpsLongitude,
          'role': farmer.role,
          'password': password,
        };
        developer.log('Registering farmer to endpoint: $uri', name: 'RemoteServerService');
        developer.log('Register payload keys: ${body.keys.toList()}', name: 'RemoteServerService');
        final resp = await http.post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        ).timeout(const Duration(seconds: 5));
        developer.log('Register response status: ${resp.statusCode}', name: 'RemoteServerService');
        developer.log('Register response body: ${resp.body}', name: 'RemoteServerService');
        if (!isSuccessfulStatusCode(resp.statusCode)) continue;
        final decoded = jsonDecode(resp.body);
        final savedFarmer = _parseFarmerFromResponse(decoded);
        if (savedFarmer != null) {
          return savedFarmer;
        }
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  Future<Farmer?> sendFarmerFromPayload(Map<String, dynamic> payload) async {
    final base = await _baseUrl();
    final endpoints = [
      '/api/auth/register',
      '/api/register',
      '/api/farmers/register',
    ];

    for (final path in endpoints) {
      try {
        final uri = Uri.parse('$base$path');
        final body = <String, dynamic>{
          'name': payload['name'],
          'phone': payload['phone'],
          'nationalId': payload['national_id'] ?? payload['nationalId'],
          'email': payload['email'] ?? payload['email_address'],
          'address': payload['address'] ?? payload['home_address'],
          'gpsLatitude': payload['gps_latitude'] ?? payload['gpsLatitude'],
          'gpsLongitude': payload['gps_longitude'] ?? payload['gpsLongitude'],
          'role': payload['role'],
        };
        if (payload.containsKey('password')) {
          body['password'] = payload['password'];
        }
        if (payload.containsKey('password_hash')) {
          body['password_hash'] = payload['password_hash'];
        }
        developer.log('Syncing farmer from payload to endpoint: $uri', name: 'RemoteServerService');
        developer.log('Register payload keys: ${body.keys.toList()}', name: 'RemoteServerService');

        final resp = await http.post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        ).timeout(const Duration(seconds: 5));

        developer.log('Send farmer payload response status: ${resp.statusCode}', name: 'RemoteServerService');
        developer.log('Send farmer payload response body: ${resp.body}', name: 'RemoteServerService');

        if (!isSuccessfulStatusCode(resp.statusCode)) continue;
        final decoded = jsonDecode(resp.body);
        final savedFarmer = _parseFarmerFromResponse(decoded);
        if (savedFarmer != null) {
          return savedFarmer;
        }
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  Future<bool> registerFcmToken(String farmerId, String fcmToken) async {
    final base = await _baseUrl();
    final uri = Uri.parse('$base/api/notifications/register-token');
    try {
      final resp = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'farmerId': farmerId,
          'fcmToken': fcmToken,
        }),
      ).timeout(const Duration(seconds: 5));
      return isSuccessfulStatusCode(resp.statusCode);
    } catch (_) {
      return false;
    }
  }

  Farmer? _parseFarmerFromResponse(dynamic decoded) {
    developer.log('Parsing farmer response: $decoded', name: 'RemoteServerService');
    
    if (decoded is Map<String, dynamic>) {
      if (decoded.containsKey('farmer')) {
        developer.log('Found farmer in "farmer" key', name: 'RemoteServerService');
        return Farmer.fromJson(Map<String, dynamic>.from(decoded['farmer'] as Map));
      }
      if (decoded.containsKey('data') && decoded['data'] is Map<String, dynamic>) {
        developer.log('Found farmer in "data" key', name: 'RemoteServerService');
        try {
          final farmer = Farmer.fromJson(Map<String, dynamic>.from(decoded['data'] as Map));
          developer.log('Successfully parsed farmer: ${farmer.name} (${farmer.phone})', name: 'RemoteServerService');
          return farmer;
        } catch (e, st) {
          developer.log('Error parsing farmer from data: $e\n$st', name: 'RemoteServerService', error: e, stackTrace: st);
          return null;
        }
      }
      if (decoded.containsKey('user')) {
        developer.log('Found farmer in "user" key', name: 'RemoteServerService');
        final user = decoded['user'];
        if (user is Map<String, dynamic>) return Farmer.fromJson(user);
        if (user is Map) {
          final converted = <String, dynamic>{};
          user.forEach((k, v) => converted[k.toString()] = v);
          return Farmer.fromJson(converted);
        }
      }
      if (decoded.containsKey('name') && decoded.containsKey('phone')) {
        developer.log('Found farmer in root keys', name: 'RemoteServerService');
        return Farmer.fromJson(decoded);
      }
      developer.log('No farmer data found in response keys: ${decoded.keys.toList()}', name: 'RemoteServerService');
    }
    developer.log('Response is not a Map', name: 'RemoteServerService');
    return null;
  }

  Future<bool> sendCommitment(Commitment c) async {
    final base = await _baseUrl();
    final uri = Uri.parse('$base/api/commitments');
    try {
      final body = jsonEncode({
        'order_id': c.orderId,
        'order_server_id': c.orderServerId,
        'farmer_id': c.farmerId,
        'quantity_offered': c.quantityOffered,
        'committed_at': c.committedAt,
      });
      final resp = await http.post(uri, headers: {'Content-Type': 'application/json'}, body: body).timeout(const Duration(seconds: 4));
      if (isSuccessfulStatusCode(resp.statusCode)) {
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<Map<String, dynamic>?> sendCommitmentFromPayload(Map<String, dynamic> payload) async {
    final base = await _baseUrl();
    final uri = Uri.parse('$base/api/commitments');
    try {
      final body = jsonEncode(payload);
      final resp = await http.post(uri, headers: {'Content-Type': 'application/json'}, body: body).timeout(const Duration(seconds: 4));
      if (isSuccessfulStatusCode(resp.statusCode)) {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return {'result': decoded};
      }
    } catch (_) {}
    return null;
  }

  Future<Map<String, dynamic>?> sendDeliveryRequestFromPayload(Map<String, dynamic> payload) async {
    final base = await _baseUrl();
    final uri = Uri.parse('$base/api/delivery_requests');
    try {
      final enrichedPayload = {
        ...payload,
        'quantityRequested': payload['quantityRequested'] ?? payload['quantity_requested'] ?? payload['quantity_offered'] ?? payload['quantity'],
        'quantity_requested': payload['quantity_requested'] ?? payload['quantityRequested'] ?? payload['quantity_offered'] ?? payload['quantity'],
        'orderReference': payload['orderReference'] ?? payload['order_reference'] ?? payload['orderId']?.toString() ?? payload['order_id']?.toString() ?? payload['order_server_id']?.toString(),
        'order_reference': payload['order_reference'] ?? payload['orderReference'] ?? payload['orderId']?.toString() ?? payload['order_id']?.toString() ?? payload['order_server_id']?.toString(),
        'farmerId': payload['farmerId'] ?? payload['farmer_id'] ?? payload['farmerid'] ?? payload['farmerServerId'] ?? payload['farmer_server_id'],
        'farmer_id': payload['farmer_id'] ?? payload['farmerId'] ?? payload['farmerid'] ?? payload['farmerServerId'] ?? payload['farmer_server_id'],
      };
      final body = jsonEncode(enrichedPayload);
      final resp = await http.post(uri, headers: {'Content-Type': 'application/json'}, body: body).timeout(const Duration(seconds: 4));
      if (isSuccessfulStatusCode(resp.statusCode)) {
        final decoded = jsonDecode(resp.body);
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return {'result': decoded};
      }
    } catch (_) {}
    return null;
  }

  Future<List<Map<String, dynamic>>> fetchDeliveryRequests(int actorId, {String? status}) async {
    List<Map<String, dynamic>> normalize(dynamic data, String sourceDescription) {
      final normalized = <Map<String, dynamic>>[];
      if (data is Map<String, dynamic>) {
        normalized.add(data);
        return normalized;
      }
      if (data is Map) {
        try {
          normalized.add(Map<String, dynamic>.from(data));
        } catch (_) {
          developer.log(
            '❌ Skipping delivery request object with invalid map data from $sourceDescription: ${data.runtimeType}',
            name: 'RemoteServerService',
          );
        }
        return normalized;
      }
      if (data is String) {
        try {
          final decoded = jsonDecode(data);
          return normalize(decoded, sourceDescription);
        } catch (_) {
          developer.log(
            '❌ Skipping delivery request string payload from $sourceDescription because it is not valid JSON: $data',
            name: 'RemoteServerService',
          );
          return normalized;
        }
      }
      if (data is List) {
        for (final item in data) {
          if (item is Map<String, dynamic>) {
            normalized.add(item);
          } else if (item is Map) {
            try {
              normalized.add(Map<String, dynamic>.from(item));
            } catch (_) {
              developer.log(
                '❌ Skipping delivery request list item with invalid map data from $sourceDescription: ${item.runtimeType}',
                name: 'RemoteServerService',
              );
            }
          } else if (item is String) {
            try {
              final decodedItem = jsonDecode(item);
              normalized.addAll(normalize(decodedItem, '$sourceDescription (nested string)'));
            } catch (_) {
              developer.log(
                '❌ Skipping delivery request list item from $sourceDescription because it is not valid JSON: $item',
                name: 'RemoteServerService',
              );
            }
          } else {
            developer.log(
              '❌ Skipping delivery request list item with unexpected type from $sourceDescription: ${item.runtimeType}',
              name: 'RemoteServerService',
            );
          }
        }
      }
      return normalized;
    }

    final base = await _baseUrl();
    final params = <String, String>{'actor_id': actorId.toString()};
    if (status != null && status.isNotEmpty) {
      params['status'] = status.toUpperCase();
    }
    final uri = Uri.parse('$base/api/delivery_requests?${Uri(queryParameters: params).query}');
    try {
      final resp = await http.get(uri).timeout(const Duration(seconds: 4));
      if (isSuccessfulStatusCode(resp.statusCode)) {
        final decoded = jsonDecode(resp.body);
        if (decoded is String) {
          try {
            final decodedJson = jsonDecode(decoded);
            return normalize(decodedJson, 'root string');
          } catch (_) {
            developer.log('❌ Unexpected delivery requests string response: ${resp.body}', name: 'RemoteServerService');
            return [];
          }
        }
        if (decoded is Map) {
          if (decoded['data'] is List) {
            return normalize(decoded['data'], 'data');
          }
          if (decoded['delivery_requests'] is List) {
            return normalize(decoded['delivery_requests'], 'delivery_requests');
          }
          if (decoded['delivery_requests'] is String) {
            try {
              final decodedRequests = jsonDecode(decoded['delivery_requests']);
              return normalize(decodedRequests, 'delivery_requests string');
            } catch (_) {
              developer.log('❌ Unexpected delivery_requests payload: ${decoded['delivery_requests']}', name: 'RemoteServerService');
              return [];
            }
          }
          if (decoded['data'] is String) {
            try {
              final decodedData = jsonDecode(decoded['data']);
              return normalize(decodedData, 'data string');
            } catch (_) {
              developer.log('❌ Unexpected data payload: ${decoded['data']}', name: 'RemoteServerService');
              return [];
            }
          }
        }

        final normalized = normalize(decoded, 'root');
        if (normalized.isEmpty) {
          developer.log('❌ Unexpected delivery requests response shape: ${resp.body}', name: 'RemoteServerService');
        }
        return normalized;
      }
      developer.log('❌ Delivery requests request failed with status: ${resp.statusCode}', name: 'RemoteServerService');
    } catch (e, st) {
      developer.log('❌ Error fetching delivery requests: $e\n$st', name: 'RemoteServerService');
    }
    return [];
  }

  /// Fetch approvals for a farmer (commitments that were approved on server).
  Future<List<Map<String, dynamic>>> fetchApprovalsForFarmer(int farmerId) async {
    final base = await _baseUrl();
    final uri = Uri.parse('$base/api/approvals?farmer_id=$farmerId');
    try {
      final resp = await http.get(uri).timeout(const Duration(seconds: 4));
      if (isSuccessfulStatusCode(resp.statusCode)) {
        final decoded = jsonDecode(resp.body);
        if (decoded is List) {
          return decoded.map((e) => e as Map<String, dynamic>).toList();
        }
        if (decoded is Map<String, dynamic>) {
          if (decoded['data'] is List) {
            return List<Map<String, dynamic>>.from(decoded['data']);
          }
          if (decoded['approvals'] is List) {
            return List<Map<String, dynamic>>.from(decoded['approvals']);
          }
        }
      }
    } catch (_) {}
    return [];
  }
}
