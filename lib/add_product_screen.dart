import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:iconsax/iconsax.dart';
import 'firestore_service.dart';

class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key});
  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _store = FirestoreService();
  final _title = TextEditingController();
  final _price = TextEditingController();
  final _desc = TextEditingController();
  String? _category;
  final List<File> _images = [];
  static const _maxImages = 5;
  bool _loading = false;
  bool _picking = false;
  final _categories = [
    'Books',
    'Electronics',
    'Clothes',
    'Stationery',
    'Others'
  ];

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final picked = await ImagePicker().pickMultiImage(
        imageQuality: 70,
        maxWidth: 1000,
      );
      if (picked.isNotEmpty) {
        setState(() {
          for (final x in picked) {
            if (_images.length < _maxImages) _images.add(File(x.path));
          }
        });
        if (picked.length + _images.length > _maxImages && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('You can add up to $_maxImages photos')));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Cannot pick image: $e')));
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _submit() async {
    if (_title.text.isEmpty || _price.text.isEmpty || _category == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please fill in all required fields')));
      return;
    }
    setState(() => _loading = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      final List<String> urls = [];
      for (var i = 0; i < _images.length; i++) {
        final url = await _store.uploadImage(_images[i],
            'products/${uid}_${DateTime.now().millisecondsSinceEpoch}_$i.jpg');
        urls.add(url);
      }
      await _store.addProduct(_title.text, _price.text, _category!, _desc.text,
          imageUrl: urls.isNotEmpty ? urls.first : '', imageUrls: urls);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Product posted!')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sell an Item')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            SizedBox(
              height: 110,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  // add button
                  GestureDetector(
                    onTap: _images.length >= _maxImages ? null : _pick,
                    child: Container(
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(14)),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                              _picking
                                  ? Icons.hourglass_empty
                                  : Iconsax.gallery_add,
                              size: 32,
                              color: Colors.grey),
                          const SizedBox(height: 6),
                          Text(
                              _picking
                                  ? 'Opening...'
                                  : 'Add photos\n${_images.length}/$_maxImages',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: Colors.grey, fontSize: 11)),
                        ],
                      ),
                    ),
                  ),
                  // thumbnails with remove buttons
                  for (var i = 0; i < _images.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.file(_images[i],
                                width: 110, height: 110, fit: BoxFit.cover),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () => setState(() => _images.removeAt(i)),
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle),
                                child: const Icon(Icons.close,
                                    size: 16, color: Colors.white),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Item Name')),
            const SizedBox(height: 12),
            TextField(
                controller: _price,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Price (RM)')),
            const SizedBox(height: 12),
            TextField(
                controller: _desc,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description')),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: _categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _category = v),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Post to Marketplace'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
