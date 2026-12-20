import 'package:agrotech_inspector/main.dart';
import 'package:agrotech_inspector/mvi/inspector_controller.dart';
import 'package:agrotech_inspector/mvi/inspector_intent.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('AgroCampo Inspector carga el panel de permisos y módulos offline',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const AgroTechInspectorApp());
    await tester.pump();

    expect(find.text('AgroCampo Inspector'), findsOneWidget);
    expect(find.text('Estado de permisos'), findsOneWidget);
    expect(find.text('Evidencia fotográfica'), findsOneWidget);
    expect(find.text('Nota de voz técnica'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pump();
    expect(find.text('Respaldo y Sincronización Offline-First'), findsOneWidget);
  });

  test('Persiste y recupera la observación al reiniciar el Controller', () async {
    SharedPreferences.setMockInitialValues({});
    final controller1 = InspectorController();
    await controller1.dispatch(
      ActualizarObservacionIntent('Lote 4 Tarija - sin plaga'),
    );
    controller1.dispose();

    final controller2 = InspectorController();
    await controller2.dispatch(CargarEstadoGuardadoIntent());
    expect(controller2.value.observacionCampo, 'Lote 4 Tarija - sin plaga');
    expect(controller2.value.datosPersistidos, isTrue);
    controller2.dispose();
  });
}
