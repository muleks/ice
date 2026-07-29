import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/models/order.dart';

/// Represents the state of an incoming order call
class IncomingOrderState {
  final Order? order;
  final bool isVisible;
  final DateTime? arrivedAt;

  const IncomingOrderState({
    this.order,
    this.isVisible = false,
    this.arrivedAt,
  });

  IncomingOrderState copyWith({
    Order? order,
    bool? isVisible,
    DateTime? arrivedAt,
  }) {
    return IncomingOrderState(
      order: order ?? this.order,
      isVisible: isVisible ?? this.isVisible,
      arrivedAt: arrivedAt ?? this.arrivedAt,
    );
  }
}

/// Provider for managing incoming order calls
final incomingOrderProvider = StateNotifierProvider<IncomingOrderNotifier, IncomingOrderState>(
  (ref) => IncomingOrderNotifier(),
);

class IncomingOrderNotifier extends StateNotifier<IncomingOrderState> {
  IncomingOrderNotifier() : super(const IncomingOrderState());

  /// Show incoming order call
  void showIncomingOrder(Order order) {
    state = IncomingOrderState(
      order: order,
      isVisible: true,
      arrivedAt: DateTime.now(),
    );
  }

  /// Dismiss the call (user tapped accept or reject)
  void dismissCall() {
    state = const IncomingOrderState(
      order: null,
      isVisible: false,
      arrivedAt: null,
    );
  }

  /// Clear state
  void reset() {
    state = const IncomingOrderState();
  }
}
