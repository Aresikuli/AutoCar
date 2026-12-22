# AutoCar • cockpit BLE per rover 4WD

Flutter 3.29.3 / Dart 3.7, Android e iOS. Firmware Arduino ESP32-S3 con PlatformIO. Interfaccia italiana.

## Installa su Android

[Scarica AutoCar 1.0.0 (.apk)](downloads/AutoCar-1.0.0.apk?raw=true)

1. Apri il link dal telefono Android. Accedi a GitHub con un account che ha accesso al repository privato.
2. Apri il file scaricato. Se Android lo richiede, consenti al browser o al gestore file di installare app da questa fonte.
3. Apri AutoCar e prova **Ghost** per usare radar e comandi senza collegare il rover.

Richiede Android 5.0 (API 21) o successivo. L’APK usa la firma di debug del progetto per l’installazione diretta.

## Primo avvio da sorgente

1. Installa Flutter, configura Android Studio oppure Xcode e verifica con `flutter doctor`. Esegui `flutter pub get`, `flutter test`, `flutter run` sul telefono. Per iOS configura firma e team in Runner.
2. Tocca **Ghost** per esplorare una stanza simulata 200 × 200 cm. Abilita il joystick oppure seleziona Autonoma RL e premi Avvia. STOP disarma entrambe. Il cambio scheda interrompe la guida. In Replay tocca un evento e torna in cima per rivedere le distanze.
3. Prima del flash verifica il modulo e il ponte H. In firmware esegui `pio run` e `pio run -t upload`. Lascia le ruote sollevate. Esci da Ghost e tocca Bluetooth per cercare il primo dispositivo che pubblica il servizio. Ripeti per riconnetterti. In Assetto verifica ogni eco avvicinando un oggetto e prova separatamente i quattro impulsi. Regola inversioni e trim prima della guida.
4. Prova STOP e perdita del collegamento a ruote sollevate. Usa solo in area controllata con interruttore fisico di potenza a portata di mano. BLE senza autenticazione in questa base, usa un solo rover in ambiente fidato. STOP via radio dipende dal collegamento. Il firmware azzera il PWM su disconnessione o dopo 350 ms senza comandi validi più il tempo del ciclo. Nessun sensore posteriore. Le soglie in cm vanno validate secondo velocità e inerzia.

## Cablaggio

| Modulo | Posizione | GPIO IN1/IN2 o TRIG/ECHO |
|---|---|---|
| M2 | anteriore sinistro | 4 / 5 |
| M4 | anteriore destro | 15 / 16 |
| M1 | posteriore sinistro | 6 / 7 |
| M3 | posteriore destro | 17 / 18 |
| HC-SR04 | sinistro | 41 / 42 |
| HC-SR04 | frontale | 47 / 48 |
| HC-SR04 | destro | 36 / 37 |

**Verifica prima di alimentare**. Con Octal PSRAM o flash octal 36/37 possono essere riservati. In quel caso rimappa entrambi con build_flags PlatformIO `-DRIGHT_TRIG=...` e `-DRIGHT_ECHO=...` su pin liberi secondo lo schema della scheda e aggiorna le etichette in dashboard.dart. Controlla anche LED su 48 e JTAG su 41/42. Massa comune, alimentazione motori dimensionata e separata, ponte H a due ingressi PWM per motore compatibile con 3,3 V. Ogni ECHO richiede un partitore da 5 V a circa 3,3 V (es. 10 kΩ in serie e 18 kΩ a massa). Mai collegare motori direttamente ai GPIO.

## BLE v1

UUID bdfe000N-a6da-47dd-a014-e9fa31b0c517 con N=1 servizio, 2 scrittura senza risposta, 3 notifiche. Frame fissi da 13 byte, little endian, u8 salvo indicazioni diverse.

| Offset | Telefono → rover ogni 100 ms | Rover → telefono circa ogni 120 ms |
|---|---|---|
| 0–2 | versione 1, sequenza modulo 256, modalità | versione, ultima sequenza, modalità applicata |
| 3–4 | sterzo e gas i8 ±100 | sinistra u16 cm |
| 5–8 | trim M1…M4 i8 ±25 | fronte e destra u16 cm |
| 9 | inversioni bit 0…3 | batteria 0…100, 255 ignota |
| 10 | azione RL 0 avanti, 1 sx, 2 dx o numero motore 1…4 | 1 se manca almeno un eco |
| 11–12 | indice Q 0…80 o 255 inattivo, valore i8 | indice e valore in RAM |

Modalità 0 STOP, 1 manuale differenziale, 2 azione autonoma scelta dal telefono, 3 test a ruote sollevate. Zero centimetri indica eco mancante e impedisce l'autonomia. Console mostra il ritardo fino alla notifica che conferma la sequenza, inclusa l'attesa di campionamento. Non è previsto un ADC batteria nel pinout. Il radar rappresenta tre settori locali saturati a 150 cm, senza odometria.

## Apprendimento

lib/core/learning.dart discretizza ciascuna distanza in tre fasce (22 e 55 cm), con 27 stati e tre azioni. Aggiornamento Q ogni 500 ms, α 0,3, γ 0,8, esplorazione ε configurabile. Reward da −30 a +6. Il firmware limita il gas autonomo al 45%, blocca avanzamento sotto 18 cm e sterzo verso il lato sotto 12 cm. La memoria sul telefono conserva tabella, assetto e ultimi 200 eventi per ambiente. Solo l'autonomia modifica Q. Le manovre e i quasi urti sono stime basate sui comandi e sugli echi. Solo Ghost dispone di contatto simulato. Per confermare urti fisici serve un bumper o un altro sensore.

Il telefono è la fonte della politica. Invia la cella aggiornata e verifica l'eco RAM. Il rover ricarica una copia parziale NVS e la salva da fermo a intervalli minimi di 30 s. Nessuna guida scollegata, nessuna sincronizzazione inversa. Per conservare gli ultimi aggiornamenti lascia alimentato il rover fermo per almeno 31 s.
