import 'package:flutter/material.dart';

import '../data/categorie_controller.dart';
import '../models/categoria.dart';
import '../widgets/categoria_dialog.dart';

/// Gestione delle categorie: crea, modifica, elimina e riordina.
class CategorieScreen extends StatelessWidget {
  final CategorieController categorie;

  /// Quante note usano ciascuna categoria (chiave: id categoria).
  final Map<String, int> notePerCategoria;

  const CategorieScreen({
    super.key,
    required this.categorie,
    required this.notePerCategoria,
  });

  Future<void> _elimina(BuildContext context, Categoria c) async {
    final quante = notePerCategoria[c.id] ?? 0;
    final conferma = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Eliminare "${c.nome}"?'),
        content: Text(
          quante == 0
              ? 'Nessuna nota usa questa categoria.'
              : quante == 1
              ? '1 nota resterà senza categoria.'
              : '$quante note resteranno senza categoria.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (conferma == true) await categorie.elimina(c.id);
  }

  static String _numeroNote(int n) => n == 1 ? '1 nota' : '$n note';

  /// La categoria fissa "Non assegnata": sempre presente, non modificabile.
  /// Il conteggio include le note delle categorie eliminate in questa
  /// schermata, che diventano anch'esse non assegnate.
  Widget _schedaNonAssegnata() {
    const c = Categoria.nonAssegnata;
    var quante = 0;
    notePerCategoria.forEach((id, n) {
      if (id == c.id || categorie.perId(id) == null) quante += n;
    });
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: c.colore,
          foregroundColor: c.coloreTesto,
          child: Icon(c.iconData),
        ),
        title: Text(c.nome),
        subtitle: Text('${_numeroNote(quante)} · fissa, non modificabile'),
        trailing: const Padding(
          padding: EdgeInsets.all(8),
          child: Icon(Icons.lock_outline),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Categorie')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => mostraDialogCategoria(context, categorie),
        icon: const Icon(Icons.add),
        label: const Text('Nuova categoria'),
      ),
      body: ListenableBuilder(
        listenable: categorie,
        builder: (context, _) {
          final lista = categorie.categorie;
          final stile = Theme.of(context).textTheme;
          return ReorderableListView.builder(
            buildDefaultDragHandles: false,
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 88),
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _schedaNonAssegnata(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
                  child: lista.isEmpty
                      ? Text(
                          'Nessun\'altra categoria.\n'
                          'Tocca "Nuova categoria" per crearne una.',
                          style: stile.bodyMedium,
                        )
                      : Text.rich(
                          const TextSpan(
                            children: [
                              TextSpan(
                                text:
                                    'Tocca una categoria per modificarla. '
                                    'Trascina ',
                              ),
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Icon(Icons.drag_handle, size: 16),
                              ),
                              TextSpan(text: ' per cambiare l\'ordine.'),
                            ],
                          ),
                          style: stile.bodySmall,
                        ),
                ),
              ],
            ),
            itemCount: lista.length,
            onReorderItem: categorie.riordina,
            itemBuilder: (context, i) {
              final c = lista[i];
              final quante = notePerCategoria[c.id] ?? 0;
              return Card(
                key: ValueKey(c.id),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: c.colore,
                    foregroundColor: c.coloreTesto,
                    child: Icon(c.iconData),
                  ),
                  title: Text(c.nome),
                  subtitle: Text(_numeroNote(quante)),
                  onTap: () =>
                      mostraDialogCategoria(context, categorie, esistente: c),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Elimina ${c.nome}',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _elimina(context, c),
                      ),
                      ReorderableDragStartListener(
                        index: i,
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(Icons.drag_handle),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
