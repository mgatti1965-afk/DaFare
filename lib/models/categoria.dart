import 'package:flutter/material.dart';

/// Icone tra cui scegliere per una categoria. La chiave è ciò che viene
/// salvato; le icone sono costanti così Flutter può includere solo queste.
const iconeCategoria = <String, IconData>{
  'etichetta': Icons.label_outline,
  'lavoro': Icons.work_outline,
  'casa': Icons.home_outlined,
  'spesa': Icons.shopping_cart_outlined,
  'persona': Icons.person_outline,
  'salute': Icons.favorite_border,
  'famiglia': Icons.family_restroom,
  'scuola': Icons.school_outlined,
  'auto': Icons.directions_car_outlined,
  'viaggi': Icons.flight_outlined,
  'sport': Icons.fitness_center,
  'animali': Icons.pets,
  'soldi': Icons.euro,
  'regali': Icons.card_giftcard,
  'telefono': Icons.phone_outlined,
  'cucina': Icons.restaurant,
  'giardino': Icons.yard_outlined,
  'idee': Icons.lightbulb_outline,
  'evento': Icons.event,
  'stella': Icons.star_border,
};

/// Colori tra cui scegliere per una categoria.
const coloriCategoria = <Color>[
  Color(0xFF1E88E5), // blu
  Color(0xFF00ACC1), // azzurro
  Color(0xFF00897B), // verde acqua
  Color(0xFF43A047), // verde
  Color(0xFF7CB342), // verde chiaro
  Color(0xFFFDD835), // giallo
  Color(0xFFFB8C00), // arancio
  Color(0xFFEF6C00), // arancio scuro
  Color(0xFFE53935), // rosso
  Color(0xFFD81B60), // rosa
  Color(0xFF8E24AA), // viola
  Color(0xFF5E35B1), // indaco
  Color(0xFF6D4C41), // marrone
  Color(0xFF546E7A), // grigio blu
];

/// Una categoria definita dall'utente.
class Categoria {
  /// Identificativo stabile: le note lo usano per riferirsi alla categoria,
  /// così il nome si può cambiare senza perdere il collegamento.
  final String id;
  final String nome;
  final Color colore;

  /// Chiave in [iconeCategoria].
  final String icona;

  const Categoria({
    required this.id,
    required this.nome,
    required this.colore,
    required this.icona,
  });

  IconData get iconData => icona == _iconaNonAssegnata
      ? Icons.label_off_outlined
      : iconeCategoria[icona] ?? Icons.label_outline;

  /// true per la categoria fissa "Non assegnata".
  bool get isNonAssegnata => id == nonAssegnata.id;

  static const _iconaNonAssegnata = 'non_assegnata';

  /// Categoria fissa che raccoglie le note senza categoria. Non viene salvata
  /// tra quelle dell'utente e non si può modificare né eliminare: le note
  /// "non assegnate" hanno semplicemente categoriaId == null.
  static const nonAssegnata = Categoria(
    id: '__non_assegnata__',
    nome: 'Non assegnata',
    colore: Color(0xFF9E9E9E),
    icona: _iconaNonAssegnata,
  );

  /// Colore leggibile da usare per testo/icone sopra [colore].
  Color get coloreTesto =>
      ThemeData.estimateBrightnessForColor(colore) == Brightness.dark
      ? Colors.white
      : Colors.black;

  Categoria copyWith({String? nome, Color? colore, String? icona}) => Categoria(
    id: id,
    nome: nome ?? this.nome,
    colore: colore ?? this.colore,
    icona: icona ?? this.icona,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'nome': nome,
    'colore': colore.toARGB32(),
    'icona': icona,
  };

  factory Categoria.fromJson(Map<String, dynamic> json) => Categoria(
    id: json['id'] as String,
    nome: json['nome'] as String,
    colore: Color(json['colore'] as int),
    icona: json['icona'] as String? ?? 'etichetta',
  );

  /// Categorie iniziali. Gli id coincidono con quelli usati dalla versione
  /// precedente dell'app, così le note già salvate restano collegate.
  static const predefinite = [
    Categoria(
      id: 'lavoro',
      nome: 'Lavoro',
      colore: Color(0xFF1E88E5),
      icona: 'lavoro',
    ),
    Categoria(
      id: 'casa',
      nome: 'Casa',
      colore: Color(0xFFEF6C00),
      icona: 'casa',
    ),
    Categoria(
      id: 'spesa',
      nome: 'Spesa',
      colore: Color(0xFF43A047),
      icona: 'spesa',
    ),
    Categoria(
      id: 'personale',
      nome: 'Personale',
      colore: Color(0xFF8E24AA),
      icona: 'persona',
    ),
    Categoria(
      id: 'salute',
      nome: 'Salute',
      colore: Color(0xFFE53935),
      icona: 'salute',
    ),
  ];
}
