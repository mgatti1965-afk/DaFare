import 'nota.dart';

/// Quali note mostrare nell'elenco in base allo stato "fatta".
enum FiltroStato {
  daFare('Da fare'),
  fatte('Fatte'),
  tutte('Tutte');

  final String etichetta;

  const FiltroStato(this.etichetta);

  bool include(Nota nota) => switch (this) {
    FiltroStato.daFare => !nota.fatta,
    FiltroStato.fatte => nota.fatta,
    FiltroStato.tutte => true,
  };

  static FiltroStato daNome(String? nome) =>
      values.firstWhere((f) => f.name == nome, orElse: () => daFare);
}
