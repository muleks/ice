import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:farm_gate_app/models/product.dart';
import 'package:farm_gate_app/repositories/product_repository.dart';

class ProductEditScreen extends ConsumerStatefulWidget {
  final Product product;

  const ProductEditScreen({super.key, required this.product});

  @override
  ConsumerState<ProductEditScreen> createState() => _ProductEditScreenState();
}

class _ProductEditScreenState extends ConsumerState<ProductEditScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _cropController;
  late TextEditingController _quantityController;
  String _unit = 'KG';
  String _syncStatus = 'PENDING';
  final List<String> _images = [];
  final ImagePicker _picker = ImagePicker();
  final ProductRepository _repo = ProductRepository();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _cropController = TextEditingController(text: widget.product.cropName);
    _quantityController = TextEditingController(text: widget.product.quantity.toStringAsFixed(0));
    _unit = widget.product.unit;
    _syncStatus = widget.product.syncStatus;
    _images.addAll(widget.product.photosLocalPaths);
  }

  @override
  void dispose() {
    _cropController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    try {
      final picked = await _picker.pickMultiImage();
      if (picked.isNotEmpty) {
        setState(() => _images.addAll(picked.map((e) => e.path)));
      }
    } catch (_) {
      final file = await _picker.pickImage(source: ImageSource.gallery);
      if (file != null) setState(() => _images.add(file.path));
    }
  }

  void _removeImageAt(int idx) {
    setState(() => _images.removeAt(idx));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    final qty = double.tryParse(_quantityController.text.replaceAll(',', '')) ?? widget.product.quantity;

    final updated = widget.product.copyWith(
      cropName: _cropController.text.trim(),
      quantity: qty,
      unit: _unit,
      photosLocalPaths: List<String>.from(_images),
      syncStatus: _syncStatus,
    );

    try {
      await _repo.updateProduct(updated);
      if (!mounted) return;
      final nav = Navigator.of(context);
      final messenger = ScaffoldMessenger.of(context);
      nav.pop(true);
      messenger.showSnackBar(const SnackBar(content: Text('Product updated'), backgroundColor: Colors.green));
    } catch (e) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(SnackBar(content: Text('Failed to update product: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _confirmAndDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete product?'),
        content: const Text('This will remove the product permanently.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isSaving = true);
    try {
      await _repo.deleteProduct(widget.product.id!);
      if (!mounted) return;
      final nav = Navigator.of(context);
      final messenger = ScaffoldMessenger.of(context);
      nav.pop(true);
      messenger.showSnackBar(const SnackBar(content: Text('Product deleted'), backgroundColor: Colors.red));
    } catch (e) {
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(SnackBar(content: Text('Failed to delete product: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Product'),
        backgroundColor: Colors.green.shade700,
        actions: [
          IconButton(
            onPressed: _isSaving ? null : _confirmAndDelete,
            icon: const Icon(Icons.delete),
            tooltip: 'Delete',
          ),
          TextButton(
            onPressed: _isSaving ? null : _save,
            child: _isSaving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text('Save', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _cropController,
                  decoration: const InputDecoration(labelText: 'Crop Name', border: OutlineInputBorder()),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter crop name' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _quantityController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Quantity', border: OutlineInputBorder()),
                  validator: (v) => (double.tryParse(v?.replaceAll(',', '') ?? '') == null) ? 'Enter quantity' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _unit,
                  decoration: const InputDecoration(labelText: 'Unit', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'KG', child: Text('KG')),
                    DropdownMenuItem(value: 'TON', child: Text('TON')),
                    DropdownMenuItem(value: 'BAG', child: Text('BAG')),
                  ],
                  onChanged: (v) { if (v != null) setState(() => _unit = v); },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _syncStatus,
                  decoration: const InputDecoration(labelText: 'Sync Status', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'PENDING', child: Text('Pending')),
                    DropdownMenuItem(value: 'SYNCED', child: Text('Synced')),
                    DropdownMenuItem(value: 'ERROR', child: Text('Error')),
                  ],
                  onChanged: (v) { if (v != null) setState(() => _syncStatus = v); },
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: _pickImages,
                      icon: const Icon(Icons.add_a_photo),
                      label: const Text('Add Photos'),
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                    ),
                    if (_images.isNotEmpty) Text('${_images.length} photo(s) selected'),
                  ],
                ),
                const SizedBox(height: 12),
                if (_images.isNotEmpty)
                  SizedBox(
                    height: 120,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _images.length,
                      itemBuilder: (context, idx) {
                        final p = _images[idx];
                        return Stack(
                          children: [
                            Container(
                              width: 120,
                              margin: const EdgeInsets.only(right: 12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                image: DecorationImage(image: FileImage(File(p)), fit: BoxFit.cover),
                              ),
                            ),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: InkWell(
                                onTap: () => _removeImageAt(idx),
                                child: Container(
                                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.black54),
                                  padding: const EdgeInsets.all(6),
                                  child: const Icon(Icons.close, color: Colors.white, size: 18),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
