/// Estados posibles de un permiso nativo de Android (cámara o micrófono).
enum EstadoPermiso { desconocido, concedido, denegado, denegadoPermanente }

/// Model del patrón MVI: única clase de estado inmutable de la pantalla
/// AgroCampo Inspector. Toda la View se reconstruye en función de esta clase.
class InspectorState {
  final EstadoPermiso permisoCamara;
  final EstadoPermiso permisoMicrofono;
  final bool grabandoAudio;
  final bool reproduciendoAudio;
  final String? rutaFoto;
  final String? rutaAudio;
  final String observacionCampo;
  final bool datosPersistidos;
  final bool verificandoRed;
  final String? mensajeEstadoRed;
  final String? mensajeError;

  const InspectorState({
    this.permisoCamara = EstadoPermiso.desconocido,
    this.permisoMicrofono = EstadoPermiso.desconocido,
    this.grabandoAudio = false,
    this.reproduciendoAudio = false,
    this.rutaFoto,
    this.rutaAudio,
    this.observacionCampo = '',
    this.datosPersistidos = false,
    this.verificandoRed = false,
    this.mensajeEstadoRed,
    this.mensajeError,
  });

  /// Indica si alguno de los dos permisos fue denegado permanentemente,
  /// condición que habilita el botón "Ir a Ajustes del Teléfono" en la View.
  bool get requiereAjustesDelSistema =>
      permisoCamara == EstadoPermiso.denegadoPermanente ||
      permisoMicrofono == EstadoPermiso.denegadoPermanente;

  InspectorState copyWith({
    EstadoPermiso? permisoCamara,
    EstadoPermiso? permisoMicrofono,
    bool? grabandoAudio,
    bool? reproduciendoAudio,
    String? rutaFoto,
    bool limpiarFoto = false,
    String? rutaAudio,
    bool limpiarAudio = false,
    String? observacionCampo,
    bool? datosPersistidos,
    bool? verificandoRed,
    String? mensajeEstadoRed,
    bool limpiarEstadoRed = false,
    String? mensajeError,
    bool limpiarError = false,
  }) {
    return InspectorState(
      permisoCamara: permisoCamara ?? this.permisoCamara,
      permisoMicrofono: permisoMicrofono ?? this.permisoMicrofono,
      grabandoAudio: grabandoAudio ?? this.grabandoAudio,
      reproduciendoAudio: reproduciendoAudio ?? this.reproduciendoAudio,
      rutaFoto: limpiarFoto ? null : (rutaFoto ?? this.rutaFoto),
      rutaAudio: limpiarAudio ? null : (rutaAudio ?? this.rutaAudio),
      observacionCampo: observacionCampo ?? this.observacionCampo,
      datosPersistidos: datosPersistidos ?? this.datosPersistidos,
      verificandoRed: verificandoRed ?? this.verificandoRed,
      mensajeEstadoRed:
          limpiarEstadoRed ? null : (mensajeEstadoRed ?? this.mensajeEstadoRed),
      mensajeError: limpiarError ? null : (mensajeError ?? this.mensajeError),
    );
  }
}
