import 'package:flutter/material.dart';

void main() => runApp(const MixJuiceApp());

class MixJuiceApp extends StatelessWidget {
  const MixJuiceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'MixJuice',
      debugShowCheckedModeBanner: false,
      home: _Preview(),
    );
  }
}

class _Preview extends StatefulWidget {
  const _Preview();

  @override
  State<_Preview> createState() => _PreviewState();
}

class _PreviewState extends State<_Preview> {
  int count = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xff172036),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'MixJuice',
                  style: TextStyle(color: Colors.white, fontSize: 28),
                ),
                const SizedBox(height: 32),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xffffd166),
                    foregroundColor: const Color(0xff182035),
                    minimumSize: const Size(176, 64),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => setState(() => count++),
                  child: const Text('決定', style: TextStyle(fontSize: 20)),
                ),
                const SizedBox(height: 16),
                Text('決定 ${count}回', style: const TextStyle(color: Colors.white)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
