// ============================================================================
// COMPLETE DELIVERY REQUEST SYSTEM
// ============================================================================
// Full workflow: REQUESTED → APPROVED → IN_PROGRESS → DELIVERED
// With server sync to /api/commitments endpoint
// ============================================================================

import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';
import 'package:farm_gate_app/providers/providers.dart';
import 'package:farm_gate_app/repositories/commitment_repository.dart';
import 'package:farm_gate_app/services/remote_server_service.dart';
import 'package:farm_gate_app/services/socket_service.dart';

// ============================================================================
// PART 1: DELIVERY REQUEST MODEL
// ============================================================================

enum DeliveryRequestStatus {
  requested('📝 Requested', Colors.orange, 'Waiting for admin approval'),
  approved('✅ Approved', Colors.green, 'Ready to deliver'),
  inProgress('🚚 In Progress', Colors.blue, 'Delivery in progress'),
  delivered('📦 Delivered', Colors.teal, 'Successfully delivered'),
  cancelled('❌ Cancelled', Colors.red, 'Delivery cancelled'),
  rejected('⛔ Rejected', Colors.grey, 'Request rejected by admin');

  final String label;
  final Color color;
  final String description;

  const DeliveryRequestStatus(this.label, this.color, this.description);

  bool get isActionableByFarmer {
    return this == DeliveryRequestStatus.approved ||
        this == DeliveryRequestStatus.inProgress;
  }

  bool get isEditable {
    return this == DeliveryRequestStatus.requested;
  }

  bool get isTerminal {
    return this == DeliveryRequestStatus.delivered ||
        this == DeliveryRequestStatus.cancelled ||
        this == DeliveryRequestStatus.rejected;
  }
}

class DeliveryRequest {
  final String id;
  final String orderNumber;
  final String farmerId;
  final String farmerName;
  final String productName;
  final String productId;
  final double requestedQuantity;
  final double deliveredQuantity;
  final String unit;
  final double? pricePerUnit;
  final String? currency;
  final String? hsCode;
  final DeliveryRequestStatus status;
  final DateTime createdAt;
  final DateTime? approvedAt;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final DateTime? updatedAt;
  final String? notes;
  final String? rejectionReason;
  final String? deliveryAddress;
  final String? contactPhone;
  final List<DeliveryBatch> batches;
  final Map<String, dynamic> metadata;
  
  // Server sync fields
  final String? serverOrderId;
  final bool isSynced;
  final DateTime? syncedAt;

  DeliveryRequest({
    required this.id,
    required this.orderNumber,
    required this.farmerId,
    required this.farmerName,
    required this.productName,
    required this.productId,
    required this.requestedQuantity,
    required this.deliveredQuantity,
    required this.unit,
    this.pricePerUnit,
    this.currency,
    this.hsCode,
    required this.status,
    required this.createdAt,
    this.approvedAt,
    this.startedAt,
    this.completedAt,
    this.updatedAt,
    this.notes,
    this.rejectionReason,
    this.deliveryAddress,
    this.contactPhone,
    this.batches = const [],
    this.metadata = const {},
    this.serverOrderId,
    this.isSynced = false,
    this.syncedAt,
  });

  static String generateOrderNumber(DateTime date, int sequence) {
    final year = date.year;
    final month = date.month.toString().padLeft(2, '0');
    final seq = sequence.toString().padLeft(4, '0');
    return 'DR-$year$month-$seq';
  }

  static double? _parseDoubleNullable(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  static double _parseDouble(dynamic value, [double fallback = 0.0]) {
    return _parseDoubleNullable(value) ?? fallback;
  }

  double get remainingQuantity => requestedQuantity - deliveredQuantity;
  bool get isComplete => remainingQuantity <= 0;
  double get progressPercentage {
    if (requestedQuantity == 0) return 0;
    return (deliveredQuantity / requestedQuantity).clamp(0.0, 1.0);
  }

  factory DeliveryRequest.create({
    required String farmerId,
    required String farmerName,
    required String productName,
    required String productId,
    required double quantity,
    required String unit,
    double? pricePerUnit,
    String? currency,
    String? notes,
    String? deliveryAddress,
    String? contactPhone,
    String? hsCode,
    Map<String, dynamic>? metadata,
    String? serverOrderId,
  }) {
    final now = DateTime.now();
    final id = 'dr_${now.millisecondsSinceEpoch}';
    return DeliveryRequest(
      id: id,
      orderNumber: '', // Will be set in addRequest()
      farmerId: farmerId,
      farmerName: farmerName,
      productName: productName,
      productId: productId,
      requestedQuantity: quantity,
      deliveredQuantity: 0.0,
      unit: unit,
      pricePerUnit: pricePerUnit,
      currency: currency,
      hsCode: hsCode,
      status: DeliveryRequestStatus.requested,
      createdAt: now,
      updatedAt: now,
      notes: notes,
      deliveryAddress: deliveryAddress,
      contactPhone: contactPhone,
      metadata: metadata ?? {},
      serverOrderId: serverOrderId,
      isSynced: serverOrderId != null,
      syncedAt: serverOrderId != null ? now : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'orderNumber': orderNumber,
        'farmerId': farmerId,
        'farmerName': farmerName,
        'productName': productName,
        'productId': productId,
        'requestedQuantity': requestedQuantity,
        'deliveredQuantity': deliveredQuantity,
        'unit': unit,
        'pricePerUnit': pricePerUnit,
        'currency': currency,
        'hsCode': hsCode,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'approvedAt': approvedAt?.toIso8601String(),
        'startedAt': startedAt?.toIso8601String(),
        'completedAt': completedAt?.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
        'notes': notes,
        'rejectionReason': rejectionReason,
        'deliveryAddress': deliveryAddress,
        'contactPhone': contactPhone,
        'batches': batches.map((b) => b.toJson()).toList(),
        'metadata': metadata,
        'serverOrderId': serverOrderId,
        'isSynced': isSynced,
        'syncedAt': syncedAt?.toIso8601String(),
      };

  Map<String, dynamic> toServerJson() {
    return {
      'productId': productId,
      'productName': productName,
      'quantity': requestedQuantity,
      'unit': unit,
      'farmerId': farmerId,
      'farmerName': farmerName,
      'phoneNumber': contactPhone ?? '',
      'deliveryAddress': deliveryAddress ?? '',
      'branchId': metadata['branchId'] ?? '',
      'branchName': metadata['branchName'] ?? '',
      'orderSource': metadata['orderSource'] ?? '',
      'notes': notes ?? '',
      'hsCode': hsCode,
      'hs_code': hsCode,
      'status': _mapStatusToServer(status),
      'createdAt': createdAt.toIso8601String(),
      'metadata': metadata,
      'orderNumber': orderNumber,
      'clientRequestId': id,
    };
  }

  Map<String, dynamic> toSyncPayload() {
    return {
      'clientRequestId': id,
      'orderNumber': orderNumber,
      'orderReference': orderNumber,
      'order_reference': orderNumber,
      'productId': productId,
      'productName': productName,
      'quantity': requestedQuantity,
      'quantityRequested': requestedQuantity,
      'quantity_requested': requestedQuantity,
      'unit': unit,
      'farmerId': farmerId,
      'farmerName': farmerName,
      'phoneNumber': contactPhone ?? '',
      'deliveryAddress': deliveryAddress ?? '',
      'branchId': metadata['branchId'] ?? '',
      'branchName': metadata['branchName'] ?? '',
      'orderSource': metadata['orderSource'] ?? '',
      'notes': notes ?? '',
      'hsCode': hsCode,
      'hs_code': hsCode,
      'createdAt': createdAt.toIso8601String(),
      'metadata': metadata,
    };
  }

  Map<String, dynamic> toDbMap() {
    return {
      'server_id': serverOrderId,
      'client_request_id': id,
      'order_number': orderNumber,
      'farmer_id': int.tryParse(farmerId) ?? 0,
      'farmer_name': farmerName,
      'product_name': productName,
      'product_id': productId,
      'requested_quantity': requestedQuantity,
      'delivered_quantity': deliveredQuantity,
      'unit': unit,
      'price_per_unit': pricePerUnit,
      'currency': currency,
      'hs_code': hsCode,
      'status': status.name,
      'notes': notes,
      'rejection_reason': rejectionReason,
      'delivery_address': deliveryAddress,
      'contact_phone': contactPhone,
      'metadata': jsonEncode(metadata),
      'is_synced': isSynced ? 1 : 0,
      'synced_at': syncedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': (updatedAt ?? DateTime.now()).toIso8601String(),
    };
  }

  static DeliveryRequest fromDbMap(Map<String, dynamic> json) {
    final metadataJson = json['metadata'] != null
        ? jsonDecode(json['metadata'] as String)
        : <String, dynamic>{};

    return DeliveryRequest(
      id: json['client_request_id']?.toString() ?? 'dr_${DateTime.now().millisecondsSinceEpoch}',
      orderNumber: json['order_number']?.toString() ?? '',
      farmerId: json['farmer_id']?.toString() ?? 'unknown',
      farmerName: json['farmer_name']?.toString() ?? 'Farmer',
      productName: json['product_name']?.toString() ?? 'Product',
      productId: json['product_id']?.toString() ?? 'prod_${DateTime.now().millisecondsSinceEpoch}',
      requestedQuantity: _parseDouble(json['requested_quantity'] ?? 0.0),
      deliveredQuantity: _parseDouble(json['delivered_quantity'] ?? 0.0),
      unit: json['unit']?.toString() ?? 'KG',
      pricePerUnit: json['price_per_unit'] is num ? (json['price_per_unit'] as num).toDouble() : double.tryParse(json['price_per_unit']?.toString() ?? ''),
      currency: json['currency']?.toString(),
      status: _statusFromString(json['status']?.toString()),
      createdAt: json['created_at'] != null ? DateTime.parse(json['created_at']) : DateTime.now(),
      updatedAt: json['updated_at'] != null ? DateTime.parse(json['updated_at']) : null,
      notes: json['notes']?.toString(),
      rejectionReason: json['rejection_reason']?.toString(),
      deliveryAddress: json['delivery_address']?.toString(),
      contactPhone: json['contact_phone']?.toString(),
      metadata: metadataJson is Map<String, dynamic> ? metadataJson : <String, dynamic>{},
      serverOrderId: json['server_id']?.toString(),
      isSynced: (json['is_synced'] ?? 0) == 1,
      syncedAt: json['synced_at'] != null ? DateTime.parse(json['synced_at']) : null,
    );
  }

  static String _mapStatusToServer(DeliveryRequestStatus status) {
    switch (status) {
      case DeliveryRequestStatus.requested:
        return 'PENDING';
      case DeliveryRequestStatus.approved:
        return 'APPROVED';
      case DeliveryRequestStatus.inProgress:
        return 'IN_PROGRESS';
      case DeliveryRequestStatus.delivered:
        return 'DELIVERED';
      case DeliveryRequestStatus.cancelled:
        return 'CANCELLED';
      case DeliveryRequestStatus.rejected:
        return 'REJECTED';
    }
  }

  static DeliveryRequestStatus _serverStatusToEnum(String status) {
    switch (status.toUpperCase()) {
      case 'PENDING':
      case 'REQUESTED':
        return DeliveryRequestStatus.requested;
      case 'APPROVED':
        return DeliveryRequestStatus.approved;
      case 'IN_PROGRESS':
        return DeliveryRequestStatus.inProgress;
      case 'DELIVERED':
      case 'COMPLETED':
        return DeliveryRequestStatus.delivered;
      case 'CANCELLED':
        return DeliveryRequestStatus.cancelled;
      case 'REJECTED':
        return DeliveryRequestStatus.rejected;
      default:
        return DeliveryRequestStatus.requested;
    }
  }

  factory DeliveryRequest.fromJson(Map<String, dynamic> json) {
    final orderNumber = json['orderNumber']?.toString() ?? 
        json['order_server_id']?.toString() ?? 
        'DR-${json['id'] ?? DateTime.now().millisecondsSinceEpoch}';
    final productName = json['productName'] ?? 
        json['product_name'] ?? 
        json['productType'] ?? 
        'Product';
    final productId = json['productId']?.toString() ?? 
        json['product_id']?.toString() ?? 
        'prod_${json['id'] ?? DateTime.now().millisecondsSinceEpoch}';
    final statusValue = json['status']?.toString() ?? 
        json['request_status']?.toString();

    return DeliveryRequest(
      id: json['id']?.toString() ?? 'dr_${DateTime.now().millisecondsSinceEpoch}',
      orderNumber: orderNumber,
      farmerId: json['farmerId']?.toString() ?? 
          json['farmer_id']?.toString() ?? 
          'unknown',
      farmerName: json['farmerName']?.toString() ?? 
          json['farmer_name']?.toString() ?? 
          'Farmer',
      productName: productName,
      productId: productId,
      requestedQuantity: _parseDouble(json['requestedQuantity'] ?? json['requested_quantity'] ?? json['quantity_offered'] ?? json['total_needed'] ?? 0.0),
      deliveredQuantity: _parseDouble(json['deliveredQuantity'] ?? json['delivered_quantity'] ?? json['actual_weight'] ?? 0.0),
      unit: json['unit']?.toString() ?? json['unit_of_measure']?.toString() ?? 'KG',
      pricePerUnit: json['pricePerUnit'] is num
          ? (json['pricePerUnit'] as num).toDouble()
          : double.tryParse(json['pricePerUnit']?.toString() ?? ''),
      currency: json['currency']?.toString(),
      status: _statusFromString(statusValue),
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : json['created_at'] != null
              ? DateTime.parse(json['created_at'])
              : DateTime.now(),
      approvedAt: json['approvedAt'] != null
          ? DateTime.parse(json['approvedAt'])
          : json['approved_at'] != null
              ? DateTime.parse(json['approved_at'])
              : null,
      startedAt: json['startedAt'] != null
          ? DateTime.parse(json['startedAt'])
          : json['started_at'] != null
              ? DateTime.parse(json['started_at'])
              : null,
      completedAt: json['completedAt'] != null
          ? DateTime.parse(json['completedAt'])
          : json['completed_at'] != null
              ? DateTime.parse(json['completed_at'])
              : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'])
          : json['updated_at'] != null
              ? DateTime.parse(json['updated_at'])
              : null,
      notes: json['notes']?.toString(),
      rejectionReason: json['rejectionReason']?.toString() ?? 
          json['rejection_reason']?.toString(),
      deliveryAddress: json['deliveryAddress']?.toString() ?? 
          json['delivery_address']?.toString(),
      contactPhone: json['contactPhone']?.toString() ?? 
          json['contact_phone']?.toString(),
      batches: (json['batches'] as List?)
          ?.map((b) => DeliveryBatch.fromJson(b as Map<String, dynamic>))
          .toList() ?? [],
      metadata: json['metadata'] is Map<String, dynamic> 
          ? json['metadata'] as Map<String, dynamic> 
          : {},
      serverOrderId: json['serverOrderId']?.toString() ?? 
          json['order_server_id']?.toString(),
      isSynced: json['isSynced'] ?? false,
      syncedAt: json['syncedAt'] != null 
          ? DateTime.parse(json['syncedAt']) 
          : null,
    );
  }

  factory DeliveryRequest.fromServerJson(Map<String, dynamic> json) {
    // Normalize quantity fields coming from different server shapes
    final parsedQty = _parseDouble(json['quantity'] ?? json['total_needed'] ?? json['quantity_offered'] ?? json['totalNeeded'] ?? json['quantityOffered'] ?? 0.0);

    final normalizedProductName = json['productName']?.toString() ?? json['product_name']?.toString() ?? json['product_type']?.toString() ?? 'Product';

    return DeliveryRequest(
      id: json['clientRequestId']?.toString() ??
          json['client_request_id']?.toString() ??
          json['id']?.toString() ??
          'dr_${DateTime.now().millisecondsSinceEpoch}',
      serverOrderId: json['orderId']?.toString() ?? json['id']?.toString(),
      orderNumber: json['orderNumber']?.toString() ?? 
          json['order_number']?.toString() ?? 
          json['order_server_id']?.toString() ?? 
          '',
      farmerId: json['farmerId']?.toString() ?? json['farmer_server_id']?.toString() ?? 'unknown',
      farmerName: json['farmerName']?.toString() ?? json['farmer_name']?.toString() ?? 'Farmer',
      productName: normalizedProductName,
      productId: json['productId']?.toString() ?? json['product_id']?.toString() ?? 'prod_${DateTime.now().millisecondsSinceEpoch}',
      requestedQuantity: parsedQty,
      deliveredQuantity: _parseDouble(json['deliveredQuantity'] ?? json['delivered_quantity'] ?? json['actual_weight'] ?? 0.0),
      unit: json['unit']?.toString() ?? json['unit_of_measure']?.toString() ?? 'KG',
      pricePerUnit: json['pricePerUnit'] is num ? (json['pricePerUnit'] as num).toDouble() : null,
      currency: json['currency']?.toString(),
      status: _serverStatusToEnum(json['status'] ?? json['sync_status'] ?? 'PENDING'),
        createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : json['created_at'] != null
            ? DateTime.parse(json['created_at'])
            : json['committedAt'] != null
              ? DateTime.parse(json['committedAt'])
              : json['committed_at'] != null
                ? DateTime.parse(json['committed_at'])
                : json['requested_at'] != null
                  ? DateTime.parse(json['requested_at'])
                  : DateTime.now(),
        approvedAt: json['approvedAt'] != null
          ? DateTime.parse(json['approvedAt'])
          : json['approved_at'] != null
            ? DateTime.parse(json['approved_at'])
            : null,
        notes: json['notes']?.toString(),
      deliveryAddress: json['deliveryAddress']?.toString() ?? json['delivery_address']?.toString(),
      contactPhone: json['phoneNumber']?.toString() ?? json['contact_phone']?.toString(),
      metadata: json['metadata'] ?? {
        // preserve some server fields for debugging
        'raw': json,
      },
      isSynced: true,
      syncedAt: DateTime.now(),
    );
  }

  static DeliveryRequestStatus _statusFromString(String? status) {
    final normalized = status?.toString().trim().toUpperCase() ?? '';
    switch (normalized) {
      case 'REQUESTED':
      case 'PENDING':
        return DeliveryRequestStatus.requested;
      case 'APPROVED':
      case 'CONFIRMED':
        return DeliveryRequestStatus.approved;
      case 'IN_PROGRESS':
      case 'INPROGRESS':
      case 'DELIVERY_IN_PROGRESS':
      case 'ON_THE_WAY':
        return DeliveryRequestStatus.inProgress;
      case 'DELIVERED':
      case 'COMPLETED':
        return DeliveryRequestStatus.delivered;
      case 'CANCELLED':
      case 'CANCELED':
        return DeliveryRequestStatus.cancelled;
      case 'REJECTED':
      case 'DECLINED':
        return DeliveryRequestStatus.rejected;
      default:
        return DeliveryRequestStatus.requested;
    }
  }

  DeliveryRequest copyWith({
    String? id,
    String? orderNumber,
    String? farmerId,
    String? farmerName,
    String? productName,
    String? productId,
    double? requestedQuantity,
    double? deliveredQuantity,
    String? unit,
    double? pricePerUnit,
    String? currency,
    DeliveryRequestStatus? status,
    DateTime? createdAt,
    DateTime? approvedAt,
    DateTime? startedAt,
    DateTime? completedAt,
    DateTime? updatedAt,
    String? notes,
    String? rejectionReason,
    String? deliveryAddress,
    String? contactPhone,
    List<DeliveryBatch>? batches,
    Map<String, dynamic>? metadata,
    String? serverOrderId,
    bool? isSynced,
    DateTime? syncedAt,
  }) {
    return DeliveryRequest(
      id: id ?? this.id,
      orderNumber: orderNumber ?? this.orderNumber,
      farmerId: farmerId ?? this.farmerId,
      farmerName: farmerName ?? this.farmerName,
      productName: productName ?? this.productName,
      productId: productId ?? this.productId,
      requestedQuantity: requestedQuantity ?? this.requestedQuantity,
      deliveredQuantity: deliveredQuantity ?? this.deliveredQuantity,
      unit: unit ?? this.unit,
      pricePerUnit: pricePerUnit ?? this.pricePerUnit,
      currency: currency ?? this.currency,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      approvedAt: approvedAt ?? this.approvedAt,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      notes: notes ?? this.notes,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      contactPhone: contactPhone ?? this.contactPhone,
      batches: batches ?? this.batches,
      metadata: metadata ?? this.metadata,
      serverOrderId: serverOrderId ?? this.serverOrderId,
      isSynced: isSynced ?? this.isSynced,
      syncedAt: syncedAt ?? this.syncedAt,
    );
  }
}

class DeliveryBatch {
  final String id;
  final double quantity;
  final DateTime deliveredAt;
  final String? proofImage;
  final String? notes;

  DeliveryBatch({
    required this.id,
    required this.quantity,
    required this.deliveredAt,
    this.proofImage,
    this.notes,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'quantity': quantity,
        'deliveredAt': deliveredAt.toIso8601String(),
        'proofImage': proofImage,
        'notes': notes,
      };

  factory DeliveryBatch.fromJson(Map<String, dynamic> json) {
    return DeliveryBatch(
      id: json['id'],
      quantity: json['quantity'],
      deliveredAt: DateTime.parse(json['deliveredAt']),
      proofImage: json['proofImage'],
      notes: json['notes'],
    );
  }
}

// ============================================================================
// PART 2: PRODUCT & BRANCH MODELS
// ============================================================================

class Product {
  final String id;
  final String name;
  final String unit;
  final String? hsCode;

  Product({
    required this.id,
    required this.name,
    required this.unit,
    this.hsCode,
  });
}

class IceMarkBranch {
  final String id;
  final String name;
  final String location;

  IceMarkBranch({
    required this.id,
    required this.name,
    required this.location,
  });
}

// ============================================================================
// PART 3: ENHANCED REMOTE SERVER SERVICE
// ============================================================================

class DeliveryServerService {
  final RemoteServerService _serverService = RemoteServerService();

  Future<Map<String, dynamic>> submitDeliveryRequest(DeliveryRequest request) async {
    try {
      final base = await _serverService.getBaseUrl();
      final uri = Uri.parse('$base/api/delivery_requests');
      final body = {
        ...request.toServerJson(),
        'source': 'mobile_app',
        'timestamp': DateTime.now().toIso8601String(),
      };

      debugPrint('📤 Submitting delivery request to: $uri');
      debugPrint('📦 Request body: $body');

      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(body),
      );

      debugPrint('📥 Response status: ${response.statusCode}');
      debugPrint('📥 Response body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        return {
          'success': true,
          'data': data,
          'statusCode': response.statusCode,
        };
      } else {
        String? serverMessage;
        try {
          final decodedBody = jsonDecode(response.body);
          if (decodedBody is Map<String, dynamic>) {
            serverMessage = decodedBody['message']?.toString() ??
                decodedBody['error']?.toString() ??
                decodedBody['detail']?.toString();
          }
        } catch (_) {
          serverMessage = null;
        }

        return {
          'success': false,
          'error': 'Server returned ${response.statusCode}',
          'body': response.body,
          'serverMessage': serverMessage,
          'statusCode': response.statusCode,
        };
      }
    } catch (e) {
      debugPrint('❌ Error submitting delivery request: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  Future<List<Map<String, dynamic>>> fetchUnifiedRequests({
    String? farmerId,
    String? status,
  }) async {
    try {
      final base = await _serverService.getBaseUrl();
      var uri = Uri.parse('$base/api/requests');
      
      final params = <String, String>{};
      if (farmerId != null) params['farmer_id'] = farmerId;
      if (status != null) params['status'] = status;
      
      if (params.isNotEmpty) {
        uri = uri.replace(queryParameters: params);
      }

      debugPrint('📤 Fetching unified requests from: $uri');
      debugPrint('   └─ farmer_id: $farmerId, status: $status');

      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

      debugPrint('📥 Response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is Map && data.containsKey('data')) {
          return (data['data'] as List)
              .map((item) => item as Map<String, dynamic>)
              .toList();
        } else if (data is List) {
          return data.map((item) => item as Map<String, dynamic>).toList();
        }
        return [];
      } else {
        debugPrint('❌ Failed to fetch unified requests: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      debugPrint('❌ Error fetching unified requests: $e');
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> fetchDeliveryCommitments({
    String? farmerId,
    String? status,
    int? limit,
    int? offset,
  }) async {
    try {
      final base = await _serverService.getBaseUrl();
      var uri = Uri.parse('$base/api/commitments');
      
      final params = <String, String>{};
      if (farmerId != null) params['farmerId'] = farmerId;
      if (status != null) params['status'] = status;
      if (limit != null) params['limit'] = limit.toString();
      if (offset != null) params['offset'] = offset.toString();
      
      if (params.isNotEmpty) {
        uri = uri.replace(queryParameters: params);
      }

      debugPrint('📤 Fetching commitments from: $uri');

      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      );

      debugPrint('📥 Response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data is List) {
          return data.map((item) => item as Map<String, dynamic>).toList();
        } else if (data is Map && data.containsKey('data')) {
          return (data['data'] as List)
              .map((item) => item as Map<String, dynamic>)
              .toList();
        } else if (data is Map && data.containsKey('commitments')) {
          return (data['commitments'] as List)
              .map((item) => item as Map<String, dynamic>)
              .toList();
        }
        return [];
      } else {
        debugPrint('❌ Failed to fetch commitments: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      debugPrint('❌ Error fetching commitments: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> updateCommitmentStatus({
    required String commitmentId,
    required String status,
    String? notes,
  }) async {
    try {
      final base = await _serverService.getBaseUrl();
      final uri = Uri.parse('$base/api/delivery_requests/$commitmentId/status');
      
      final body = {
        'status': status,
        'notes': notes,
        'updatedAt': DateTime.now().toIso8601String(),
      };

      debugPrint('📤 Updating commitment status: $uri');
      debugPrint('📦 Request body: $body');

      final response = await http.patch(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode(body),
      );

      if (response.statusCode == 200) {
        return {
          'success': true,
          'data': jsonDecode(response.body),
        };
      } else {
        return {
          'success': false,
          'error': 'Server returned ${response.statusCode}',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  Future<List<Map<String, dynamic>>> syncDeliveryRequests(
    List<DeliveryRequest> localRequests,
  ) async {
    final results = <Map<String, dynamic>>[];
    
    for (var request in localRequests) {
      if (request.isSynced) continue;
      
      try {
        final result = await submitDeliveryRequest(request);
        
        results.add({
          'requestId': request.id,
          'success': result['success'],
          'response': result,
        });
      } catch (e) {
        results.add({
          'requestId': request.id,
          'success': false,
          'error': e.toString(),
        });
      }
    }
    
    return results;
  }
}

// ============================================================================
// PART 4: VIEW MODEL WITH SERVER SYNC
// ============================================================================

class DeliveryRequestViewModel extends StateNotifier<List<DeliveryRequest>> {
  final DeliveryServerService _serverService;
  final CommitmentRepository _commitmentRepo;
  int _sequenceCounter = 1;

  DeliveryRequestViewModel({
    DeliveryServerService? serverService,
    CommitmentRepository? commitmentRepo,
  })  : _serverService = serverService ?? DeliveryServerService(),
        _commitmentRepo = commitmentRepo ?? CommitmentRepository(),
        super([]);

  Future<int> _saveRequestToSyncQueue(DeliveryRequest request) async {
    return await _commitmentRepo.addToSyncQueue(
      actionType: 'DELIVERY_REQUEST_CREATE',
      payload: request.toSyncPayload(),
    );
  }

  Future<void> _saveRequestToLocalCache(DeliveryRequest request) async {
    final existing = await _commitmentRepo.getDeliveryRequestByClientRequestId(request.id);
    if (existing != null) {
      await _commitmentRepo.updateDeliveryRequestByClientRequestId(request.id, request.toDbMap());
    } else {
      await _commitmentRepo.insertDeliveryRequest(request.toDbMap());
    }
  }

  Future<List<DeliveryRequest>> _loadLocalRequests(int farmerId) async {
    final raw = await _commitmentRepo.getDeliveryRequestsByFarmerId(farmerId);
    return raw.map((item) => DeliveryRequest.fromDbMap(item)).toList();
  }

  Future<void> _persistRequestState(DeliveryRequest request) async {
    await _saveRequestToLocalCache(request);
  }

  Future<DeliveryRequest> addRequest(DeliveryRequest request) async {
    debugPrint('📝 addRequest START: Creating new delivery request');
    debugPrint('   ├─ Client Request ID: ${request.id}');
    debugPrint('   ├─ Product: ${request.productName}');
    debugPrint('   └─ Quantity: ${request.requestedQuantity} ${request.unit}');

    final now = DateTime.now();
    final orderNumber = DeliveryRequest.generateOrderNumber(now, _sequenceCounter++);
    debugPrint('✏️  Generated orderNumber: $orderNumber (sequence: ${_sequenceCounter - 1})');

    final newRequest = request.copyWith(
      orderNumber: orderNumber,
      updatedAt: now,
      isSynced: false,
    );

    // Add to in-memory state
    state = [...state, newRequest];
    debugPrint('✅ Added to state. Total requests in state: ${state.length}');

    // Save to local database
    debugPrint('💾 Saving to local cache...');
    await _saveRequestToLocalCache(newRequest);
    debugPrint('✅ Saved to local cache');

    // Try to sync with server immediately
    debugPrint('🔄 Attempting immediate server sync...');
    await _syncRequestWithServer(newRequest);
    debugPrint('✅ Server sync attempt completed');

    final finalRequest = state.firstWhere(
      (r) => r.id == newRequest.id,
      orElse: () => newRequest,
    );

    if (!finalRequest.isSynced) {
      debugPrint('📤 Immediate sync failed; adding request to retry queue...');
      final queueItemId = await _saveRequestToSyncQueue(finalRequest);
      final queuedRequest = finalRequest.copyWith(
        metadata: {
          ...finalRequest.metadata,
          'syncQueueItemId': queueItemId,
        },
      );
      await _persistRequestState(queuedRequest);
      state = state.map((r) => r.id == queuedRequest.id ? queuedRequest : r).toList();
      debugPrint('✅ Request queued for retry with ID: $queueItemId');
    }

    debugPrint('📊 addRequest COMPLETE:');
    debugPrint('   ├─ Order Number: ${finalRequest.orderNumber}');
    debugPrint('   ├─ Server Synced: ${finalRequest.isSynced}');
    debugPrint('   ├─ Total requests in state: ${state.length}');
    debugPrint('   └─ Return Request ID: ${finalRequest.id}');

    return finalRequest;
  }

  Future<void> _syncRequestWithServer(DeliveryRequest request) async {
    try {
      final result = await _serverService.submitDeliveryRequest(request);

      if (result['success'] == true) {
        final serverData = result['data'];

        final syncQueueItemId = request.metadata['syncQueueItemId'];
        if (syncQueueItemId is int) {
          await _commitmentRepo.deleteSyncedItem(syncQueueItemId);
        }

        final serverOrderId = serverData['orderId']?.toString() ??
            serverData['id']?.toString() ??
            serverData['order_id']?.toString() ??
            serverData['serverId']?.toString() ??
            serverData['server_id']?.toString();
        final updatedRequest = request.copyWith(
          serverOrderId: serverOrderId,
          isSynced: true,
          syncedAt: DateTime.now(),
            orderNumber: serverData['orderNumber']?.toString() ??
              serverData['order_number']?.toString() ??
              request.orderNumber,
          metadata: {
            ...request.metadata,
            'serverResponse': serverData,
            'syncError': null,
            'syncAttempts': 0,
          },
          updatedAt: DateTime.now(),
        );

        await _persistRequestState(updatedRequest);
        state = state.map((r) => r.id == request.id ? updatedRequest : r).toList();
      } else {
        throw StateError(result['error']?.toString() ?? 'Server rejected delivery request');
      }
    } catch (e) {
      debugPrint('❌ Failed to sync request ${request.id}: $e');
      final failedRequest = request.copyWith(
        isSynced: false,
        metadata: {
          ...request.metadata,
          'syncError': e.toString(),
          'syncAttempts': (request.metadata['syncAttempts'] ?? 0) + 1,
        },
        updatedAt: DateTime.now(),
      );
      await _persistRequestState(failedRequest);
      state = state.map((r) => r.id == request.id ? failedRequest : r).toList();
    }
  }

  Future<void> loadDeliveryRequests(int farmerId, {String? status}) async {
    debugPrint('📥 loadDeliveryRequests START: farmerId=$farmerId, status=$status');
    final localRequests = _onlyDisplayableRequests(
      await _loadLocalRequests(farmerId),
    );
    debugPrint('📦 Loaded ${localRequests.length} requests from local cache');
    for (var i = 0; i < localRequests.length; i++) {
      debugPrint('   [$i] ID: ${localRequests[i].id}, OrderNum: ${localRequests[i].orderNumber}, Synced: ${localRequests[i].isSynced}');
    }

    try {
      // Use unified endpoint - single API call instead of two
      final unifiedRequests = await _serverService.fetchUnifiedRequests(
        farmerId: farmerId.toString(),
        status: status ?? 'ALL',
      );
      
      debugPrint('📡 Fetched ${unifiedRequests.length} unified requests from /api/requests');
      for (var i = 0; i < unifiedRequests.length; i++) {
        debugPrint('   [$i] Server response: ${unifiedRequests[i]}');
      }
      
      // Deduplicate and merge with local requests
      final remoteRequests = unifiedRequests.isNotEmpty 
          ? _dedupeRequests(_onlyDisplayableRequests(
              unifiedRequests.map((item) => DeliveryRequest.fromServerJson(item)).toList(),
            ))
          : <DeliveryRequest>[];
      
      debugPrint('🔄 After deduplication: ${remoteRequests.length} remote requests');
      for (var i = 0; i < remoteRequests.length; i++) {
        debugPrint('   [$i] ID: ${remoteRequests[i].id}, OrderNum: ${remoteRequests[i].orderNumber}');
      }
          
      if (remoteRequests.isNotEmpty) {
        final merged = _mergeRequests(remoteRequests, localRequests);
        debugPrint('🔀 After merge: ${merged.length} total requests');
        for (var i = 0; i < merged.length; i++) {
          debugPrint('   [$i] ID: ${merged[i].id}, OrderNum: ${merged[i].orderNumber}, ServerOrderId: ${merged[i].serverOrderId}');
        }
        for (final request in merged) {
          await _saveRequestToLocalCache(request);
        }
        state = merged;
      } else {
        final deduped = _dedupeRequests(localRequests);
        debugPrint('📍 Using local requests only (deduped): ${deduped.length} requests');
        state = deduped;
      }
    } catch (e) {
      debugPrint('❌ Failed to load delivery requests: $e');
      state = _dedupeRequests(localRequests);
    }
    debugPrint('📥 loadDeliveryRequests COMPLETE: Final state has ${state.length} requests');
  }

  Future<void> applyServerRequestUpdate(Map<String, dynamic> data) async {
    final remoteRequest = DeliveryRequest.fromServerJson(data);
    final localIndex = state.indexWhere((request) => _sameRequest(request, remoteRequest));
    if (localIndex < 0) {
      if (_onlyDisplayableRequests([remoteRequest]).isEmpty) return;
      state = [...state, remoteRequest];
      await _persistRequestState(remoteRequest);
      return;
    }

    final localRequest = state[localIndex];
    final updatedRequest = remoteRequest.copyWith(
      id: localRequest.id,
      orderNumber: remoteRequest.orderNumber.isNotEmpty
          ? remoteRequest.orderNumber
          : localRequest.orderNumber,
      serverOrderId: remoteRequest.serverOrderId ?? localRequest.serverOrderId,
    );
    final updatedState = [...state];
    updatedState[localIndex] = updatedRequest;
    state = updatedState;
    await _persistRequestState(updatedRequest);
  }

  List<DeliveryRequest> _mergeRequests(
    List<DeliveryRequest> remoteRequests,
    List<DeliveryRequest> localRequests,
  ) {
    debugPrint('🔀 _mergeRequests: ${localRequests.length} local + ${remoteRequests.length} remote');

    final merged = [...localRequests];
    for (final request in remoteRequests) {
      final localIndex = merged.indexWhere((local) => _sameRequest(local, request));
      if (localIndex >= 0) {
        final local = merged[localIndex];
        // Keep the local client ID so the existing SQLite row is updated.
        merged[localIndex] = request.copyWith(
          id: local.id,
          orderNumber: request.orderNumber.isNotEmpty
              ? request.orderNumber
              : local.orderNumber,
          serverOrderId: request.serverOrderId ?? local.serverOrderId,
        );
        debugPrint('   🔁 Reconciled remote request with local ID=${local.id}');
      } else {
        merged.add(request);
        debugPrint('   🌐 Added remote request ID=${request.id}');
      }
    }

    debugPrint('   ✅ Merged to ${merged.length} unique requests');
    return _dedupeRequests(merged);
  }

  bool _sameRequest(DeliveryRequest first, DeliveryRequest second) {
    final firstKeys = _requestIdentityKeys(first);
    final secondKeys = _requestIdentityKeys(second);
    return firstKeys.any(secondKeys.contains);
  }

  Set<String> _requestIdentityKeys(DeliveryRequest request) {
    final keys = <String>{};
    if (request.serverOrderId?.trim().isNotEmpty == true) {
      final serverId = request.serverOrderId!.trim();
      keys.add('server:$serverId');
      keys.add('request:${_normalizeRequestId(serverId)}');
    }
    if (request.id.trim().isNotEmpty) {
      final clientId = request.id.trim();
      keys.add('client:$clientId');
      keys.add('request:${_normalizeRequestId(clientId)}');
    }
    if (request.orderNumber.trim().isNotEmpty) {
      keys.add('order:${request.orderNumber.trim()}');
    }
    return keys;
  }

  String _normalizeRequestId(String value) {
    return value.startsWith('dr_') ? value.substring(3) : value;
  }

  List<DeliveryRequest> _dedupeRequests(List<DeliveryRequest> requests) {
    final seen = <String>{};
    final deduped = <DeliveryRequest>[];

    for (final request in requests) {
      final keys = _requestIdentityKeys(request);

      debugPrint('   🔑 Deduping keys: $keys (id=${request.id}, orderNum=${request.orderNumber}, serverOrderId=${request.serverOrderId})');

      if (keys.every((key) => !seen.contains(key))) {
        seen.addAll(keys);
        deduped.add(request);
        debugPrint('      → ADDED (unique)');
      } else {
        debugPrint('      → SKIPPED (duplicate key already seen)');
      }
    }

    return deduped;
  }

  List<DeliveryRequest> _onlyDisplayableRequests(List<DeliveryRequest> requests) {
    final validOrderNumber = RegExp(r'^DR-[0-9]{6}-[0-9]{4}$');
    return requests.where((request) {
      final isValid = validOrderNumber.hasMatch(request.orderNumber.trim());
      if (!isValid) {
        debugPrint(
          '⏭️ Hiding request with invalid order number: ${request.orderNumber} (id=${request.id})',
        );
      }
      return isValid;
    }).toList();
  }

  Future<void> syncAllRequests() async {
    final unsyncedRequests = state.where((r) => !r.isSynced).toList();
    if (unsyncedRequests.isEmpty) return;

    final results = await _serverService.syncDeliveryRequests(unsyncedRequests);

    final updatedState = <DeliveryRequest>[];
    for (final request in state) {
      final result = results.firstWhere(
        (item) => item['requestId'] == request.id,
        orElse: () => {'success': false, 'error': 'No sync result found'},
      );
      final success = result['success'] == true;
      if (success) {
        final serverData = result['response']['data'];
        final serverOrderId = serverData['orderId']?.toString() ??
            serverData['id']?.toString() ??
            serverData['order_id']?.toString() ??
            serverData['serverId']?.toString() ??
            serverData['server_id']?.toString();
        final updated = request.copyWith(
          isSynced: true,
          syncedAt: DateTime.now(),
          serverOrderId: serverOrderId,
          metadata: {
            ...request.metadata,
            'serverResponse': serverData,
            'syncError': null,
            'syncAttempts': 0,
          },
        );
        final syncQueueItemId = request.metadata['syncQueueItemId'];
        if (syncQueueItemId is int) {
          await _commitmentRepo.deleteSyncedItem(syncQueueItemId);
        }
        await _persistRequestState(updated);
        updatedState.add(updated);
      } else {
        final updated = request.copyWith(
          metadata: {
            ...request.metadata,
            'syncError': result['error'],
            'syncAttempts': (request.metadata['syncAttempts'] ?? 0) + 1,
          },
        );
        await _persistRequestState(updated);
        updatedState.add(updated);
      }
    }

    state = updatedState;
  }

  void updateStatus(String requestId, DeliveryRequestStatus newStatus, 
      {String? rejectionReason}) async {
    // First update locally
    state = state.map((request) {
      if (request.id == requestId) {
        final updated = request.copyWith(
          status: newStatus,
          updatedAt: DateTime.now(),
          approvedAt: newStatus == DeliveryRequestStatus.approved 
              ? DateTime.now() 
              : request.approvedAt,
          startedAt: newStatus == DeliveryRequestStatus.inProgress 
              ? DateTime.now() 
              : request.startedAt,
          completedAt: newStatus == DeliveryRequestStatus.delivered 
              ? DateTime.now() 
              : request.completedAt,
          rejectionReason: rejectionReason ?? request.rejectionReason,
        );
        _persistRequestState(updated);
        return updated;
      }
      return request;
    }).toList();

    // Then sync status to server if request has server ID
    final request = state.firstWhere((r) => r.id == requestId);
    if (request.serverOrderId != null) {
      await _serverService.updateCommitmentStatus(
        commitmentId: request.serverOrderId!,
        status: _mapStatusToServer(newStatus),
        notes: rejectionReason,
      );
    }
  }

  void addBatch(String requestId, double quantity, {String? proofImage, String? notes}) {
    state = state.map((request) {
      if (request.id == requestId) {
        final newBatch = DeliveryBatch(
          id: 'batch_${DateTime.now().millisecondsSinceEpoch}',
          quantity: quantity,
          deliveredAt: DateTime.now(),
          proofImage: proofImage,
          notes: notes,
        );

        final newDelivered = request.deliveredQuantity + quantity;
        final newStatus = newDelivered >= request.requestedQuantity
            ? DeliveryRequestStatus.delivered
            : DeliveryRequestStatus.inProgress;

        final updated = request.copyWith(
          deliveredQuantity: newDelivered,
          status: newStatus,
          batches: [...request.batches, newBatch],
          updatedAt: DateTime.now(),
          completedAt: newStatus == DeliveryRequestStatus.delivered 
              ? DateTime.now() 
              : request.completedAt,
        );
        _persistRequestState(updated);
        return updated;
      }
      return request;
    }).toList();
  }

  void editRequest(String requestId, {
    String? productName,
    double? requestedQuantity,
    String? unit,
    double? pricePerUnit,
    String? notes,
    String? deliveryAddress,
    String? contactPhone,
  }) {
    state = state.map((request) {
      if (request.id == requestId && request.status.isEditable) {
        final updated = request.copyWith(
          productName: productName ?? request.productName,
          requestedQuantity: requestedQuantity ?? request.requestedQuantity,
          unit: unit ?? request.unit,
          pricePerUnit: pricePerUnit ?? request.pricePerUnit,
          notes: notes ?? request.notes,
          deliveryAddress: deliveryAddress ?? request.deliveryAddress,
          contactPhone: contactPhone ?? request.contactPhone,
          updatedAt: DateTime.now(),
        );
        _persistRequestState(updated);
        return updated;
      }
      return request;
    }).toList();
  }

  void cancelRequest(String requestId, {String? reason}) {
    state = state.map((request) {
      if (request.id == requestId) {
        final updated = request.copyWith(
          status: DeliveryRequestStatus.cancelled,
          notes: reason ?? request.notes,
          updatedAt: DateTime.now(),
        );
        _persistRequestState(updated);
        return updated;
      }
      return request;
    }).toList();
  }

  List<DeliveryRequest> getByStatus(DeliveryRequestStatus status) {
    return state.where((r) => r.status == status).toList();
  }

  List<DeliveryRequest> get pendingRequests {
    return state.where((r) => r.status == DeliveryRequestStatus.requested).toList();
  }

  List<DeliveryRequest> get activeDeliveries {
    return state.where((r) => 
      r.status == DeliveryRequestStatus.approved || 
      r.status == DeliveryRequestStatus.inProgress
    ).toList();
  }

  List<DeliveryRequest> get completedDeliveries {
    return state.where((r) => r.status == DeliveryRequestStatus.delivered).toList();
  }

  String _mapStatusToServer(DeliveryRequestStatus status) {
    switch (status) {
      case DeliveryRequestStatus.requested:
        return 'PENDING';
      case DeliveryRequestStatus.approved:
        return 'APPROVED';
      case DeliveryRequestStatus.inProgress:
        return 'IN_PROGRESS';
      case DeliveryRequestStatus.delivered:
        return 'DELIVERED';
      case DeliveryRequestStatus.cancelled:
        return 'CANCELLED';
      case DeliveryRequestStatus.rejected:
        return 'REJECTED';
    }
  }
}

final deliveryRequestProvider = StateNotifierProvider<DeliveryRequestViewModel, List<DeliveryRequest>>((ref) {
  return DeliveryRequestViewModel();
});

class DeliveriesScreen extends ConsumerWidget {
  const DeliveriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const DeliveryRequestListScreen();
  }
}

// ============================================================================
// PART 5: CREATE DELIVERY REQUEST SCREEN
// ============================================================================

class CreateDeliveryRequestScreen extends ConsumerStatefulWidget {
  const CreateDeliveryRequestScreen({super.key});

  @override
  ConsumerState<CreateDeliveryRequestScreen> createState() => _CreateDeliveryRequestScreenState();
}

class _CreateDeliveryRequestScreenState extends ConsumerState<CreateDeliveryRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  
  final _phoneController = TextEditingController();
  final _notesController = TextEditingController();
  final _quantityController = TextEditingController();
  
  String? _selectedProductId;
  String? _selectedBranch;
  String? _selectedOrderSource;
  
  bool _isLoading = false;
  bool _isSubmitting = false;
  
  final List<FocusNode> _focusNodes = List.generate(4, (_) => FocusNode());
  
  final List<String> _orderSources = [
    '📞 Phone Call',
    '📧 Email',
    '💬 SMS/Text',
    '📱 App',
    '🤝 In Person',
  ];

  // Sample data - replace with actual providers
  final List<Product> _availableProducts = [
  // Products with HS codes
  Product(id: 'prod_1', name: 'Tomatoes', unit: 'KG', hsCode: '07.02.1000'),
  Product(id: 'prod_11', name: 'Sweet Potatoes', unit: 'KG', hsCode: '07.14.2000'),
  Product(id: 'prod_12', name: 'Bell Peppers', unit: 'KG', hsCode: '07.11.3000'),
  Product(id: 'prod_13', name: 'Avocados', unit: 'KG', hsCode: '08.04.2010'),
  Product(id: 'prod_14', name: 'Carrots', unit: 'KG', hsCode: '07.06.3000'),
  Product(id: 'prod_15', name: 'Garden Greens', unit: 'KG', hsCode: '07.05.1000'),
];

  final List<IceMarkBranch> _branches = [
    IceMarkBranch(id: 'branch_1', name: 'IceMark Kampala', location: 'Plot 12, Kampala Road, Kampala'),
    IceMarkBranch(id: 'branch_2', name: 'IceMark Jinja', location: 'Main Street, Jinja'),
    IceMarkBranch(id: 'branch_3', name: 'IceMark Gulu', location: 'Gulu Road, Gulu'),
    IceMarkBranch(id: 'branch_4', name: 'IceMark Mbarara', location: 'Mbarara Road, Mbarara'),
    IceMarkBranch(id: 'branch_5', name: 'IceMark Mbale', location: 'Mbale Main Road, Mbale'),
    IceMarkBranch(id: 'branch_6', name: 'IceMark Arua', location: 'Arua Town, Arua'),
    IceMarkBranch(id: 'branch_7', name: 'IceMark Fort Portal', location: 'Fort Portal Road, Fort Portal'),
  ];

  @override
  void dispose() {
    _phoneController.dispose();
    _notesController.dispose();
    _quantityController.dispose();
    for (var node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: _buildAppBar(),
      body: SafeArea(
        child: Container(
          color: const Color(0xFFF5F7FA),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              children: [
                _buildProductSection(),
                const SizedBox(height: 16),
                _buildDeliverySection(),
                const SizedBox(height: 16),
                _buildNotesSection(),
                const SizedBox(height: 24),
                _buildSubmitButton(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      title: const Text('New Delivery Request'),
      backgroundColor: Colors.green.shade700,
      foregroundColor: Colors.white,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(Icons.close),
        onPressed: _handleClose,
      ),
    );
  }

  Widget _buildProductSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(
              Icons.agriculture,
              'Product Details',
              'Select the product you want to deliver',
            ),
            const SizedBox(height: 16),
            _buildProductDropdown(),
            const SizedBox(height: 12),
            _buildQuantityField(),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(IconData icon, String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.green.shade100,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: Colors.green.shade700, size: 22),
            ),
            const SizedBox(width: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.only(left: 46),
          child: Text(
            subtitle,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProductDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _selectedProductId,
      focusNode: _focusNodes[0],
      decoration: InputDecoration(
        labelText: 'Product Name *',
        prefixIcon: Icon(Icons.production_quantity_limits, color: Colors.green.shade700),
        border: const OutlineInputBorder(),
        hintText: 'Select a product',
        helperText: 'Choose from available products',
        helperStyle: TextStyle(fontSize: 12, color: Colors.grey.shade500),
        filled: true,
        fillColor: Colors.white,
      ),
      items: _availableProducts.map((product) {
        return DropdownMenuItem<String>(
          value: product.id,
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  product.unit,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      product.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    if (product.hsCode != null && product.hsCode!.isNotEmpty)
                      Text(
                        'HS Code: ${product.hsCode}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
      onChanged: (value) {
        setState(() {
          _selectedProductId = value;
          // Auto-focus quantity after selection
          if (value != null) {
            _focusNodes[1].requestFocus();
          }
        });
      },
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Please select a product';
        }
        return null;
      },
      isExpanded: true,
      icon: Icon(Icons.arrow_drop_down, color: Colors.green.shade700),
      dropdownColor: Colors.white,
      borderRadius: BorderRadius.circular(12),
      style: const TextStyle(color: Colors.black87, fontSize: 16),
      menuMaxHeight: 200.0,
    );
  }

  Widget _buildQuantityField() {
    final selectedProduct = _availableProducts.firstWhere(
      (p) => p.id == _selectedProductId,
      orElse: () => _availableProducts.first,
    );

    return TextFormField(
      controller: _quantityController,
      focusNode: _focusNodes[1],
      decoration: InputDecoration(
        labelText: 'Quantity *',
        border: const OutlineInputBorder(),
        suffixText: _selectedProductId != null ? selectedProduct.unit : 'KG',
        suffixStyle: TextStyle(
          color: Colors.green.shade700,
          fontWeight: FontWeight.bold,
        ),
        hintText: 'Enter quantity',
        helperText: 'Amount you want to deliver',
        helperStyle: TextStyle(fontSize: 12, color: Colors.grey.shade500),
        prefixIcon: Icon(Icons.scale, color: Colors.green.shade700),
        filled: true,
        fillColor: Colors.white,
      ),
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      onEditingComplete: () => _focusNodes[2].requestFocus(),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d*$')),
      ],
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Please enter quantity';
        }
        final quantity = double.tryParse(value);
        if (quantity == null) {
          return 'Please enter a valid number';
        }
        if (quantity <= 0) {
          return 'Quantity must be greater than 0';
        }
        if (quantity > 999999) {
          return 'Quantity is too large';
        }
        return null;
      },
    );
  }

  Widget _buildDeliverySection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(
              Icons.local_shipping,
              'Delivery Details',
              'Order source, contact, and pickup branch',
            ),
            const SizedBox(height: 14),
            _buildOrderSourceDropdown(),
            const SizedBox(height: 14),
            _buildPhoneField(),
            const SizedBox(height: 14),
            _buildBranchDropdown(),
          ],
        ),
      ),
    );
  }

  Widget _buildPhoneField() {
    return TextFormField(
      controller: _phoneController,
      focusNode: _focusNodes[2],
      decoration: const InputDecoration(
        labelText: 'Farmer Phone Number *',
        prefixIcon: Icon(Icons.phone_android, color: Colors.blue),
        border: OutlineInputBorder(),
        hintText: '0712 345678',
        contentPadding: EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        filled: true,
        fillColor: Colors.white,
      ),
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.next,
      onEditingComplete: () => _focusNodes[3].requestFocus(),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[\d\s\-+]')),
      ],
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Phone number is required';
        }
        final cleaned = value.replaceAll(RegExp(r'[\s\-+]'), '');
        if (cleaned.length < 8 || cleaned.length > 15) {
          return 'Phone must be 8-15 digits';
        }
        if (!RegExp(r'^[0-9]+$').hasMatch(cleaned)) {
          return 'Invalid phone format';
        }
        return null;
      },
    );
  }

  Widget _buildBranchDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _selectedBranch,
      focusNode: _focusNodes[3],
      decoration: const InputDecoration(
        labelText: 'IceMark Branch *',
        prefixIcon: Icon(Icons.storefront, color: Colors.orange),
        border: OutlineInputBorder(),
        hintText: 'Select nearby branch',
        contentPadding: EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        filled: true,
        fillColor: Colors.white,
      ),
      items: _branches.map((branch) {
        return DropdownMenuItem<String>(
          value: branch.id,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                branch.name,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              Text(
                branch.location,
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        );
      }).toList(),
      selectedItemBuilder: (context) {
        return _branches.map((branch) {
          return Text(
            branch.name,
            style: const TextStyle(color: Colors.black87, fontSize: 16),
            overflow: TextOverflow.ellipsis,
          );
        }).toList();
      },
      onChanged: (value) {
        setState(() {
          _selectedBranch = value;
        });
      },
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Please select a branch';
        }
        return null;
      },
      isExpanded: true,
      icon: Icon(Icons.arrow_drop_down, color: Colors.orange.shade700),
      dropdownColor: Colors.white,
      borderRadius: BorderRadius.circular(12),
      style: const TextStyle(color: Colors.black87, fontSize: 16),
      menuMaxHeight: 200.0,
    );
  }

  Widget _buildOrderSourceDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: _selectedOrderSource,
      decoration: const InputDecoration(
        labelText: 'Order Source *',
        prefixIcon: Icon(Icons.source, color: Colors.purple),
        border: OutlineInputBorder(),
        hintText: 'Select source',
        contentPadding: EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        filled: true,
        fillColor: Colors.white,
      ),
      items: _orderSources.map((source) {
        return DropdownMenuItem<String>(
          value: source,
          child: Text(source),
        );
      }).toList(),
      onChanged: (value) {
        setState(() {
          _selectedOrderSource = value;
        });
      },
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Please select an order source';
        }
        return null;
      },
      isExpanded: true,
      icon: Icon(Icons.arrow_drop_down, color: Colors.purple.shade700),
      dropdownColor: Colors.white,
      borderRadius: BorderRadius.circular(12),
      style: const TextStyle(color: Colors.black87, fontSize: 16),
      menuMaxHeight: 200.0,
    );
  }

  Widget _buildNotesSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(
              Icons.note_add,
              'Additional Notes',
              'Optional information',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _notesController,
              focusNode: _focusNodes[3],
              decoration: const InputDecoration(
                hintText: 'Special instructions, delivery time preferences, or other notes...',
                border: OutlineInputBorder(),
                helperText: 'Optional: Add any special requirements',
                helperStyle: TextStyle(fontSize: 12),
                filled: true,
                fillColor: Colors.white,
              ),
              maxLines: 3,
              validator: (value) {
                if (value != null && value.length > 500) {
                  return 'Notes are too long (max 500 characters)';
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      height: 56,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: (_isLoading || _isSubmitting) ? null : _submitRequest,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.green.shade700,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 2,
        ),
        child: _isLoading || _isSubmitting
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _isSubmitting ? 'Submitting...' : 'Saving...',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              )
            : const Text(
                'Submit Delivery Request',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }

  Future<void> _submitRequest() async {
    // Trim text fields
    _phoneController.text = _phoneController.text.trim();
    _notesController.text = _notesController.text.trim();
    _quantityController.text = _quantityController.text.trim();

    if (!_formKey.currentState!.validate()) {
      _focusFirstError();
      return;
    }

    setState(() {
      _isSubmitting = true;
      _isLoading = true;
    });

    try {
      final farmerId = ref.read(currentFarmerIdProvider);
      final farmerName = ref.read(farmerNameProvider);

      if (farmerId == null) {
        _showError('Please login first');
        return;
      }

      final selectedProduct = _availableProducts.firstWhere(
        (p) => p.id == _selectedProductId,
      );
      final selectedBranch = _branches.firstWhere(
        (b) => b.id == _selectedBranch,
      );

      final quantityText = _quantityController.text.replaceAll(',', '').trim();
      final quantity = double.tryParse(quantityText);
      if (quantity == null) {
        _showError('Please enter a valid quantity');
        return;
      }

      // Submit to server first
      final request = DeliveryRequest.create(
        farmerId: farmerId.toString(),
        farmerName: farmerName,
        productName: selectedProduct.name,
        productId: selectedProduct.hsCode ?? selectedProduct.id,
        quantity: quantity,
        unit: selectedProduct.unit,
        hsCode: selectedProduct.hsCode,
        notes: _notesController.text,
        deliveryAddress: selectedBranch.location,
        contactPhone: _phoneController.text,
        metadata: {
          'branchId': selectedBranch.id,
          'branchName': selectedBranch.name,
          'orderSource': _selectedOrderSource,
        },
      );

      final savedRequest = await ref
          .read(deliveryRequestProvider.notifier)
          .addRequest(request);

      if (mounted) {
        Navigator.pop(context, savedRequest);
        _showSuccess(
          savedRequest,
          synced: savedRequest.isSynced,
          error: savedRequest.metadata['syncError']?.toString(),
        );
      }
    } catch (e) {
      _showError('Failed to create request: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
          _isLoading = false;
        });
      }
    }
  }

  void _showSuccess(DeliveryRequest request, {bool synced = true, String? error}) {
    final message = synced 
        ? '✅ Delivery Request Created Successfully!'
        : '⚠️ Request saved locally but sync failed';
    
    final subtitle = synced
        ? 'Order #${request.orderNumber} sent to server'
        : 'Will retry when online. Error: $error';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
              ),
            ),
            if (synced) ...[
              const SizedBox(height: 2),
              Text(
                '📦 ${request.deliveryAddress}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w300,
                ),
              ),
            ],
          ],
        ),
        backgroundColor: synced ? Colors.green : Colors.orange,
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'View',
          textColor: Colors.white,
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => DeliveryRequestDetailScreen(request: request),
              ),
            );
          },
        ),
      ),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('❌ $message'),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _focusFirstError() {
    final state = _formKey.currentState;
    if (state != null && !state.validate()) {
      for (var node in _focusNodes) {
        if (node.hasFocus) {
          node.unfocus();
          break;
        }
      }
      _focusNodes[0].requestFocus();
    }
  }

  void _handleClose() async {
    if (_formHasData()) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Discard Request?'),
          content: const Text(
            'You have unsaved changes. Do you want to discard this delivery request?'
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Continue Editing'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      if (confirm == true && mounted) {
        Navigator.pop(context);
      }
    } else {
      Navigator.pop(context);
    }
  }

  bool _formHasData() {
    return _selectedProductId != null ||
        _quantityController.text.isNotEmpty ||
        _phoneController.text.isNotEmpty ||
        _selectedBranch != null ||
        _selectedOrderSource != null ||
        _notesController.text.isNotEmpty;
  }
}

// ============================================================================
// PART 6: DELIVERY REQUEST LIST SCREEN
// ============================================================================

class DeliveryRequestListScreen extends ConsumerStatefulWidget {
  const DeliveryRequestListScreen({super.key});

  @override
  ConsumerState<DeliveryRequestListScreen> createState() => _DeliveryRequestListScreenState();
}

class _DeliveryRequestListScreenState extends ConsumerState<DeliveryRequestListScreen> {
  DeliveryRequestStatus? _selectedFilter;
  bool _isLoading = true;
  bool _isSyncing = false;
  Timer? _refreshTimer;
  StreamSubscription<Map<String, dynamic>>? _deliveryUpdateSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final socket = ref.read(socketServiceProvider);
      socket.initialize();
      socket.updateFarmerId(ref.read(currentFarmerIdProvider));
      _deliveryUpdateSubscription = socket.deliveryRequestUpdates.listen((data) {
        ref.read(deliveryRequestProvider.notifier).applyServerRequestUpdate(data);
      });
    });
    _loadRequests();
    _startAutoRefresh();
  }

  Future<void> _loadRequests() async {
    setState(() => _isLoading = true);
    final farmerId = ref.read(currentFarmerIdProvider);
    debugPrint('🌾 _loadRequests called with farmerId: $farmerId');
    if (farmerId != null) {
      await ref.read(deliveryRequestProvider.notifier).loadDeliveryRequests(farmerId);
    } else {
      debugPrint('⚠️ WARNING: currentFarmerIdProvider is NULL - check provider initialization');
    }
    setState(() => _isLoading = false);
  }

  Future<void> _refreshRequests() async {
    final farmerId = ref.read(currentFarmerIdProvider);
    debugPrint('🔄 _refreshRequests called with farmerId: $farmerId');
    if (farmerId != null) {
      await ref.read(deliveryRequestProvider.notifier).loadDeliveryRequests(farmerId);
    }
  }

  Future<void> _syncRequests() async {
    setState(() => _isSyncing = true);
    try {
      await ref.read(deliveryRequestProvider.notifier).syncAllRequests();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ All requests synced successfully'),
            backgroundColor: Colors.green,
          ),
        );
        await _refreshRequests();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Sync failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  void _startAutoRefresh() {
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      if (!mounted) return;
      final farmerId = ref.read(currentFarmerIdProvider);
      if (farmerId != null) {
        await ref.read(deliveryRequestProvider.notifier).loadDeliveryRequests(farmerId);
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _deliveryUpdateSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int?>(currentFarmerIdProvider, (previous, next) {
      if (next != null && next != previous) {
        _loadRequests();
      }
    });

    final requests = ref.watch(deliveryRequestProvider);
    final filteredRequests = _filterRequests(requests);
    final unsyncedCount = requests.where((r) => !r.isSynced).length;

    return Scaffold(
      appBar: _buildAppBar(requests, unsyncedCount),
      body: Container(
        color: const Color(0xFFF5F7FA),
        child: Column(
          children: [
            _buildStatsSection(requests),
            _buildStatusFilter(),
            if (unsyncedCount > 0) _buildSyncBanner(unsyncedCount),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : filteredRequests.isEmpty
                      ? _buildEmptyState()
                      : RefreshIndicator(
                          onRefresh: _refreshRequests,
                          child: ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: filteredRequests.length,
                            itemBuilder: (context, index) => _buildRequestCard(filteredRequests[index]),
                          ),
                        ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.of(context).push<DeliveryRequest>(
            MaterialPageRoute(builder: (_) => const CreateDeliveryRequestScreen())
          );
          if (result != null) {
            await _refreshRequests();
          }
        },
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Request', style: TextStyle(fontWeight: FontWeight.w600)),
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(List<DeliveryRequest> requests, int unsyncedCount) {
    final pending = requests.where((r) => r.status == DeliveryRequestStatus.requested).length;

    return AppBar(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.local_shipping, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Delivery Requests',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
                Text(
                  pending > 0 ? '$pending pending approval' : 'Manage your deliveries',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ],
            ),
          ),
        ],
      ),
      backgroundColor: Colors.green.shade700,
      elevation: 0,
      actions: [
        if (unsyncedCount > 0)
          Container(
            margin: const EdgeInsets.only(right: 4),
            child: Badge(
              label: Text('$unsyncedCount'),
              backgroundColor: Colors.orange,
              child: IconButton(
                icon: const Icon(Icons.sync_problem, color: Colors.white),
                onPressed: _isSyncing ? null : _syncRequests,
              ),
            ),
          ),
        if (pending > 0)
          Container(
            margin: const EdgeInsets.only(right: 4),
            child: Badge(
              label: Text('$pending'),
              backgroundColor: Colors.orange,
              child: const Icon(Icons.notifications, color: Colors.white),
            ),
          ),
        IconButton(
          icon: _isSyncing
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                )
              : const Icon(Icons.refresh, color: Colors.white),
          onPressed: _isSyncing ? null : _refreshRequests,
        ),
      ],
    );
  }

  Widget _buildSyncBanner(int count) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off, color: Colors.orange.shade700),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '$count pending ${count == 1 ? 'request' : 'requests'} need sync',
              style: TextStyle(color: Colors.orange.shade900, fontWeight: FontWeight.w500),
            ),
          ),
          TextButton(
            onPressed: _isSyncing ? null : _syncRequests,
            style: TextButton.styleFrom(
              backgroundColor: Colors.orange.shade700,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: _isSyncing
                ? const SizedBox(
                    height: 16,
                    width: 16,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                  )
                : const Text('Sync Now', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsSection(List<DeliveryRequest> requests) {
    final pending = requests.where((r) => r.status == DeliveryRequestStatus.requested).length;
    final approved = requests.where((r) => r.status == DeliveryRequestStatus.approved).length;
    final inProgress = requests.where((r) => r.status == DeliveryRequestStatus.inProgress).length;
    final delivered = requests.where((r) => r.status == DeliveryRequestStatus.delivered).length;

    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem('📝 Pending', pending, Colors.orange),
          _buildStatItem('✅ Approved', approved, Colors.green),
          _buildStatItem('🚚 In Progress', inProgress, Colors.blue),
          _buildStatItem('📦 Done', delivered, Colors.teal),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, int count, Color color) {
    return Column(
      children: [
        Text(
          count.toString(),
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  Widget _buildStatusFilter() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          _buildFilterChip('All', null),
          const SizedBox(width: 8),
          ...DeliveryRequestStatus.values.map(
            (status) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _buildFilterChip(status.label, status),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, DeliveryRequestStatus? status) {
    final isSelected = _selectedFilter == status;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) => setState(() => _selectedFilter = selected ? status : null),
      backgroundColor: Colors.grey[100],
      selectedColor: Colors.green.shade50,
      checkmarkColor: Colors.green,
      labelStyle: TextStyle(
        color: isSelected ? Colors.green.shade700 : Colors.grey[700],
        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isSelected ? Colors.green.shade300 : Colors.transparent,
          width: 1.5,
        ),
      ),
    );
  }

  List<DeliveryRequest> _filterRequests(List<DeliveryRequest> requests) {
    if (_selectedFilter == null) return requests;
    return requests.where((r) => r.status == _selectedFilter).toList();
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.local_shipping_outlined,
              size: 64,
              color: Colors.green.shade300,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'No Delivery Requests',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Create your first delivery request.\nTap the green button below.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestCard(DeliveryRequest request) {
    final progress = request.progressPercentage;
    final isEditable = request.status.isEditable;
    final isSynced = request.isSynced;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isSynced ? request.status.color.withValues(alpha: 0.2) : Colors.orange.withValues(alpha: 0.3),
          width: isSynced ? 1.5 : 2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      if (!isSynced) ...[
                        Icon(Icons.cloud_off, size: 12, color: Colors.orange.shade700),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        request.orderNumber,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isSynced ? Colors.grey[700] : Colors.orange.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: request.status.color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: request.status.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        request.status.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: request.status.color,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.agriculture, color: Colors.green, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.productName,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '${request.requestedQuantity} ${request.unit} requested',
                        style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ),
                if (request.metadata['branchName'] != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      request.metadata['branchName'],
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.orange.shade700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (request.status != DeliveryRequestStatus.requested &&
                request.status != DeliveryRequestStatus.rejected)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Delivered: ${request.deliveredQuantity.toStringAsFixed(1)} ${request.unit}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                      Text(
                        '${(progress * 100).toInt()}%',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: Colors.grey[200],
                      color: request.status.color,
                    ),
                  ),
                ],
              ),
            if (request.deliveryAddress != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Icon(Icons.location_on, size: 14, color: Colors.grey[500]),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        request.deliveryAddress!,
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            if (request.metadata['orderSource'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    Icon(Icons.source, size: 12, color: Colors.grey[400]),
                    const SizedBox(width: 4),
                    Text(
                      'Source: ${request.metadata['orderSource']}',
                      style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (isEditable)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _showEditDialog(request),
                      icon: const Icon(Icons.edit, size: 18),
                      label: const Text('Edit'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.blue,
                        side: BorderSide(color: Colors.blue.shade300),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                if (isEditable) const SizedBox(width: 8),
                if (request.status == DeliveryRequestStatus.requested)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _showRequestDetails(request),
                      icon: const Icon(Icons.info, size: 18),
                      label: const Text('View Details'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.orange,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                if (request.status == DeliveryRequestStatus.approved)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _showStartDeliveryDialog(request),
                      icon: const Icon(Icons.play_arrow, size: 18),
                      label: const Text('Start Delivery'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                if (request.status == DeliveryRequestStatus.inProgress)
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _showAddBatchDialog(request),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(
                        'Deliver ${request.remainingQuantity.toStringAsFixed(1)} ${request.unit}',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                if (!request.status.isTerminal)
                  IconButton(
                    onPressed: () => _showCancelDialog(request),
                    icon: const Icon(Icons.close_rounded, color: Colors.red),
                    tooltip: 'Cancel request',
                  ),
              ],
            ),
            if (request.status == DeliveryRequestStatus.rejected &&
                request.rejectionReason != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info, color: Colors.red.shade400, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Rejected: ${request.rejectionReason}',
                          style: TextStyle(fontSize: 12, color: Colors.red.shade700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showRequestDetails(DeliveryRequest request) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Request #${request.orderNumber}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildDetailRow('Product', request.productName),
              _buildDetailRow('Quantity', '${request.requestedQuantity} ${request.unit}'),
              if (request.deliveryAddress != null) 
                _buildDetailRow('Address', request.deliveryAddress!),
              if (request.contactPhone != null) 
                _buildDetailRow('Phone', request.contactPhone!),
              if (request.metadata['orderSource'] != null) 
                _buildDetailRow('Source', request.metadata['orderSource']),
              if (request.notes != null) 
                _buildDetailRow('Notes', request.notes!),
              _buildDetailRow('Created', DateFormat('MMM d, y HH:mm').format(request.createdAt)),
              _buildDetailRow('Status', request.status.label),
              if (!request.isSynced)
                _buildDetailRow('Sync', '⚠️ Not synced'),
              if (request.serverOrderId != null)
                _buildDetailRow('Server ID', request.serverOrderId!),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.grey),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  void _showEditDialog(DeliveryRequest request) {
    final productController = TextEditingController(text: request.productName);
    final quantityController = TextEditingController(text: request.requestedQuantity.toString());
    final notesController = TextEditingController(text: request.notes ?? '');
    final addressController = TextEditingController(text: request.deliveryAddress ?? '');
    final phoneController = TextEditingController(text: request.contactPhone ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit Request'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: productController,
                decoration: const InputDecoration(
                  labelText: 'Product Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: quantityController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Quantity',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: addressController,
                decoration: const InputDecoration(
                  labelText: 'Delivery Address',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Contact Phone',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: notesController,
                decoration: const InputDecoration(
                  labelText: 'Notes',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final quantity = double.tryParse(quantityController.text);
              if (quantity == null || quantity <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please enter valid quantity'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }

              ref.read(deliveryRequestProvider.notifier).editRequest(
                request.id,
                productName: productController.text,
                requestedQuantity: quantity,
                notes: notesController.text,
                deliveryAddress: addressController.text,
                contactPhone: phoneController.text,
              );

              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('✅ Request updated'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Save Changes'),
          ),
        ],
      ),
    );
  }

  void _showStartDeliveryDialog(DeliveryRequest request) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start Delivery'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('You are about to start delivery for:'),
            const SizedBox(height: 8),
            Text(
              request.productName,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text('${request.requestedQuantity} ${request.unit} total'),
            const SizedBox(height: 16),
            const Text(
              'You can deliver in multiple batches.',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              ref.read(deliveryRequestProvider.notifier).updateStatus(
                request.id,
                DeliveryRequestStatus.inProgress,
              );
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('🚚 Delivery started!'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: const Text('Start Now'),
          ),
        ],
      ),
    );
  }

  void _showAddBatchDialog(DeliveryRequest request) {
    final controller = TextEditingController();
    final remaining = request.remainingQuantity;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Deliver Quantity'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Remaining: ${remaining.toStringAsFixed(1)} ${request.unit}'),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Quantity to deliver (${request.unit})',
                border: const OutlineInputBorder(),
                suffixText: request.unit,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final quantity = double.tryParse(controller.text);
              if (quantity == null || quantity <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Please enter a valid quantity'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }
              if (quantity > remaining) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Cannot exceed remaining quantity ($remaining)'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }

              ref.read(deliveryRequestProvider.notifier).addBatch(
                request.id,
                quantity,
              );
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('✅ Delivered $quantity ${request.unit}'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Deliver'),
          ),
        ],
      ),
    );
  }

  void _showCancelDialog(DeliveryRequest request) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Request'),
        content: const Text('Are you sure you want to cancel this delivery request?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('No'),
          ),
          ElevatedButton(
            onPressed: () {
              ref.read(deliveryRequestProvider.notifier).cancelRequest(request.id);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Request cancelled'),
                  backgroundColor: Colors.red,
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// PART 7: DETAIL SCREEN
// ============================================================================

class DeliveryRequestDetailScreen extends StatelessWidget {
  final DeliveryRequest request;

  const DeliveryRequestDetailScreen({
    super.key,
    required this.request,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Order #${request.orderNumber}'),
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
        actions: [
          if (!request.isSynced)
            Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.orange,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Offline',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStatusCard(),
            const SizedBox(height: 16),
            _buildProductCard(),
            const SizedBox(height: 16),
            _buildDeliveryCard(),
            const SizedBox(height: 16),
            if (request.batches.isNotEmpty) _buildBatchesCard(),
            if (request.notes != null) _buildNotesCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: request.status.color.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.info_outline,
                    color: request.status.color,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.status.label,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: request.status.color,
                        ),
                      ),
                      Text(
                        request.status.description,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text('Order Number: '),
                Text(
                  request.orderNumber,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            if (request.serverOrderId != null)
              Row(
                children: [
                  const Text('Server ID: '),
                  Text(
                    request.serverOrderId!,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            Row(
              children: [
                const Text('Created: '),
                Text(
                  DateFormat('MMM d, y HH:mm').format(request.createdAt),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            if (request.approvedAt != null)
              Row(
                children: [
                  const Text('Approved: '),
                  Text(
                    DateFormat('MMM d, y HH:mm').format(request.approvedAt!),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            if (request.completedAt != null)
              Row(
                children: [
                  const Text('Completed: '),
                  Text(
                    DateFormat('MMM d, y HH:mm').format(request.completedAt!),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.agriculture, color: Colors.green),
                const SizedBox(width: 8),
                const Text(
                  'Product Details',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  request.productName,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${request.requestedQuantity} ${request.unit}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Delivered: ${request.deliveredQuantity} ${request.unit}',
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: request.progressPercentage,
                minHeight: 8,
                backgroundColor: Colors.grey[200],
                color: request.status.color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveryCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.local_shipping, color: Colors.orange),
                const SizedBox(width: 8),
                const Text(
                  'Delivery Details',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (request.deliveryAddress != null) ...[
              Row(
                children: [
                  const Icon(Icons.location_on, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      request.deliveryAddress!,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            if (request.contactPhone != null) ...[
              Row(
                children: [
                  const Icon(Icons.phone, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Text(
                    request.contactPhone!,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            if (request.metadata['orderSource'] != null) ...[
              Row(
                children: [
                  const Icon(Icons.source, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Text(
                    'Source: ${request.metadata['orderSource']}',
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            if (request.metadata['branchName'] != null) ...[
              Row(
                children: [
                  const Icon(Icons.storefront, size: 16, color: Colors.grey),
                  const SizedBox(width: 8),
                  Text(
                    'Branch: ${request.metadata['branchName']}',
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBatchesCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.history, color: Colors.blue),
                const SizedBox(width: 8),
                const Text(
                  'Delivery Batches',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Text(
                  '${request.batches.length} batches',
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...request.batches.map((batch) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    DateFormat('MMM d, HH:mm').format(batch.deliveredAt),
                    style: TextStyle(color: Colors.grey[600]),
                  ),
                  Text(
                    '${batch.quantity} ${request.unit}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildNotesCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.note, color: Colors.purple),
                const SizedBox(width: 8),
                const Text(
                  'Notes',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              request.notes!,
              style: TextStyle(color: Colors.grey[700]),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// PART 8: NAVIGATION HELPER
// ============================================================================

class DeliveryNavigation {
  static void goToDeliveryList(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const DeliveryRequestListScreen()),
    );
  }

  static Future<DeliveryRequest?> goToCreateDelivery(BuildContext context) async {
    return await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreateDeliveryRequestScreen()),
    );
  }

  static void goToDeliveryDetail(BuildContext context, DeliveryRequest request) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DeliveryRequestDetailScreen(request: request),
      ),
    );
  }
}