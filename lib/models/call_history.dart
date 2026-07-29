import 'package:intl/intl.dart';

class CallHistory {
  final int? id;
  final int farmerId;
  final int orderId;
  final String? orderServerId;
  final String productType;
  final double quantity;
  final String status; // ACCEPTED, REJECTED, MISSED, TIMEOUT
  final DateTime receivedAt;
  final DateTime? respondedAt;
  final int? responseTimeSeconds;

  CallHistory({
    this.id,
    required this.farmerId,
    required this.orderId,
    this.orderServerId,
    required this.productType,
    required this.quantity,
    required this.status,
    required this.receivedAt,
    this.respondedAt,
    this.responseTimeSeconds,
  });

  CallHistory copyWith({
    int? id,
    int? farmerId,
    int? orderId,
    String? orderServerId,
    String? productType,
    double? quantity,
    String? status,
    DateTime? receivedAt,
    DateTime? respondedAt,
    int? responseTimeSeconds,
  }) {
    return CallHistory(
      id: id ?? this.id,
      farmerId: farmerId ?? this.farmerId,
      orderId: orderId ?? this.orderId,
      orderServerId: orderServerId ?? this.orderServerId,
      productType: productType ?? this.productType,
      quantity: quantity ?? this.quantity,
      status: status ?? this.status,
      receivedAt: receivedAt ?? this.receivedAt,
      respondedAt: respondedAt ?? this.respondedAt,
      responseTimeSeconds: responseTimeSeconds ?? this.responseTimeSeconds,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'farmer_id': farmerId,
      'order_id': orderId,
      'order_server_id': orderServerId,
      'product_type': productType,
      'quantity': quantity,
      'status': status,
      'received_at': receivedAt.toIso8601String(),
      'responded_at': respondedAt?.toIso8601String(),
      'response_time_seconds': responseTimeSeconds,
    };
  }

  factory CallHistory.fromMap(Map<String, dynamic> map) {
    return CallHistory(
      id: map['id'] as int?,
      farmerId: map['farmer_id'] as int,
      orderId: map['order_id'] as int,
      orderServerId: map['order_server_id'] as String?,
      productType: map['product_type'] as String,
      quantity: (map['quantity'] as num).toDouble(),
      status: map['status'] as String,
      receivedAt: DateTime.parse(map['received_at'] as String),
      respondedAt: map['responded_at'] != null ? DateTime.parse(map['responded_at'] as String) : null,
      responseTimeSeconds: map['response_time_seconds'] as int?,
    );
  }

  String get formattedReceivedTime => DateFormat('HH:mm:ss').format(receivedAt);
  String get formattedDate => DateFormat('MMM dd, yyyy').format(receivedAt);
}

class CallAnalytics {
  final int farmerId;
  final int totalCalls;
  final int acceptedCalls;
  final int rejectedCalls;
  final int missedCalls;
  final int timeoutCalls;
  final double acceptanceRate; // percentage
  final int averageResponseTime; // seconds

  CallAnalytics({
    required this.farmerId,
    required this.totalCalls,
    required this.acceptedCalls,
    required this.rejectedCalls,
    required this.missedCalls,
    required this.timeoutCalls,
    required this.acceptanceRate,
    required this.averageResponseTime,
  });

  String get acceptanceRatePercentage => '${acceptanceRate.toStringAsFixed(1)}%';
  String get averageResponseTimeFormatted {
    if (averageResponseTime < 60) return '${averageResponseTime}s';
    final mins = averageResponseTime ~/ 60;
    final secs = averageResponseTime % 60;
    return '${mins}m ${secs}s';
  }
}
