// ============================================================================
// PRODUCT UPLOAD SCREEN
// ============================================================================
// This screen allows farmers to:
// 1. View their existing products in a list
// 2. Add new products with photos
// 3. Upload products for EFris registration (offline-first)
// 4. Track product status (Pending/Synced/Draft)
// ============================================================================

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:farm_gate_app/views/screens/product_add_screen.dart';
import 'package:farm_gate_app/views/screens/product_edit_screen.dart';

import 'package:farm_gate_app/models/product.dart';
import 'package:farm_gate_app/providers/providers.dart';
import 'package:farm_gate_app/repositories/product_repository.dart';
import 'package:farm_gate_app/utils/sample_data.dart';

// ============================================================================
// PRODUCT UPLOAD SCREEN WIDGET
// ============================================================================
// Main widget that manages product upload and product display.
// Uses Riverpod for state management and offline-first storage.
// ============================================================================

class ProductUploadScreen extends ConsumerStatefulWidget {
  const ProductUploadScreen({super.key});

  @override
  ConsumerState<ProductUploadScreen> createState() =>
      _ProductUploadScreenState();
}

// ============================================================================
// PRODUCT UPLOAD SCREEN STATE
// ============================================================================
// Manages product list, form state, image selection, and sync status.
// ============================================================================

class _ProductUploadScreenState extends ConsumerState<ProductUploadScreen> {
  // ---- Dependencies ----
  final ProductRepository _productRepo = ProductRepository();

  // ---- State Variables ----
  bool _isLoadingProducts = true;
  List<Product> _products = <Product>[];

  // ==========================================================================
  // LIFECYCLE METHODS
  // ==========================================================================

  @override
  void initState() {
    super.initState();
    // Load products after first frame is built
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshProducts();
    });
  }

  @override
  void dispose() {
    super.dispose();
  }

  // ==========================================================================
  // DATA LOADING METHODS
  // ==========================================================================

  /// Loads products from local database or falls back to sample data
  Future<void> _refreshProducts() async {
    setState(() => _isLoadingProducts = true);

    final farmerId = ref.read(currentFarmerIdProvider);

    if (farmerId != null) {
      // Load products for logged-in farmer
      final products = await _productRepo.getProductsForFarmer(farmerId);
      if (!mounted) return;

      setState(() {
        _products = products.isNotEmpty ? products : SampleData.getSampleProducts();
        _isLoadingProducts = false;
      });
    } else {
      // Fallback to sample data when no farmer is logged in
      if (!mounted) return;
      setState(() {
        _products = SampleData.getSampleProducts();
        _isLoadingProducts = false;
      });
    }
  }

  // ==========================================================================
  // IMAGE PICKING METHODS
  // ==========================================================================


  // ==========================================================================
  // HELPER METHODS
  // ==========================================================================

  /// Formats date for display (e.g., "2d ago", "3h ago", "just now")
  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays >= 1) {
      return '${difference.inDays}d ago';
    }
    if (difference.inHours >= 1) {
      return '${difference.inHours}h ago';
    }
    return 'just now';
  }

  /// Returns the appropriate status color for sync status
  Color _getStatusColor(String? syncStatus) {
    switch (syncStatus) {
      case 'SYNCED':
        return Colors.green;
      case 'PENDING':
        return Colors.orange;
      default:
        return Colors.blue;
    }
  }

  /// Returns the appropriate status label for sync status
  String _getStatusLabel(String? syncStatus) {
    switch (syncStatus) {
      case 'SYNCED':
        return 'Available';
      case 'PENDING':
        return 'Syncing';
      default:
        return 'Draft';
    }
  }


  // ==========================================================================
  // UI BUILD METHOD
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('📦 Supplies'),
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          // ---- Refresh Button ----
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refreshProducts,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () async {
              final added = await Navigator.of(context).push<bool?>(
                MaterialPageRoute(builder: (_) => const ProductAddScreen()),
              );
              if (added == true) await _refreshProducts();
            },
            tooltip: 'Add Product',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ---- Page Header ----
                const Text(
                  'Supplies',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'View your current supplies and add new items for the farm gate.',
                  style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                ),
                const SizedBox(height: 24),

                // ============================================================
                // SECTION 1: PRODUCT LIST
                // ============================================================

                // ---- Loading State ----
                if (_isLoadingProducts)
                  const Center(child: CircularProgressIndicator())

                // ---- Empty State ----
                    else if (_products.isEmpty)
                  Card(
                    color: Colors.grey[50],
                    elevation: 8,
                    shadowColor: Colors.grey.shade900.withValues(alpha: 0.18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: const [
                          Icon(Icons.storefront, size: 56, color: Colors.green),
                          SizedBox(height: 12),
                          Text(
                            'No products yet',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Add your first product and attach photos to improve visibility.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  )

                // ---- Product List (responsive) ----
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final crossAxisCount = constraints.maxWidth > 720 ? 2 : 1;
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: crossAxisCount == 1 ? 5.5 : 3.8,
                        ),
                        itemCount: _products.length,
                        itemBuilder: (context, index) {
                          final product = _products[index];
                          final statusColor = _getStatusColor(product.syncStatus);
                          final statusLabel = _getStatusLabel(product.syncStatus);

                          return InkWell(
                            onTap: () async {
                              final changed = await Navigator.of(context).push<bool?>(
                                MaterialPageRoute(builder: (_) => ProductEditScreen(product: product)),
                              );
                              if (changed == true) await _refreshProducts();
                            },
                              child: Card(
                              elevation: 6,
                              shadowColor: Colors.grey.shade900.withValues(alpha: 0.22),
                              margin: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // ---- Product Image ----
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: product.photosLocalPaths.isNotEmpty
                                          ? Image.file(
                                              File(product.photosLocalPaths.first),
                                              width: 72,
                                              height: 72,
                                              fit: BoxFit.cover,
                                            )
                                          : Container(
                                              width: 72,
                                              height: 72,
                                              color: Colors.green.shade50,
                                              child: const Icon(
                                                Icons.storefront,
                                                size: 34,
                                                color: Colors.green,
                                              ),
                                            ),
                                    ),
                                    const SizedBox(width: 12),

                                    // ---- Product Info ----
                                    Expanded(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  product.cropName,
                                                  maxLines: 2,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              // Status Badge
                                              Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: statusColor.withValues(alpha: 0.12),
                                                  borderRadius: BorderRadius.circular(999),
                                                ),
                                                child: Text(
                                                  statusLabel,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: statusColor,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          // Quantity
                                          Text(
                                            '${product.quantity.toStringAsFixed(0)} ${product.unit}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: Colors.grey[700],
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          // Date added
                                          Text(
                                            'Added ${_formatDate(product.createdAt)}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey[500],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),

                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}