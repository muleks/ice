import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:farm_gate_app/models/product.dart';
import 'package:farm_gate_app/repositories/product_repository.dart';

class ProductAddScreen extends StatefulWidget {
  const ProductAddScreen({super.key});

  @override
  State<ProductAddScreen> createState() => _ProductAddScreenState();
}

class _ProductAddScreenState extends State<ProductAddScreen> {
  final _formKey = GlobalKey<FormState>();
  final _cropController = TextEditingController();
  final _quantityController = TextEditingController();
  final _picker = ImagePicker();
  final _repo = ProductRepository();
  String _unit = 'KG';
  final List<String> _images = [];
  bool _isSaving = false;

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

  Future<void> _saveProduct() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final farmerId = 1; // TODO: replace with current farmer ID from provider/or auth
    final quantity = double.tryParse(_quantityController.text.replaceAll(',', '')) ?? 0.0;

    final product = Product(
      farmerId: farmerId,
      cropName: _cropController.text.trim(),
      quantity: quantity,
      unit: _unit,
      photosLocalPaths: List<String>.from(_images),
      createdAt: DateTime.now(),
    );

    try {
      await _repo.insertProduct(product);
      if (!mounted) return;
      nav.pop(true);
      messenger.showSnackBar(const SnackBar(content: Text('Product added'), backgroundColor: Colors.green));
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(SnackBar(content: Text('Failed to add product: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Product'),
        backgroundColor: Colors.green.shade700,
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveProduct,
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
                  validator: (value) => value == null || value.trim().isEmpty ? 'Enter product name' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _quantityController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Quantity', border: OutlineInputBorder()),
                  validator: (value) => double.tryParse(value?.replaceAll(',', '') ?? '') == null ? 'Enter quantity' : null,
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
                  onChanged: (value) {
                    if (value != null) setState(() => _unit = value);
                  },
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _pickImages,
                  icon: const Icon(Icons.add_a_photo),
                  label: const Text('Add Photos'),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                ),
                const SizedBox(height: 12),
                if (_images.isNotEmpty)
                  SizedBox(
                    height: 120,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _images.length,
                      itemBuilder: (context, index) {
                        final path = _images[index];
                        return Stack(
                          children: [
                            Container(
                              width: 120,
                              margin: const EdgeInsets.only(right: 12),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                image: DecorationImage(image: FileImage(File(path)), fit: BoxFit.cover),
                              ),
                            ),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: InkWell(
                                onTap: () => _removeImageAt(index),
                                child: Container(
                                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.black54),
                                  padding: const EdgeInsets.all(6),
                                  child: const Icon(Icons.close, size: 18, color: Colors.white),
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
