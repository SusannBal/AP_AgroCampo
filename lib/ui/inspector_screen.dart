import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../mvi/inspector_controller.dart';
import '../mvi/inspector_intent.dart';
import '../mvi/inspector_state.dart';

/// View pasiva del patrón MVI: solo renderiza en función de [InspectorState]
/// y despacha [InspectorIntent]s al [InspectorController]. No contiene lógica
/// de negocio ni llama directamente a ningún plugin nativo.
class InspectorScreen extends StatefulWidget {
  const InspectorScreen({super.key, required this.controller});

  final InspectorController controller;

  @override
  State<InspectorScreen> createState() => _InspectorScreenState();
}

class _InspectorScreenState extends State<InspectorScreen> {
  @override
  void initState() {
    super.initState();
    widget.controller.dispatch(CargarEstadoGuardadoIntent());
    widget.controller.dispatch(VerificarYSolicitarPermisosIntent());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('AgroCampo Inspector'),
        actions: [
          IconButton(
            key: const Key('btn_limpiar_reporte'),
            tooltip: 'Nuevo reporte',
            onPressed: () => widget.controller.dispatch(LimpiarReporteIntent()),
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: ValueListenableBuilder<InspectorState>(
        valueListenable: widget.controller,
        builder: (context, state, _) {
          return SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (state.mensajeError != null)
                  _BannerError(mensaje: state.mensajeError!),
                if (state.mensajeEstadoRed != null)
                  _BannerEstadoRed(mensaje: state.mensajeEstadoRed!),
                _PanelPermisos(state: state, controller: widget.controller),
                const SizedBox(height: 16),
                _TarjetaContexto(state: state, controller: widget.controller),
                const SizedBox(height: 16),
                _ModuloCamara(state: state, controller: widget.controller),
                const SizedBox(height: 16),
                _ModuloMicrofono(state: state, controller: widget.controller),
                const SizedBox(height: 16),
                _PanelOfflineSync(state: state, controller: widget.controller),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BannerError extends StatelessWidget {
  const _BannerError({required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        border: Border.all(color: Colors.red),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.red),
          const SizedBox(width: 8),
          Expanded(
            child: Text(mensaje, style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

class _BannerEstadoRed extends StatelessWidget {
  const _BannerEstadoRed({required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        border: Border.all(color: Colors.amber.shade700),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off, color: Colors.amber.shade800),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              mensaje,
              style: TextStyle(color: Colors.amber.shade900),
            ),
          ),
        ],
      ),
    );
  }
}

class _PanelPermisos extends StatelessWidget {
  const _PanelPermisos({required this.state, required this.controller});

  final InspectorState state;
  final InspectorController controller;

  Color _colorPorEstado(EstadoPermiso estado) {
    switch (estado) {
      case EstadoPermiso.concedido:
        return Colors.green;
      case EstadoPermiso.denegado:
        return Colors.orange;
      case EstadoPermiso.denegadoPermanente:
        return Colors.red;
      case EstadoPermiso.desconocido:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Estado de permisos',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _ChipPermiso(
                  icono: Icons.camera_alt,
                  etiqueta: 'Cámara',
                  color: _colorPorEstado(state.permisoCamara),
                ),
                const SizedBox(width: 12),
                _ChipPermiso(
                  icono: Icons.mic,
                  etiqueta: 'Micrófono',
                  color: _colorPorEstado(state.permisoMicrofono),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (state.requiereAjustesDelSistema)
              FilledButton.icon(
                key: const Key('btn_ir_a_ajustes'),
                onPressed: () => controller.dispatch(AbrirAjustesSistemaIntent()),
                icon: const Icon(Icons.settings),
                label: const Text('Ir a Ajustes del Teléfono'),
              )
            else
              OutlinedButton.icon(
                key: const Key('btn_solicitar_permisos'),
                onPressed: () =>
                    controller.dispatch(VerificarYSolicitarPermisosIntent()),
                icon: const Icon(Icons.verified_user),
                label: const Text('Solicitar Permisos'),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChipPermiso extends StatelessWidget {
  const _ChipPermiso({
    required this.icono,
    required this.etiqueta,
    required this.color,
  });

  final IconData icono;
  final String etiqueta;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icono, color: color, size: 18),
      label: Text(etiqueta),
      backgroundColor: color.withValues(alpha: 0.12),
    );
  }
}

class _TarjetaContexto extends StatefulWidget {
  const _TarjetaContexto({required this.state, required this.controller});

  final InspectorState state;
  final InspectorController controller;

  @override
  State<_TarjetaContexto> createState() => _TarjetaContextoState();
}

class _TarjetaContextoState extends State<_TarjetaContexto> {
  late final TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    _textController =
        TextEditingController(text: widget.state.observacionCampo);
  }

  @override
  void didUpdateWidget(covariant _TarjetaContexto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state.observacionCampo != _textController.text) {
      _textController.value = TextEditingValue(
        text: widget.state.observacionCampo,
        selection: TextSelection.collapsed(
          offset: widget.state.observacionCampo.length,
        ),
      );
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Contexto AgroTech',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                if (widget.state.datosPersistidos)
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.save_alt, size: 16, color: Colors.green),
                      SizedBox(width: 4),
                      Text(
                        'Guardado local',
                        style: TextStyle(fontSize: 12, color: Colors.green),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('campo_observacion'),
              controller: _textController,
              maxLines: 2,
              decoration: const InputDecoration(
                hintText:
                    'Ej. Lote 4, Cultivo/Lote en Tarija — Plaga, Helada o Cosecha',
                border: OutlineInputBorder(),
              ),
              onChanged: (texto) =>
                  widget.controller.dispatch(ActualizarObservacionIntent(texto)),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModuloCamara extends StatelessWidget {
  const _ModuloCamara({required this.state, required this.controller});

  final InspectorState state;
  final InspectorController controller;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Evidencia fotográfica',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (state.rutaFoto != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.file(
                  File(state.rutaFoto!),
                  height: 200,
                  fit: BoxFit.cover,
                ),
              ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              key: const Key('btn_tomar_foto'),
              onPressed: () => controller.dispatch(CapturarFotoCampoIntent()),
              icon: const Icon(Icons.camera_alt),
              label: const Text('Tomar Foto de Evidencia'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModuloMicrofono extends StatelessWidget {
  const _ModuloMicrofono({required this.state, required this.controller});

  final InspectorState state;
  final InspectorController controller;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nota de voz técnica',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (state.grabandoAudio)
              const Row(
                children: [
                  Icon(Icons.fiber_manual_record, color: Colors.red),
                  SizedBox(width: 6),
                  Text('Grabando...'),
                ],
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ElevatedButton.icon(
                  key: Key(
                    state.grabandoAudio
                        ? 'btn_detener_grabacion'
                        : 'btn_grabar_nota',
                  ),
                  onPressed: () => controller.dispatch(
                    state.grabandoAudio
                        ? DetenerGrabacionVozIntent()
                        : IniciarGrabacionVozIntent(),
                  ),
                  icon: Icon(state.grabandoAudio ? Icons.stop : Icons.mic),
                  label: Text(
                    state.grabandoAudio
                        ? 'Detener Grabación'
                        : 'Grabar Nota de Voz',
                  ),
                ),
                if (state.rutaAudio != null && !state.grabandoAudio)
                  OutlinedButton.icon(
                    key: const Key('btn_reproducir_nota'),
                    onPressed: state.reproduciendoAudio
                        ? null
                        : () => controller.dispatch(ReproducirAudioIntent()),
                    icon: Icon(
                      state.reproduciendoAudio
                          ? Icons.volume_up
                          : Icons.play_arrow,
                    ),
                    label: Text(
                      state.reproduciendoAudio
                          ? 'Reproduciendo...'
                          : 'Reproducir Nota',
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PanelOfflineSync extends StatelessWidget {
  const _PanelOfflineSync({required this.state, required this.controller});

  final InspectorState state;
  final InspectorController controller;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Respaldo y Sincronización Offline-First',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('btn_sincronizar_red'),
                  onPressed: state.verificandoRed
                      ? null
                      : () => controller.dispatch(SincronizarReporteIntent()),
                  icon: const Icon(Icons.sync),
                  label: Text(
                    state.verificandoRed
                        ? 'Verificando red...'
                        : 'Sincronizar Reporte',
                  ),
                ),
                TextButton.icon(
                  key: const Key('btn_nuevo_reporte'),
                  onPressed: () => controller.dispatch(LimpiarReporteIntent()),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Limpiar Reporte'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
