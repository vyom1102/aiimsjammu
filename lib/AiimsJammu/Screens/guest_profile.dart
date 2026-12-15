import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../../API/RefreshTokenAPI.dart';
import '../../config.dart';
import '../Widgets/guest_name.dart';

class GuestProfile extends StatefulWidget {
  const GuestProfile({super.key});

  @override
  State<GuestProfile> createState() => _GuestProfileState();
}

class _GuestProfileState extends State<GuestProfile> {
  final _nameController = TextEditingController();
  late String _savedName;
  String? _photo;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = Hive.box('user');
    _savedName = user.get('name')?.toString() ??
        Hive.box('UserInformation').get('name')?.toString() ?? '';
    _nameController.text = _savedName;
    _photo = user.get('photo')?.toString();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<http.Response> _withToken(Future<http.Response> Function(String) request) async {
    final box = Hive.box('SignInDatabase');
    var response = await request(box.get('accessToken')?.toString() ?? '');
    if (response.statusCode == 403) {
      final token = await RefreshTokenAPI.refresh();
      response = await request(token);
    }
    return response;
  }

  Future<void> _loadProfile() async {
    try {
      final id = Hive.box('SignInDatabase').get('userId')?.toString();
      if (id == null) return;
      final response = await _withToken((token) => http.post(
        Uri.parse('${AppConfig.baseUrl}/secured/user/get'),
        headers: {'Content-Type': 'application/json', 'x-access-token': token},
        body: json.encode({'userId': id}),
      ));
      if (response.statusCode != 200 || !mounted) return;
      final data = json.decode(response.body) as Map<String, dynamic>;
      final name = data['name']?.toString();
      setState(() {
        if (name != null && name.isNotEmpty) {
          _savedName = name;
          _nameController.text = name;
          Hive.box('user').put('name', name);
        }
        _photo = data['photo']?.toString();
        Hive.box('user').put('photo', _photo);
      });
    } catch (_) {
      // The locally saved name remains usable when the profile request fails.
    }
  }

  Future<void> _save({String? photo}) async {
    final name = _nameController.text.trim();
    if (GuestName.error(name) != null || _saving) return;
    setState(() => _saving = true);
    try {
      final id = Hive.box('SignInDatabase').get('userId')?.toString();
      if (id == null) throw StateError('Missing user ID');
      final response = await _withToken((token) => http.put(
        Uri.parse('${AppConfig.baseUrl}/secured/user/update/$id'),
        headers: {'Content-Type': 'application/json', 'x-access-token': token},
        body: json.encode({'name': name, if ((photo ?? _photo) != null) 'photo': photo ?? _photo}),
      ));
      if (response.statusCode != 200) throw Exception('Profile update failed');
      await Hive.box('user').put('name', name);
      if (photo != null) await Hive.box('user').put('photo', photo);
      if (!mounted) return;
      setState(() {
        _savedName = name;
        if (photo != null) _photo = photo;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update profile. Please try again.')));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickPhoto() async {
    final image = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (image == null) return;
    try {
      final response = await _withToken((token) async {
        final request = http.MultipartRequest('POST', Uri.parse('${AppConfig.baseUrl}/secured/upload'))
          ..headers['x-access-token'] = token
          ..files.add(await http.MultipartFile.fromPath('image', image.path));
        return http.Response.fromStream(await request.send());
      });
      if (response.statusCode != 200) throw Exception('Upload failed');
      final data = json.decode(response.body) as Map<String, dynamic>;
      final filename = data['filename']?.toString();
      if (data['status'] != true || filename == null) throw Exception('Upload failed');
      await _save(photo: filename);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not upload photo. Please try again.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = _nameController.text;
    final error = name.isEmpty ? null : GuestName.error(name);
    final changed = name.trim() != _savedName;
    final canSave = changed && error == null && !_saving;
    const blue = Color(0xFF005A78);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, centerTitle: true,
        title: const Text('My Profile', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
      body: SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 42, 24, 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: SizedBox(width: 150, height: 150, child: Stack(children: [
            CircleAvatar(radius: 75, backgroundColor: const Color(0xFFD8DEE2),
              child: CircleAvatar(radius: 65, backgroundColor: const Color(0xFF19799B),
                backgroundImage: _photo == null || _photo!.isEmpty ? null :
                  NetworkImage('${AppConfig.baseUrl}/uploads/$_photo'),
                child: _photo == null || _photo!.isEmpty ?
                  const Icon(Icons.person, color: Colors.white, size: 55) : null)),
            Positioned(right: 0, bottom: 4, child: CircleAvatar(backgroundColor: const Color(0xFF15191C),
              child: IconButton(onPressed: _pickPhoto,
                icon: const Icon(Icons.camera_alt, color: Colors.white, size: 20)))),
          ]))),
          const SizedBox(height: 34),
          Text('Name', style: TextStyle(fontSize: 13, color: error == null ? const Color(0xFF60656A) : Colors.red)),
          const SizedBox(height: 6),
          TextField(
            controller: _nameController,
            maxLength: 30,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(counterText: '',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: blue, width: 2))),
          ),
          const SizedBox(height: 7),
          Text(error ?? 'Use 2–30 characters (letters and spaces only).',
            style: TextStyle(fontSize: 13, color: error == null ? const Color(0xFF60656A) : Colors.red)),
          const Spacer(),
          SizedBox(height: 48, child: FilledButton(
            onPressed: canSave ? _save : null,
            style: FilledButton.styleFrom(backgroundColor: blue,
              disabledBackgroundColor: const Color(0xFFE0E2E4),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
            child: _saving ? const CircularProgressIndicator() : const Text('Save'),
          )),
        ]),
      )),
    );
  }
}
