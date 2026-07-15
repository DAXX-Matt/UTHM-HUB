import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';
import 'firestore_service.dart';

class AddLostFoundScreen extends StatefulWidget {
  const AddLostFoundScreen({super.key});
  @override
  State<AddLostFoundScreen> createState() => _AddLostFoundScreenState();
}

class _AddLostFoundScreenState extends State<AddLostFoundScreen> {
  final _store = FirestoreService();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _location = TextEditingController();
  String _type = 'lost';
  File? _image;
  bool _loading = false;
  bool _picking = false;

  static const _lostColor = Color(0xFFEF5350);
  static const _foundColor = Color(0xFF26A69A);

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final x = await ImagePicker().pickImage(
          source: ImageSource.gallery, imageQuality: 70, maxWidth: 1000);
      if (x != null) setState(() => _image = File(x.path));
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
    if (_title.text.trim().isEmpty || _location.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please fill in the item name and location')));
      return;
    }
    setState(() => _loading = true);
    try {
      String imageUrl = '';
      if (_image != null) {
        final uid = FirebaseAuth.instance.currentUser!.uid;
        imageUrl = await _store.uploadImage(_image!,
            'lost_found/${uid}_${DateTime.now().millisecondsSinceEpoch}.jpg');
      }
      await _store.addLostFound(
        type: _type,
        title: _title.text.trim(),
        description: _desc.text.trim(),
        location: _location.text.trim(),
        imageUrl: imageUrl,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Posted to Lost & Found!')));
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
    final accent = _type == 'lost' ? _lostColor : _foundColor;
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('Report Lost / Found')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ---------- type toggle ----------
            Row(
              children: [
                _typeChip('lost', 'I Lost Something', Icons.search_off_rounded,
                    _lostColor),
                const SizedBox(width: 12),
                _typeChip('found', 'I Found Something',
                    Icons.inventory_2_outlined, _foundColor),
              ],
            ),
            const SizedBox(height: 18),
            // ---------- image ----------
            GestureDetector(
              onTap: _pick,
              child: Container(
                height: 170,
                width: double.infinity,
                decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(14)),
                child: _image != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.file(_image!,
                            fit: BoxFit.cover, width: double.infinity))
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                              _picking
                                  ? Icons.hourglass_empty
                                  : Iconsax.gallery_add,
                              size: 38,
                              color: accent),
                          const SizedBox(height: 8),
                          Text(_picking ? 'Opening...' : 'Add a photo (optional)',
                              style: const TextStyle(color: AppColors.grey)),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
                controller: _title,
                decoration: const InputDecoration(
                    labelText: 'Item name *', filled: true)),
            const SizedBox(height: 12),
            TextField(
                controller: _location,
                decoration: const InputDecoration(
                    labelText: 'Location (e.g. Library, FSKTM) *',
                    filled: true)),
            const SizedBox(height: 12),
            TextField(
                controller: _desc,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: 'Description (color, brand, details)',
                    filled: true)),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: accent),
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        _type == 'lost'
                            ? 'Post Lost Item'
                            : 'Post Found Item',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _typeChip(String value, String label, IconData icon, Color color) {
    final selected = _type == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _type = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: 0.12) : Colors.white,
            border: Border.all(
                color: selected ? color : AppColors.border,
                width: selected ? 2 : 1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(height: 8),
              Text(label,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? color : AppColors.text)),
            ],
          ),
        ),
      ),
    );
  }
}
