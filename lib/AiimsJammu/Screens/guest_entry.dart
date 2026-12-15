import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../Widgets/guest_name.dart';
import '../../API/guest_signup.dart';
import '../../MainScreen.dart';

class GuestEntry extends StatefulWidget {
  const GuestEntry({super.key});

  @override
  State<GuestEntry> createState() => _GuestEntryState();
}

class _GuestEntryState extends State<GuestEntry> {
  final _nameController = TextEditingController();
  bool _submitted = false;
  bool _saving = false;
  String? _requestError;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    setState(() {
      _submitted = true;
      _requestError = null;
    });
    if (GuestName.error(_nameController.text) != null || _saving) return;
    setState(() => _saving = true);
    try {
      await GuestSignup.register(_nameController.text.trim());
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const MainScreen()),
          (_) => false,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _requestError = 'Could not continue. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = _nameController.text;
    final error = _submitted && name.isNotEmpty ? GuestName.error(name) : null;
    final canContinue = name.isNotEmpty && GuestName.error(name) == null && !_saving;
    const blue = Color(0xFF005A78);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 18),
              Row(
                children: [
                  Image.asset('assets/images/signinlogo.png', width: 54, height: 54),
                  const SizedBox(width: 14),
                  const Text('AIIMS JAMMU\nNAVIGATION',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.35)),
                ],
              ),
              const SizedBox(height: 38),
              const Text('Welcome', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
              const SizedBox(height: 24),
              Text('Full Name',
                  style: TextStyle(fontSize: 13, color: error == null ? const Color(0xFF5F6368) : Colors.red)),
              const SizedBox(height: 6),
              TextField(
                controller: _nameController,
                autofocus: false,
                maxLength: 30,
                inputFormatters: [LengthLimitingTextInputFormatter(30)],
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {
                  _submitted = _nameController.text.isNotEmpty;
                  _requestError = null;
                }),
                decoration: InputDecoration(
                  hintText: 'Enter your full name',
                  counterText: '',
                  suffixIcon: name.isEmpty ? null : IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: () => setState(_nameController.clear),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: error == null ? blue : Colors.red, width: 2)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: error == null ? Colors.black87 : Colors.red)),
                ),
              ),
              const SizedBox(height: 7),
              Row(
                children: [
                  if (error != null) ...[
                    const Icon(Icons.error_outline, color: Colors.red, size: 16),
                    const SizedBox(width: 5),
                  ],
                  Expanded(child: Text(error ?? 'Use 2–30 characters (letters and spaces only).',
                      style: TextStyle(fontSize: 12, color: error == null ? const Color(0xFF5F6368) : Colors.red))),
                  Text('${name.length}/30', style: const TextStyle(fontSize: 12, color: Color(0xFF5F6368))),
                ],
              ),
              if (_requestError != null) ...[
                const SizedBox(height: 8),
                Text(_requestError!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 28),
              SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: canContinue ? _continue : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: blue,
                    disabledBackgroundColor: const Color(0xFFE0E2E4),
                    disabledForegroundColor: const Color(0xFF60656A),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  child: _saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Continue as Guest'),
                ),
              ),
              const Spacer(),
              const Padding(
                padding: EdgeInsets.only(bottom: 18),
                child: Text('Developed by Iwayplus', textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF60656A), fontSize: 14)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
