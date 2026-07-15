import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'app_user.dart';
import 'firestore_service.dart';
import 'app_theme.dart';

class EditProfileScreen extends StatefulWidget {
  final AppUser user;
  const EditProfileScreen({super.key, required this.user});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _store = FirestoreService();
  late final _name = TextEditingController(text: widget.user.name);
  late final _faculty = TextEditingController(text: widget.user.faculty);
  late final _year = TextEditingController(text: widget.user.yearOfStudy);
  late final _bio = TextEditingController(text: widget.user.bio);

  File? _picked;
  bool _saving = false;
  bool _picking = false;

  @override
  void dispose() {
    _name.dispose();
    _faculty.dispose();
    _year.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
        maxWidth: 1000,
      );
      if (x != null) setState(() => _picked = File(x.path));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Cannot pick image: $e')));
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  ImageProvider? _avatar() {
    if (_picked != null) return FileImage(_picked!);
    if (widget.user.profilePictureUrl.isNotEmpty) {
      return NetworkImage(widget.user.profilePictureUrl);
    }
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      String photoUrl = widget.user.profilePictureUrl;
      if (_picked != null) {
        photoUrl = await _store.uploadImage(_picked!, 'avatars/$uid.jpg');
      }
      await _store.updateProfile(uid, {
        'name': _name.text.trim(),
        'faculty': _faculty.text.trim(),
        'yearOfStudy': _year.text.trim(),
        'bio': _bio.text.trim(),
        'profilePictureUrl': photoUrl,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile saved successfully.')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to save: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? v, String field) {
    if ((v ?? '').trim().isEmpty) return '$field is required';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              GestureDetector(
                onTap: _pick,
                child: CircleAvatar(
                  radius: 56,
                  backgroundColor: AppColors.fieldFill,
                  backgroundImage: _avatar(),
                  child: _avatar() == null
                      ? const Icon(Icons.camera_alt,
                          size: 34, color: AppColors.grey)
                      : null,
                ),
              ),
              TextButton(
                onPressed: _pick,
                child: Text(_picking ? 'Opening...' : 'Change Photo'),
              ),
              const SizedBox(height: 12),
              _field('Name *', _name, validator: (v) => _required(v, 'Name')),
              _field('Faculty *', _faculty,
                  validator: (v) => _required(v, 'Faculty')),
              _field('Year of Study *', _year,
                  validator: (v) => _required(v, 'Year of Study')),
              _field('Bio (ABOUT ME)', _bio, lines: 3),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Text('Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(String label, TextEditingController c,
          {int lines = 1, String? Function(String?)? validator}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
          controller: c,
          maxLines: lines,
          validator: validator,
          decoration: InputDecoration(labelText: label),
        ),
      );
}
