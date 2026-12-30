import 'config_notifica.dart';

/// Una singola cosa da fare.
class Nota {
  /// Numero progressivo assegnato automaticamente; non viene mai riutilizzato,
  /// nemmeno dopo la cancellazione di una nota.
  final int progressivo;
  final String testo;

  /// Data e ora della nota: proposta in automatico, modificabile dall'utente.
  final DateTime dataOra;

  /// true se la cosa da fare è stata completata.
  final bool fatta;

  /// Id della categoria (vedi `Categoria.id`); null = nessuna categoria.
  final String? categoriaId;

  /// Configurazione della notifica ricorrente (disattivata di default).
  final ConfigNotifica notifica;

  const Nota({
    required this.progressivo,
    required this.testo,
    required this.dataOra,
    this.fatta = false,
    this.categoriaId,
    this.notifica = const ConfigNotifica(),
  });

  Nota copyWith({
    String? testo,
    DateTime? dataOra,
    bool? fatta,
    String? Function()? categoriaId,
    ConfigNotifica? notifica,
  }) => Nota(
    progressivo: progressivo,
    testo: testo ?? this.testo,
    dataOra: dataOra ?? this.dataOra,
    fatta: fatta ?? this.fatta,
    categoriaId: categoriaId != null ? categoriaId() : this.categoriaId,
    notifica: notifica ?? this.notifica,
  );

  /// true se [ricerca] compare nel testo, nel nome della categoria
  /// ([nomeCategoria]) o coincide con il progressivo.
  bool corrisponde(String ricerca, {String? nomeCategoria}) {
    final r = ricerca.trim().toLowerCase();
    if (r.isEmpty) return true;
    return testo.toLowerCase().contains(r) ||
        (nomeCategoria?.toLowerCase().contains(r) ?? false) ||
        progressivo.toString() == r;
  }

  Map<String, dynamic> toJson() => {
    'progressivo': progressivo,
    'testo': testo,
    'dataOra': dataOra.toIso8601String(),
    'fatta': fatta,
    'categoria': categoriaId,
    'notifica': notifica.toJson(),
  };

  // I campi aggiunti dopo la prima versione hanno un default, così le note
  // salvate in precedenza si caricano senza errori.
  factory Nota.fromJson(Map<String, dynamic> json) => Nota(
    progressivo: json['progressivo'] as int,
    testo: json['testo'] as String,
    dataOra: DateTime.parse(json['dataOra'] as String),
    fatta: json['fatta'] as bool? ?? false,
    categoriaId: json['categoria'] as String?,
    notifica: ConfigNotifica.fromJson(
      json['notifica'] as Map<String, dynamic>?,
    ),
  );
}
