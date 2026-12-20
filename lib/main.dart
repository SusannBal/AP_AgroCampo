import 'package:material_ui/material_ui.dart';

import 'mvi/inspector_controller.dart';
import 'ui/inspector_screen.dart';

void main() {
  runApp(const AgroTechInspectorApp());
}

class AgroTechInspectorApp extends StatefulWidget {
  const AgroTechInspectorApp({super.key});

  @override
  State<AgroTechInspectorApp> createState() => _AgroTechInspectorAppState();
}

class _AgroTechInspectorAppState extends State<AgroTechInspectorApp> {
  final InspectorController _controller = InspectorController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AgroCampo Inspector',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2E7D32)),
      ),
      home: InspectorScreen(controller: _controller),
    );
  }
}
