/// Intents del patrón MVI: modelan cada acción posible del técnico
/// agroindustrial sobre la pantalla AgroCampo Inspector.
sealed class InspectorIntent {}

/// Verifica el estado actual de los permisos y los solicita si hace falta.
class VerificarYSolicitarPermisosIntent extends InspectorIntent {}

/// Abre los Ajustes del sistema cuando un permiso fue denegado permanentemente.
class AbrirAjustesSistemaIntent extends InspectorIntent {}

/// Toma una fotografía real de evidencia con la cámara del dispositivo.
class CapturarFotoCampoIntent extends InspectorIntent {}

/// Inicia la grabación de la nota de voz técnica.
class IniciarGrabacionVozIntent extends InspectorIntent {}

/// Detiene la grabación de la nota de voz técnica.
class DetenerGrabacionVozIntent extends InspectorIntent {}

/// Reproduce la nota de voz ya grabada para verificarla.
class ReproducirAudioIntent extends InspectorIntent {}

/// Actualiza el texto breve de contexto del hallazgo de campo.
class ActualizarObservacionIntent extends InspectorIntent {
  final String texto;
  ActualizarObservacionIntent(this.texto);
}

/// Limpia el reporte actual (foto, audio y observación) para iniciar uno nuevo.
class LimpiarReporteIntent extends InspectorIntent {}

/// Carga los datos guardados localmente en SharedPreferences al iniciar la app.
class CargarEstadoGuardadoIntent extends InspectorIntent {}

/// Intenta sincronizar el reporte y controla de forma segura la falta de red.
class SincronizarReporteIntent extends InspectorIntent {}
