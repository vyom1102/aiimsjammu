import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

import '../../config.dart';
import 'FavouriteRGCIScreen.dart';
import 'Help&SupportScreen.dart';
import 'SettingScreenRgci.dart';
import 'guest_profile.dart';

class GuestAccount extends StatefulWidget {
  const GuestAccount({super.key});

  @override
  State<GuestAccount> createState() => _GuestAccountState();
}

class _GuestAccountState extends State<GuestAccount> {
  @override
  Widget build(BuildContext context) {
    final name = Hive.box('user').get('name')?.toString() ??
        Hive.box('UserInformation').get('name')?.toString() ?? 'Guest';
    final photo = Hive.box('user').get('photo')?.toString();
    const blue = Color(0xFF005A78);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 24, 20, 18),
              child: Text('Account', style: TextStyle(fontSize: 25, fontWeight: FontWeight.bold)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () async {
                  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GuestProfile()));
                  if (mounted) setState(() {});
                },
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F9FC),
                    border: Border.all(color: const Color(0xFFC5CBD0)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(radius: 27, backgroundColor: const Color(0xFFD8DEE2),
                        child: CircleAvatar(radius: 22, backgroundColor: const Color(0xFF19799B),
                          backgroundImage: photo == null || photo.isEmpty ? null :
                            NetworkImage('${AppConfig.baseUrl}/uploads/$photo'),
                          child: photo == null || photo.isEmpty ?
                            const Icon(Icons.person, color: Colors.white, size: 27) : null)),
                      const SizedBox(width: 18),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        const Text('Guest Profile', style: TextStyle(color: Color(0xFF60656A))),
                      ])),
                      const Icon(Icons.chevron_right, color: blue),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            _item(Icons.favorite_border, 'Favourite', () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => FavouriteRGCIScreen()))),
            _item(Icons.settings_outlined, 'Settings', () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => SettingScreen()))),
            _item(Icons.help_outline, 'Help and Support', () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => HelpSupportScreen()))),
          ],
        ),
      ),
    );
  }

  Widget _item(IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        leading: Icon(icon, color: const Color(0xFF005A78)),
        title: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
