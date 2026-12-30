import 'package:flutter/material.dart';

import '../data/categorie_controller.dart';
import '../models/categoria.dart';

/// Apre la finestra per creare una categoria (se [esistente] è null) o per
/// modificarla. Restituisce la categoria salvata, o null se annullato.
Future<Categoria?> mostraDialogCategoria(
  BuildContext context,
  CategorieController categorie, {
  Categoria? esistente,
}) => showDialog<Categoria>(
  context: context,
  builder: (_) => _DialogCategoria(categorie: categorie, esistente: esistente),
);

class _DialogCategoria extends StatefulWidget {
  final CategorieController categorie;
  final Categoria? esistente;

  const _DialogCategoria({required this.categorie, this.esistente});

  @override
  State<_DialogCategoria> createState() => _DialogCategoriaState();
}

class _DialogCategoriaState extends State<_DialogCategoria> {
  late final TextEditingController _nome;
  late Color _colore;
  late String _icona;
  String? _errore;

  @override
  void initState() {
    super.initState();
    final e = widget.esistente;
    _nome = TextEditingController(text: e?.nome ?? '');
    // Per una nuova categoria propone un colore non ancora usato, se c'è.
    final usati = widget.categorie.categorie.map((c) => c.colore).toSet();
    _colore =
        e?.colore ??
        coloriCategoria.firstWhere(
          (c) => !usati.contains(c),
          orElse: () => coloriCategoria.first,
        );
    _icona = e?.icona ?? 'etichetta';
  }

  @override
  void dispose() {
    _nome.dispose();
    super.dispose();
  }

  Future<void> _salva() async {
    final nome = _nome.text.trim();
    if (nome.isEmpty) {
      setState(() => _errore = 'Inserisci un nome');
      return;
    }
    if (widget.categorie.nomeEsiste(nome, esclusoId: widget.esistente?.id)) {
      setState(() => _errore = 'Esiste già una categoria con questo nome');
      return;
    }

    final Categoria salvata;
    if (widget.esistente != null) {
      salvata = widget.esistente!.copyWith(
        nome: nome,
        colore: _colore,
        icona: _icona,
      );
      await widget.categorie.aggiorna(salvata);
    } else {
      salvata = await widget.categorie.aggiungi(
        nome: nome,
        colore: _colore,
        icona: _icona,
      );
    }
    if (mounted) Navigator.of(context).pop(salvata);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final coloreTesto =
        ThemeData.estimateBrightnessForColor(_colore) == Brightness.dark
        ? Colors.white
        : Colors.black;

    return AlertDialog(
      title: Text(
        widget.esistente == null ? 'Nuova categoria' : 'Modifica categoria',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nome,
              autofocus: widget.esistente == null,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 30,
              decoration: InputDecoration(
                labelText: 'Nome',
                errorText: _errore,
                prefixIcon: Padding(
                  padding: const EdgeInsets.all(8),
                  child: CircleAvatar(
                    radius: 14,
                    backgroundColor: _colore,
                    child: Icon(
                      iconeCategoria[_icona],
                      size: 16,
                      color: coloreTesto,
                    ),
                  ),
                ),
              ),
              onChanged: (_) {
                if (_errore != null) setState(() => _errore = null);
              },
              onSubmitted: (_) => _salva(),
            ),
            const SizedBox(height: 8),
            Text('Colore', style: tema.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in coloriCategoria)
                  _Selezionabile(
                    selezionato: c == _colore,
                    onTap: () => setState(() => _colore = c),
                    child: CircleAvatar(radius: 16, backgroundColor: c),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Icona', style: tema.textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in iconeCategoria.entries)
                  _Selezionabile(
                    selezionato: e.key == _icona,
                    onTap: () => setState(() => _icona = e.key),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Icon(e.value, color: _colore),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annulla'),
        ),
        FilledButton(onPressed: _salva, child: const Text('Salva')),
      ],
    );
  }
}

/// Riquadro tondo che evidenzia l'elemento scelto con un bordo.
class _Selezionabile extends StatelessWidget {
  final bool selezionato;
  final VoidCallback onTap;
  final Widget child;

  const _Selezionabile({
    required this.selezionato,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            width: 2.5,
            color: selezionato
                ? Theme.of(context).colorScheme.onSurface
                : Colors.transparent,
          ),
        ),
        child: child,
      ),
    );
  }
}
