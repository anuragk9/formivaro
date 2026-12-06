import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const FormivaroApp());
class FormivaroApp extends StatelessWidget {
  const FormivaroApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Formivaro', themeMode: ThemeMode.system,
    theme: ThemeData(colorSchemeSeed: const Color(0xff12806b), brightness: Brightness.light),
    darkTheme: ThemeData(colorSchemeSeed: const Color(0xff12806b), brightness: Brightness.dark),
    home: const FoundationScreen(),
  );
}
class FoundationScreen extends StatefulWidget {
  const FoundationScreen({super.key});
  @override State<FoundationScreen> createState() => _FoundationScreenState();
}
class _FoundationScreenState extends State<FoundationScreen> {
  String status = 'Not checked';
  bool busy = false;
  Future<void> check() async {
    setState(() { busy = true; status = 'Checking…'; });
    try {
      const base = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://127.0.0.1:8080');
      final response = await http.get(Uri.parse('$base/api/v1/status')).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) throw Exception('HTTP failure');
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (mounted) setState(() => status = '${data['status']} · Database ${data['database']}');
    } catch (_) {
      if (mounted) setState(() => status = 'Unavailable — check the local backend.');
    } finally { if (mounted) setState(() => busy = false); }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Formivaro')),
    body: SafeArea(child: Padding(padding: const EdgeInsets.all(24), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Train smarter. Live stronger.', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 16), const Text('Development foundation · No personal data collected.'),
        const SizedBox(height: 24), Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Backend connection'), const SizedBox(height: 8), Text(status), const SizedBox(height: 12), FilledButton(onPressed: busy ? null : check, child: const Text('Check connection'))],
        ))),
      ],
    ))),
  );
}
