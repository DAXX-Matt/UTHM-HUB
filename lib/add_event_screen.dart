import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'app_theme.dart';
import 'firestore_service.dart';

class AddEventScreen extends StatefulWidget {
  const AddEventScreen({super.key});
  @override
  State<AddEventScreen> createState() => _AddEventScreenState();
}

class _AddEventScreenState extends State<AddEventScreen> {
  final _store = FirestoreService();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _location = TextEditingController();
  DateTime? _date;
  File? _image;
  bool _loading = false;
  bool _picking = false;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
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

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date ?? now),
    );
    if (!mounted) return;
    setState(() {
      _date = DateTime(day.year, day.month, day.day, time?.hour ?? 0,
          time?.minute ?? 0);
    });
  }

  Future<void> _submit() async {
    if (_title.text.trim().isEmpty ||
        _location.text.trim().isEmpty ||
        _date == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please add a title, location and date')));
      return;
    }
    setState(() => _loading = true);
    try {
      String imageUrl = '';
      if (_image != null) {
        final uid = FirebaseAuth.instance.currentUser!.uid;
        imageUrl = await _store.uploadImage(_image!,
            'events/${uid}_${DateTime.now().millisecondsSinceEpoch}.jpg');
      }
      await _store.addEvent(
        title: _title.text.trim(),
        description: _desc.text.trim(),
        location: _location.text.trim(),
        date: _date!,
        imageUrl: imageUrl,
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Event posted!')));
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
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('Create Event')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: _pickImage,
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
                              color: AppColors.accent),
                          const SizedBox(height: 8),
                          Text(_picking ? 'Opening...' : 'Add a poster (optional)',
                              style: const TextStyle(color: AppColors.grey)),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
                controller: _title,
                decoration: const InputDecoration(
                    labelText: 'Event title *', filled: true)),
            const SizedBox(height: 12),
            TextField(
                controller: _location,
                decoration: const InputDecoration(
                    labelText: 'Location / venue *', filled: true)),
            const SizedBox(height: 12),
            // ---------- date ----------
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Iconsax.calendar, color: AppColors.accent),
                    const SizedBox(width: 12),
                    Text(
                      _date == null
                          ? 'Pick date & time *'
                          : DateFormat('EEE, d MMM yyyy · h:mm a')
                              .format(_date!),
                      style: TextStyle(
                          fontSize: 14,
                          color: _date == null
                              ? AppColors.grey
                              : AppColors.text),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
                controller: _desc,
                maxLines: 4,
                decoration: const InputDecoration(
                    labelText: 'Details', filled: true)),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _loading ? null : _submit,
                child: _loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text('Post Event',
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
