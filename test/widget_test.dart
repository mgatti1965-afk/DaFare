import 'package:dafare/data/categorie_controller.dart';
import 'package:dafare/data/note_repository.dart';
import 'package:dafare/main.dart';
import 'package:dafare/models/categoria.dart';
import 'package:dafare/models/config_notifica.dart';
import 'package:dafare/models/nota.dart';
import 'package:dafare/screens/categorie_screen.dart';
import 'package:dafare/utils/festivita_italiane.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

DaFareApp _app(NoteRepository repo) =>
    DaFareApp(repository: repo, categorie: CategorieController(repo));

void main() {
  setUpAll(() => initializeDateFormatting('it_IT'));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('NoteRepository', () {
    test('salva e ricarica le note', () async {
      final repo = NoteRepository();
      final nota = Nota(
        progressivo: 1,
        testo: 'Comprare il pane',
        dataOra: DateTime(2026, 12, 9, 10, 30),
        fatta: true,
        categoriaId: 'spesa',
      );
      await repo.salva([nota]);

      final caricata = (await repo.carica()).single;
      expect(caricata.progressivo, 1);
      expect(caricata.testo, 'Comprare il pane');
      expect(caricata.dataOra, DateTime(2026, 12, 9, 10, 30));
      expect(caricata.fatta, isTrue);
      expect(caricata.categoriaId, 'spesa');
    });

    test(
      'il progressivo non viene riutilizzato dopo una cancellazione',
      () async {
        final repo = NoteRepository();
        expect(await repo.prossimoProgressivo(), 1);
        await repo.consumaProgressivo(1);
        await repo.consumaProgressivo(2);
        await repo.salva([]); // tutte le note cancellate
        expect(await repo.prossimoProgressivo(), 3);
      },
    );

    test('carica le note salvate dalle versioni precedenti', () async {
      SharedPreferences.setMockInitialValues({
        'note':
            '['
            '{"progressivo":1,"testo":"Prima versione","dataOra":"2026-12-09T10:00:00.000"},'
            '{"progressivo":2,"testo":"Seconda versione","dataOra":"2026-12-09T11:00:00.000","fatta":true,"categoria":"lavoro"}'
            ']',
      });
      final repo = NoteRepository();
      final note = await repo.carica();
      expect(note[0].fatta, isFalse);
      expect(note[0].categoriaId, isNull);
      expect(note[1].fatta, isTrue);

      // La categoria "lavoro" della versione precedente esiste ancora.
      final categorie = CategorieController(repo);
      await categorie.carica();
      expect(categorie.perId(note[1].categoriaId)?.nome, 'Lavoro');
    });

    test('al primo avvio ci sono le categorie predefinite', () async {
      final repo = NoteRepository();
      expect((await repo.caricaCategorie()).map((c) => c.nome), [
        'Lavoro',
        'Casa',
        'Spesa',
        'Personale',
        'Salute',
      ]);
      // Se l'utente le elimina tutte, non ricompaiono.
      await repo.salvaCategorie([]);
      expect(await repo.caricaCategorie(), isEmpty);
    });

    test('esporta e ripristina backup sostituendo i dati attuali', () async {
      final repo = NoteRepository();
      await repo.consumaProgressivo(5);
      await repo.salva([
        Nota(
          progressivo: 5,
          testo: 'Nota originale',
          dataOra: DateTime(2026, 12, 9, 9, 0),
          categoriaId: 'casa',
        ),
      ]);
      await repo.salvaOrdineCrescente(false);

      final json = await repo.esportaBackupJson();

      // Modifico tutto localmente prima del ripristino.
      await repo.salva([
        Nota(
          progressivo: 99,
          testo: 'Nota temporanea',
          dataOra: DateTime(2026, 12, 10, 10, 0),
        ),
      ]);
      await repo.salvaCategorie([]);

      final esito = await repo.importaBackupJson(json);
      expect(esito.note, 1);
      expect(esito.categorie, 5);

      final noteRipristinate = await repo.carica();
      expect(noteRipristinate.length, 1);
      expect(noteRipristinate.single.testo, 'Nota originale');
      expect(await repo.caricaOrdineCrescente(), isFalse);
      expect(await repo.prossimoProgressivo(), 6);

      expect(
        () => repo.importaBackupJson('{"non_valido": true}'),
        throwsFormatException,
      );
    });
  });

  group('CategorieController', () {
    test('aggiunge, modifica, riordina ed elimina', () async {
      final repo = NoteRepository();
      final ctrl = CategorieController(repo);
      await ctrl.carica();

      final scuola = await ctrl.aggiungi(
        nome: ' Scuola ',
        colore: coloriCategoria.first,
        icona: 'scuola',
      );
      expect(scuola.nome, 'Scuola');
      expect(ctrl.nomeEsiste('scuola'), isTrue);
      expect(ctrl.nomeEsiste('Scuola', esclusoId: scuola.id), isFalse);
      expect(ctrl.nomeEsiste('non assegnata'), isTrue); // nome riservato
      expect(ctrl.perNota(null), Categoria.nonAssegnata);
      expect(ctrl.perNota('inesistente'), Categoria.nonAssegnata);

      await ctrl.aggiorna(scuola.copyWith(nome: 'Università'));
      expect(ctrl.perId(scuola.id)?.nome, 'Università');

      await ctrl.riordina(5, 0); // l'ultima diventa la prima
      expect(ctrl.categorie.first.id, scuola.id);

      await ctrl.elimina('lavoro');
      expect(ctrl.perId('lavoro'), isNull);

      // Tutto è stato salvato.
      final salvate = await repo.caricaCategorie();
      expect(salvate.map((c) => c.nome), [
        'Università',
        'Casa',
        'Spesa',
        'Personale',
        'Salute',
      ]);
    });
  });

  testWidgets('crea una nota e inverte l\'ordine', (tester) async {
    await tester.pumpWidget(_app(NoteRepository()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nessuna nota'), findsOneWidget);

    Future<void> aggiungi(String testo) async {
      await tester.tap(find.text('Nuova nota'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), testo);
      await tester.tap(find.byTooltip('Salva'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Salva'));
      await tester.pumpAndSettle();
    }

    await aggiungi('Prima');
    await aggiungi('Seconda');

    double y(String testo) => tester.getTopLeft(find.text(testo)).dy;
    expect(y('Prima'), lessThan(y('Seconda')));

    await tester.tap(find.byIcon(Icons.arrow_upward));
    await tester.pumpAndSettle();
    expect(y('Seconda'), lessThan(y('Prima')));
  });

  testWidgets('spunta "fatta", filtro per stato e ricerca', (tester) async {
    final repo = NoteRepository();
    await repo.salva([
      Nota(progressivo: 1, testo: 'Comprare il latte', dataOra: DateTime(2026)),
      Nota(
        progressivo: 2,
        testo: 'Chiamare il commercialista',
        dataOra: DateTime(2026),
        categoriaId: 'lavoro',
      ),
    ]);
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    // Spunto la prima: con il filtro "Da fare" sparisce dall'elenco.
    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    expect(find.text('Comprare il latte'), findsNothing);
    expect(find.text('Chiamare il commercialista'), findsOneWidget);

    // Nel filtro "Fatte" c'è solo lei.
    await tester.tap(find.textContaining('Fatte'));
    await tester.pumpAndSettle();
    expect(find.text('Comprare il latte'), findsOneWidget);
    expect(find.text('Chiamare il commercialista'), findsNothing);

    // In "Tutte" la ricerca filtra per parola (anche per categoria).
    await tester.tap(find.textContaining('Tutte'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Cerca'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'lavoro');
    await tester.pumpAndSettle();
    expect(find.text('Comprare il latte'), findsNothing);
    expect(find.text('Chiamare il commercialista'), findsOneWidget);

    // Filtro per categoria: nessuna nota "Spesa".
    await tester.tap(find.byTooltip('Chiudi ricerca'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Spesa'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nessuna nota corrisponde'), findsOneWidget);

    // Filtro "Non assegnata": solo la nota senza categoria.
    final chipNonAssegnata = find.widgetWithText(FilterChip, 'Non assegnata');
    await tester.ensureVisible(chipNonAssegnata); // è in fondo alla riga
    await tester.pumpAndSettle();
    await tester.tap(chipNonAssegnata);
    await tester.pumpAndSettle();
    expect(find.text('Comprare il latte'), findsOneWidget);
    expect(find.text('Chiamare il commercialista'), findsNothing);
  });

  testWidgets('gestione categorie: crea ed elimina', (tester) async {
    final repo = NoteRepository();
    await repo.salva([
      Nota(
        progressivo: 1,
        testo: 'Preparare la riunione',
        dataOra: DateTime(2026),
        categoriaId: 'lavoro',
      ),
    ]);
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Gestisci categorie'));
    await tester.pumpAndSettle();
    expect(find.text('1 nota'), findsOneWidget); // usata da "Lavoro"

    // Nuova categoria: il nome duplicato viene rifiutato.
    await tester.tap(find.text('Nuova categoria'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'casa');
    await tester.tap(find.widgetWithText(FilledButton, 'Salva'));
    await tester.pumpAndSettle();
    expect(
      find.text('Esiste già una categoria con questo nome'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'Scuola');
    await tester.tap(find.widgetWithText(FilledButton, 'Salva'));
    await tester.pumpAndSettle();
    expect(find.text('Scuola'), findsOneWidget);

    // Elimino "Lavoro": la nota resta, ma senza categoria.
    await tester.tap(find.byTooltip('Elimina Lavoro'));
    await tester.pumpAndSettle();
    expect(find.text('1 nota resterà senza categoria.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Elimina'));
    await tester.pumpAndSettle();
    expect(find.text('Lavoro'), findsNothing);
    // La nota di "Lavoro" ora conta tra le non assegnate.
    expect(find.text('1 nota · fissa, non modificabile'), findsOneWidget);

    Navigator.of(tester.element(find.byType(CategorieScreen))).pop();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilterChip, 'Scuola'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Lavoro'), findsNothing);
    expect((await repo.carica()).single.categoriaId, isNull);
  });

  testWidgets('elimina una nota tramite icona cestino previa conferma', (
    tester,
  ) async {
    final repo = NoteRepository();
    await repo.salva([
      Nota(progressivo: 1, testo: 'Da eliminare', dataOra: DateTime(2026)),
    ]);
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    expect(find.byType(Dismissible), findsNothing);

    await tester.tap(find.byTooltip('Elimina nota n. 1'));
    await tester.pumpAndSettle();
    expect(find.text('Eliminare la nota n. 1?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Elimina'));
    await tester.pumpAndSettle();
    expect(find.text('Da eliminare'), findsNothing);
    expect(await repo.carica(), isEmpty);
  });

  testWidgets('nuova nota preimposta la categoria selezionata nel filtro', (
    tester,
  ) async {
    final repo = NoteRepository();
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilterChip, 'Spesa'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nuova nota'));
    await tester.pumpAndSettle();

    final chipSpesa = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Spesa'),
    );
    expect(chipSpesa.selected, isTrue);

    await tester.enterText(find.byType(TextField), 'Comprare il pane');
    await tester.tap(find.byTooltip('Salva'));
    await tester.pumpAndSettle();

    // Nessuna richiesta di conferma perché la categoria è già selezionata.
    expect(find.text('Salvare senza categoria?'), findsNothing);
    expect(find.text('Comprare il pane'), findsOneWidget);
    expect((await repo.carica()).single.categoriaId, 'spesa');
  });

  testWidgets('nuova nota senza categoria chiede conferma prima di salvare', (
    tester,
  ) async {
    final repo = NoteRepository();
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nuova nota'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Nota generica');
    await tester.tap(find.byTooltip('Salva'));
    await tester.pumpAndSettle();

    expect(find.text('Salvare senza categoria?'), findsOneWidget);

    // Annullando resta nella schermata di modifica.
    await tester.tap(find.widgetWithText(TextButton, 'Annulla'));
    await tester.pumpAndSettle();
    expect(find.text('Salvare senza categoria?'), findsNothing);
    expect(await repo.carica(), isEmpty);

    // Confermando salva la nota senza categoria.
    await tester.tap(find.byTooltip('Salva'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Salva'));
    await tester.pumpAndSettle();

    expect(find.text('Nota generica'), findsOneWidget);
    expect((await repo.carica()).single.categoriaId, isNull);
  });

  group('ConfigNotifica e FestivitaItaliane', () {
    test('riconosce scorciatoie e serializza/deserializza', () {
      const def = ConfigNotifica();
      expect(def.attiva, isFalse);
      expect(def.orarioFormattato, '09:00');
      expect(def.scorciatoia, ScorciatoiaGiorni.weekend);

      final tutti = def.copyWith(
        attiva: true,
        giorni: {...ConfigNotifica.giorniTutti},
      );
      expect(tutti.scorciatoia, ScorciatoiaGiorni.tuttiIGiorni);

      final festivi = def.copyWith(
        attiva: true,
        giorni: {...ConfigNotifica.giorniWeekend},
        includiFestivi: true,
      );
      expect(festivi.scorciatoia, ScorciatoiaGiorni.weekendEFestivi);

      final custom = tutti.copyWith(giorni: {1, 2, 4, 5});
      expect(custom.scorciatoia, ScorciatoiaGiorni.personalizzato);

      final ricaricata = ConfigNotifica.fromJson(festivi.toJson());
      expect(ricaricata, festivi);

      // Retrocompatibilità: JSON nullo/mancante -> default disattivo.
      expect(ConfigNotifica.fromJson(null), const ConfigNotifica());
    });

    test('calcola correttamente le festività italiane e filtra i weekend', () {
      // Pasqua 2026 è il 5 aprile 2026, Pasquetta il 6 aprile 2026.
      expect(FestivitaItaliane.pasqua(2026), DateTime(2026, 4, 5));
      final del2026 = FestivitaItaliane.prossime(
        da: DateTime(2026, 1, 1),
        a: DateTime(2026, 12, 31),
        giorniGiaCoperti: ConfigNotifica.giorniWeekend,
      );
      expect(del2026, contains(DateTime(2026, 4, 6))); // Pasquetta (lunedì)
      expect(del2026, isNot(contains(DateTime(2026, 4, 5)))); // Pasqua (dom)
      expect(del2026, isNot(contains(DateTime(2026, 8, 15)))); // Ferragosto (sab)
      expect(del2026, contains(DateTime(2026, 12, 25))); // Natale (ven)
    });
  });

  testWidgets('configura notifica: default, scorciatoie, pillole e validazione', (
    tester,
  ) async {
    final repo = NoteRepository();
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nuova nota'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Innaffiare le piante');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Casa'));
    await tester.pumpAndSettle();

    // Attiva le notifiche: preimposta 09:00 e Weekend.
    final switchNotifica = find.widgetWithText(SwitchListTile, 'Notifica');
    await tester.ensureVisible(switchNotifica);
    await tester.pumpAndSettle();
    await tester.tap(switchNotifica);
    await tester.pumpAndSettle();

    expect(find.text('09:00'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Weekend'))
          .selected,
      isTrue,
    );

    // Weekend + festivi mostra la nota informativa.
    final chipFestivi = find.widgetWithText(ChoiceChip, 'Weekend + festivi');
    await tester.ensureVisible(chipFestivi);
    await tester.pumpAndSettle();
    await tester.tap(chipFestivi);
    await tester.pumpAndSettle();
    expect(find.text('Inclusi festivi nazionali italiani'), findsOneWidget);

    // Deselezionando Sabato e Domenica resta 0 giorni e blocca il salvataggio.
    await tester.ensureVisible(find.byTooltip('Sabato'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sabato'));
    await tester.pump();
    await tester.tap(find.byTooltip('Domenica'));
    await tester.pumpAndSettle();
    expect(find.text('Seleziona almeno un giorno'), findsOneWidget);

    await tester.tap(find.byTooltip('Salva'));
    await tester.pumpAndSettle();
    expect(await repo.carica(), isEmpty);

    // Seleziono Tutti i giorni e tolgo Mercoledì -> Personalizzato.
    final chipTutti = find.widgetWithText(ChoiceChip, 'Tutti i giorni');
    await tester.ensureVisible(chipTutti);
    await tester.pumpAndSettle();
    await tester.tap(chipTutti);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Mercoledì'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mercoledì'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Personalizzato'))
          .selected,
      isTrue,
    );

    await tester.tap(find.byTooltip('Salva'));
    await tester.pumpAndSettle();

    final salvata = (await repo.carica()).single;
    expect(salvata.notifica.attiva, isTrue);
    expect(salvata.notifica.giorni, {1, 2, 4, 5, 6, 7});
    expect(find.byIcon(Icons.notifications_active_outlined), findsOneWidget);
  });
}
