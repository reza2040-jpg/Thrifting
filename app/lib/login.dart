import 'package:flutter/material.dart';
import 'api.dart';
import 'data.dart';

/// Layar Masuk / Daftar. Dibuka hanya saat dibutuhkan (membeli, menjual, melihat akun)
/// dan menutup sendiri dengan hasil true kalau berhasil.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginState();
}

class _LoginState extends State<LoginScreen> {
  final name = TextEditingController();
  final city = TextEditingController();
  final email = TextEditingController();
  final pass = TextEditingController();
  bool register = false, busy = false;
  String? error;

  Future<void> _submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (register) {
        await Store.i.register(name.text.trim(), email.text.trim(), pass.text, city.text.trim());
      } else {
        await Store.i.login(email.text.trim(), pass.text);
      }
      if (mounted) Navigator.of(context).pop(true);
      return;
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('THRIFTLY',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 1.5, color: kGreen)),
            const SizedBox(height: 4),
            Text(register ? 'Buat akun baru' : 'Masuk ke akunmu',
                textAlign: TextAlign.center, style: const TextStyle(color: kMuted)),
            const SizedBox(height: 24),
            if (register) ...[
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama lengkap', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: city, decoration: const InputDecoration(labelText: 'Kota (opsional)', border: OutlineInputBorder())),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pass,
              obscureText: true,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(labelText: 'Kata sandi (min. 6 karakter)', border: OutlineInputBorder()),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(error!, style: const TextStyle(color: Colors.red)),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: busy ? null : _submit,
              child: busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(register ? 'Daftar' : 'Masuk'),
            ),
            TextButton(
              onPressed: () => setState(() {
                register = !register;
                error = null;
              }),
              child: Text(register ? 'Sudah punya akun? Masuk' : 'Belum punya akun? Daftar'),
            ),
          ]),
        ),
      ),
    ),
  );
}
