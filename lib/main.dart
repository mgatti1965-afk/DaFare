import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'data/categorie_controller.dart';
import 'data/note_repository.dart';
import 'data/notifiche_service.dart';
import 'screens/note_list_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('it_IT');
  await NotificheService.instance.inizializza();
  final repository = NoteRepository();
  runApp(
    DaFareApp(
      repository: repository,
      categorie: CategorieController(repository),
    ),
  );
}

class DaFareApp extends StatelessWidget {
  final NoteRepository repository;
  final CategorieController categorie;

  const DaFareApp({
    super.key,
    required this.repository,
    required this.categorie,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Da fare',
      debugShowCheckedModeBanner: false,
      locale: const Locale('it', 'IT'),
      supportedLocales: const [Locale('it', 'IT')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.teal,
          brightness: Brightness.dark,
        ),
      ),
      home: NoteListScreen(repository: repository, categorie: categorie),
    );
  }
}
