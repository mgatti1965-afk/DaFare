APP "DA FARE" - RIEPILOGO TECNICO
=================================

1. VERSIONI / PIATTAFORME
-------------------------
- Android: SVILUPPATA E CONCLUSA (unica piattaforma presente nel progetto).
- iOS: NON presente / non sviluppata.
- Web: NON presente / non sviluppata.
- Desktop (Windows / macOS / Linux): NON presenti / non sviluppate.

Versione app attuale: 1.0.0+1 (in C:\dev\DaFare\pubspec.yaml)
ID pacchetto Android: com.gttmrc.dafare
Nome visualizzato: Da fare


2. COMANDI DA TERMINALE (dalla cartella C:\dev\DaFare)
------------------------------------------------------
- Scaricare/aggiornare dipendenze:
  flutter pub get

- Controllo codice:
  flutter analyze

- Eseguire i test:
  flutter test

- Avviare in debug su dispositivo/emulatore collegato:
  flutter run

- Compilare APK release unico (universale):
  flutter build apk --release

- Compilare APK release separati per architettura (più leggeri):
  flutter build apk --release --split-per-abi

- Pulire la build (se ci sono problemi):
  flutter clean


3. DOVE TROVARE GLI APK COMPILATI
---------------------------------
Cartella: C:\dev\DaFare\build\app\outputs\flutter-apk\
Grazie a uno script in C:\dev\DaFare\android\app\build.gradle.kts, dopo la compilazione
gli APK vengono copiati e rinominati in automatico:
- DaFare-release.apk          (universale, ~55 MB)
- DaFare-arm64-release.apk    (telefoni Android moderni, ~19 MB)
- DaFare-armeabi-release.apk  (telefoni Android meno recenti, ~17 MB)
- DaFare-x86_64-release.apk   (emulatori / x86_64, ~21 MB)


4. ALTRE INFORMAZIONI PRATICHE
------------------------------
- Tecnologia: Flutter / Dart (SDK ^3.13.5, Java 17).
- Firma release: al momento l'APK release è firmato con la chiave di debug.
  Va bene per installazione diretta sul telefono, NON ancora per Google Play.
- Permessi Android usati:
  - POST_NOTIFICATIONS (notifiche locali / promemoria)
  - RECEIVE_BOOT_COMPLETED (ripristino notifiche dopo riavvio telefono)
- Salvataggio dati: tutto in locale tramite SharedPreferences (nessun cloud/server),
  con esportazione e ripristino backup via file (file_picker).
- Festività italiane: gestite localmente in C:\dev\DaFare\lib\utils\festivita_italiane.dart.
- Guida utente: vedi C:\dev\DaFare\README.md e C:\dev\DaFare\Readme.txt.
