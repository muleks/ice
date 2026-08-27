import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io_client;
import 'package:farm_gate_app/models/order.dart';
import 'package:farm_gate_app/providers/incoming_order_provider.dart';
import 'package:farm_gate_app/viewmodels/order_viewmodel.dart';
import 'package:farm_gate_app/services/notification_service.dart';
import 'package:farm_gate_app/services/remote_server_service.dart';

final socketServiceProvider = Provider<SocketService>((ref) {
  final service = SocketService(ref);
  ref.onDispose(() async {
    await service.dispose();
  });
  return service;
});

class SocketService {
  final Ref ref;
  final StreamController<Map<String, dynamic>> _deliveryRequestUpdates =
      StreamController<Map<String, dynamic>>.broadcast();

  SocketService(this.ref);

  Stream<Map<String, dynamic>> get deliveryRequestUpdates => _deliveryRequestUpdates.stream;

  socket_io_client.Socket? _socket;
  bool _initialized = false;
  int? _registeredFarmerId;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    await NotificationService().initialize();
    await _connect();
  }

  Future<void> updateFarmerId(int? farmerId) async {
    if (_registeredFarmerId == farmerId) return;
    _registeredFarmerId = farmerId;
    if (_socket != null) {
      await disconnect();
      await _connect();
    }
  }

  Future<void> _connect() async {
    final ref = this.ref;
    try {
      final baseUrl = await RemoteServerService().getBaseUrl();
      if (baseUrl.isEmpty) return;

      final uri = Uri.parse(baseUrl);
      _socket = socket_io_client.io(
        uri.toString(),
        socket_io_client.OptionBuilder()
            .setTransports(['websocket'])
            .enableAutoConnect()
            .enableReconnection()
            .setQuery({'farmerId': _registeredFarmerId?.toString() ?? ''})
            .build(),
      );

      _socket?.onConnect((_) {
        debugPrint('Socket connected to $baseUrl');
        if (_registeredFarmerId != null) {
          _socket?.emit('farmer:register', {'farmerId': _registeredFarmerId});
        }
      });

      _socket?.onDisconnect((_) {
        debugPrint('Socket disconnected');
      });

      _socket?.on('order:new', (data) async {
        try {
          final orderMap = _extractPayload(data, 'order');
          final order = _parseOrder(orderMap);
          if (order != null) {
            await ref.read(orderViewModelProvider.notifier).mergeRemoteOrders([order]);
            ref.read(incomingOrderProvider.notifier).showIncomingOrder(order);
            await NotificationService().showOrderNotification(order);
          }
        } catch (e) {
          debugPrint('Socket order:new handler error: $e');
        }
      });

      _socket?.on('commitment:approved', (data) async {
        try {
          await NotificationService().showCommitmentNotification('APPROVED', _extractString(data, 'productType', 'commitment'));
        } catch (e) {
          debugPrint('Socket commitment:approved handler error: $e');
        }
      });

      _socket?.on('commitment:rejected', (data) async {
        try {
          await NotificationService().showCommitmentNotification('REJECTED', _extractString(data, 'productType', 'commitment'));
        } catch (e) {
          debugPrint('Socket commitment:rejected handler error: $e');
        }
      });

      _socket?.on('delivery_request:approved', (data) {
        final request = _extractPayload(data, 'deliveryRequest');
        if (request != null) _deliveryRequestUpdates.add(request);
      });

      _socket?.on('delivery_request:rejected', (data) {
        final request = _extractPayload(data, 'deliveryRequest');
        if (request != null) _deliveryRequestUpdates.add(request);
      });

      _socket?.on('order:update', (data) async {
        try {
          final orderMap = _extractPayload(data, 'order');
          final order = _parseOrder(orderMap);
          if (order != null) {
            await ref.read(orderViewModelProvider.notifier).mergeRemoteOrders([order]);
            final title = order.isClosed ? '🚫 Order Closed' : 'ℹ️ Order Updated';
            final body = order.isClosed
                ? '${order.productType} has been fully committed and closed.'
                : '${order.productType} status updated.';
            await NotificationService().showNotification(
              id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
              title: title,
              body: body,
              payload: 'order_update_${order.serverId ?? order.id}',
            );
          }
        } catch (e) {
          debugPrint('Socket order:update handler error: $e');
        }
      });
    } catch (e) {
      debugPrint('Failed to initialize socket service: $e');
    }
  }

  Map<String, dynamic>? _extractPayload(dynamic data, String key) {
    if (data is Map<String, dynamic>) {
      return data[key] as Map<String, dynamic>? ?? data;
    }
    if (data is Map) {
      final map = <String, dynamic>{};
      data.forEach((k, v) => map[k.toString()] = v);
      return map[key] as Map<String, dynamic>? ?? map;
    }
    return null;
  }

  String _extractString(dynamic data, String key, String fallbackKey) {
    if (data is Map<String, dynamic>) {
      if (data.containsKey(key) && data[key] != null) {
        return data[key].toString();
      }
      if (data.containsKey(fallbackKey) && data[fallbackKey] != null) {
        final fallback = data[fallbackKey];
        if (fallback is String) return fallback;
        if (fallback is Map && fallback.containsKey(key) && fallback[key] != null) {
          return fallback[key].toString();
        }
        return fallback.toString();
      }
    }
    if (data is Map) {
      final map = <String, dynamic>{};
      data.forEach((k, v) => map[k.toString()] = v);
      if (map.containsKey(key) && map[key] != null) {
        return map[key].toString();
      }
      if (map.containsKey(fallbackKey) && map[fallbackKey] != null) {
        final fallback = map[fallbackKey];
        if (fallback is String) return fallback;
        if (fallback is Map && fallback.containsKey(key) && fallback[key] != null) {
          return fallback[key].toString();
        }
        return fallback.toString();
      }
    }
    return 'order';
  }

  Order? _parseOrder(Map<String, dynamic>? orderMap) {
    if (orderMap == null) return null;
    try {
      return Order.fromJson(orderMap);
    } catch (_) {
      return null;
    }
  }

  Future<void> disconnect() async {
    try {
      _socket?.disconnect();
      _socket?.destroy();
    } catch (_) {}
    _socket = null;
  }

  Future<void> dispose() async {
    await disconnect();
    await _deliveryRequestUpdates.close();
  }
}
