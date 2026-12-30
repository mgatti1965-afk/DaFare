# Dettatura vocale su Android

- Per la dettatura vocale nei campi di testo su Android usa sempre il **microfono nativo della tastiera** (es. Gboard), non il pacchetto `speech_to_text` né `SpeechRecognizer` in-app.
- Non aggiungere pulsanti microfono dedicati in-app né permessi `RECORD_AUDIO` / query `RecognitionService` in `AndroidManifest.xml`, perché `SpeechRecognizer` si interrompe sulle pause brevi ed emette beep ad ogni riavvio.
