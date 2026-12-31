# 48 Remnants - Game design

Versione di riferimento del gioco. Ultimo aggiornamento: 31 dicembre 2026.
Legenda: le sezioni "Deciso" sono accordi presi; "Aperto" sono temi o proposte non ancora confermati.
**Attenzione: questo documento contiene i segreti dell'ambientazione.**

## 1. Visione

### Deciso
- Gioco di ruolo basato su **esplorazione e scoperta**, in presenza o in video chat, con una web app come strumento principale.
- Il design passa dalla UX complessiva tra giocatori, narratore, web app e mappa. Risoluzione, avanzamento, dadi e carte sono secondari.
- Attrito zero per iniziare: lore introduttiva scarna e personaggi pregenerati.
- Lore e contenuti stanno nella web app, non in un manuale. Si scoprono solo giocando. Unica eccezione: il manuale dà un minimo di contesto insieme al tutorial (tratto Risveglio–hub); dall'hub in poi non ci sono altre anticipazioni.
- Nessuno sa nulla in anticipo, nemmeno il narratore.
- Ispirazione: la narrazione dei giochi FromSoftware, senza preamboli, con un mondo da svelare.
- Il setting è pensato in funzione del gioco: è la sua prima regola.

## 2. Partecipanti e ruoli

### Deciso
- Da 3 a 6 partecipanti. Nei test il minimo di 3 non è imposto.
- **Creatore della campagna**: è il solo che può eliminare la campagna e rimuovere altri giocatori.
- **Guest**: giocatore senza dispositivo. Non può diventare narratore.
- Ogni cambio di narratore va confermato.
- Una campagna ha sempre un narratore: all'inizio è il Creatore; se il narratore viene rimosso, il ruolo torna a lui.
- Ogni giocatore può **uscire dalla campagna**, con conferma. Se esce il narratore, il ruolo passa a un altro giocatore a caso; se esce il Creatore, il suo ruolo passa al narratore.
- Se restano solo Guest, o nessuno, la campagna viene eliminata con tutti i suoi dati.
- Un facilitatore (probabilmente chi ha comprato il gioco) introduce e spiega. È un ruolo al tavolo: l'app non lo indica.
- Un narratore a turno, gli altri sono giocatori. Il party indaga insieme.
- L'ordine dei narratori è libero: tutti, due che si alternano, anche uno solo (da disincentivare).
- Il narratore sa solo che cosa sta per essere esplorato e teorizza come gli altri.
- Il personaggio del narratore esiste nella fiction, ma interviene solo in emergenza, secondo regole molto stringenti.

### Aperto
- Quando cambia il narratore. Proposta: a fine landmark (viaggio di avvicinamento compreso).
- Personaggio del narratore "fuori fuoco": con il gruppo, ma non agisce, non viene colpito, non prende bottino.
- Regole di intervento. Proposta: lo chiamano i giocatori, in condizioni definite, una volta per landmark, con un prezzo.
- Come disincentivare il narratore unico.

## 3. Personaggi

### Deciso
- 48 personaggi pregenerati, i "Remnants". I giocatori li scelgono, non li creano.
- Sono tutti mezzosangue.
- **Ogni partecipante deve avere un personaggio, narratore compreso.** Il device condiviso non ne ha.
- La scelta avviene nella sessione 0 (sezione 4).
- Due partecipanti della stessa campagna non possono avere lo stesso personaggio.
- I remnant non scelti esistono nella regione (vivi, ostili o morti). Chi sostituisce un morto è qualcuno di cui si è già sentito parlare.
- Alla morte di un personaggio il giocatore ne sceglie un altro.
- Un personaggio morto o abbandonato non torna disponibile. Lo abbandona chi **esce** da solo dalla campagna.
- Torna invece disponibile se il Creatore rimuove il personaggio o il giocatore: è una correzione, non un abbandono.
- Il reset della campagna conserva i personaggi scelti.

### Scelta nell'app (deciso)
- Si sceglie da **Partecipanti**, toccando la propria riga, che mostra il nome del personaggio o "Senza personaggio".
- **Chi non ha un personaggio** trova bloccate Mappa e Scoperte: toccandole compare un pop-up che invita a sceglierlo, con un pulsante che porta alla scelta. Home, Profilo, Partecipanti e Altro restano accessibili.
- **Finché non tutti hanno un personaggio** il gruppo non si muove e non si esplora, nemmeno per il narratore. Non c'è un pulsante di avvio: quando l'ultimo sceglie, il gioco si sblocca.
- Due viste, selezionabili da un selettore che resta in alto scorrendo: **griglia** (mezzo busto, nome e riga di carattere) e **carosello** (figura intera, nome, stirpe e riga di carattere).
- I personaggi già presi restano visibili ma spenti, con l'etichetta "Scelto da…" o "Non disponibile".
- Si vede poco: immagine, nome, stirpe (non in griglia) e una riga di carattere. Niente che riveli il ruolo nella squadra.
- La conferma ("È il tuo personaggio?") mostra immagine, nome e stirpe e avverte che la scelta è definitiva. Segue una breve schermata di passaggio: "[nome], il tuo viaggio ha inizio…".
- Solo il **Creatore** può annullarla: rimuove un personaggio (anche il proprio) e permette di sceglierne un altro. La campagna non si resetta: si perdono solo i dati legati a quel personaggio.
- Per i Guest sceglie un altro partecipante a nome loro.
- Chi entra a campagna avviata, o resta senza personaggio, non interrompe un viaggio o un'esplorazione in corso: il blocco scatta alla mossa successiva.

### Immagini (deciso)
Una sola immagine per personaggio: figura intera, verticale 3:4, sfondo trasparente. Il mezzo busto è un ritaglio fatto dall'app. Quelle attuali sono provvisorie (12, ripetute sui 48) e vanno sostituite prima di mostrare il gioco fuori dal gruppo di test.

### Scheda personaggio
Dalla riga di un partecipante che ha già scelto si apre **Scheda del personaggio**: per ora è una pagina vuota, i contenuti si decideranno più avanti.

Dati alla scelta (proposta):
| Campo | Chi lo vede |
|---|---|
| Codice (fisso) | nessuno |
| Nome, immagine, stirpe, riga di carattere | tutti, alla scelta |
| Ruolo nella squadra (segreto) | nessuno, finché il gioco non lo rivela |

### Aperto
- Quali dati si perdono rimuovendo un personaggio.
- Cosa contiene la scheda, e chi può aprire quella degli altri (oggi tutti i partecipanti).
- Valori di gioco della scheda, legati al sistema di risoluzione.
- Se la morte sia reversibile.
- Rivelazioni personali. Proposta: legate a gruppi (stirpe o ruolo nella squadra), per contenere la scrittura.

## 4. Flusso di una sessione

### Sessione 0 (deciso)
Molto rapida: ci si trova, si definiscono gli aspetti fondamentali della partita, ognuno sceglie il personaggio e si inizia.

### Deciso
1. **Ripasso**: il narratore apre la mappa delle scoperte e la ripercorre con i giocatori.
2. **Viaggio** verso un punto della mappa.
3. **Lettura veloce** del landmark da parte del narratore.
4. **Esplorazione** del landmark: sfide e bottino.

## 5. Le due mappe

### Mappa del territorio (deciso)
- Point crawl.
- I punti stanno vicino a disegni o conformazioni del territorio che suggeriscono cosa si può trovare.
- Da lontano si conosce il tipo di landmark, non il contenuto.

### Mappa delle scoperte (deciso)
- Mappa concettuale sul modello del registro di Outer Wilds: è una mappa di piste, non un'enciclopedia.
- Aperta a tutti i giocatori. Si completa man mano che si esplora e, completa, restituisce il quadro della lore.
- Raccoglie rivelazioni, scoperte e luoghi esplorati.

**Tre livelli**
| Livello | Cos'è |
|---|---|
| Mistero | una grande domanda, con un suo colore |
| Nodo | un soggetto del mistero (persona, evento, oggetto, luogo) |
| Frammento | ciò che si trova giocando |

- La descrizione di un oggetto **è** il frammento: non c'è un secondo testo da sbloccare.
- Un frammento appartiene a **un solo nodo** e può **citarne** altri. Un nodo raccoglie più frammenti, anche da oggetti diversi.
- Un mistero è completo quando si hanno tutti i frammenti di tutti i suoi nodi.
- Stati del nodo: **citato** (mostra "?", non il nome), **parziale** (ha almeno un frammento, compare il nome), **completo**.
- Non si mostra quanti frammenti mancano: solo "c'è ancora qualcosa da scoprire".
- I collegamenti nascono dalle citazioni scritte dall'autore e li disegna l'app. L'app **non scrive mai conclusioni**: l'interpretazione resta al tavolo.
- Ogni frammento deve reggere letto in qualsiasi ordine: luoghi e bottini si pescano.

**Sintassi delle citazioni**
- Il nodo del frammento si indica nella colonna "Nodo" del foglio, non nel testo.
- Le citazioni si scrivono nel testo: `[[CODICE-NODO|parole che il giocatore legge]]`, per esempio `[[N-CORONA|il serto di ossa]]`.
- Lo stesso nodo si può citare con parole diverse, anche senza nominarlo. Il codice non cambia.
- Dove si legge l'oggetto il testo appare pulito. Nelle Scoperte le parole che citano sono evidenziate e portano al nodo.

**Nel foglio dei contenuti**
- Schede "Misteri" (codice, nome, colore) e "Nodi" (codice, mistero, nome).
- Colonna "Nodo" su Bottino e sui Ritrovamenti che portano lore (solo rari e non comuni). Il frammento si sblocca quando il gruppo prende l'oggetto.
- L'importazione segnala codici inesistenti, parentesi rotte e nodi senza nessun frammento.

### Scoperte (aperto)
- Se una singola campagna debba poter completare la mappa al 100%.
- Quanti e quali misteri. Proposta: 4 o 5 (i Remnants, il regicidio, i cicli e i re bestia, l'altopiano e le sue stirpi).
- Fonti oltre a bottino e Ritrovamenti. Proposta: descrizioni dei luoghi e ricordi alla pietra.
- Vista su telefono. Proposta: una vista per mistero, poi il dettaglio del nodo.
- Ripasso. Proposta: si apre dalle novità dell'ultima sessione.
- Per il test. Proposta: un solo mistero, 5-6 nodi, circa 12 frammenti.

### Viaggio (deciso)
Base di partenza: il sistema di viaggio di Cairn seconda edizione, adattato.
- Si parte dall'hub o da un landmark. All'arrivo compaiono i landmark circostanti in vista.
- I punti sono collegati da **percorsi** (strade, sentieri, fiumi, passaggi). Alcuni luoghi non hanno percorsi (più turni e rischi) o richiedono informazioni ottenute in gioco.
- **Sulla web app** la meta la sceglie il narratore, dopo averne discusso al tavolo. Il gruppo si muove di un punto alla volta (landmark o crocevia). Le regole di spostamento sono in sezione 13.
- **Fase di Viaggio nell'app**: quando il narratore muove il gruppo, l'app di giocatori e narratore si blocca sulla schermata di viaggio (destinazione, turno in corso); il device condiviso resta sulla mappa. A ogni turno il narratore vede il meteo, può pescare un incontro oppure passare avanti senza; all'ultimo raggiunge la destinazione. Il meteo è una frase legata alla regione di arrivo, e i giocatori la vedono quando il narratore pesca l'incontro. Narratore e Creatore possono interrompere il viaggio: il gruppo resta dov'era e il tempo non avanza. La schermata indica se il turno è di mattina, pomeriggio o notte; il conto prosegue da un viaggio all'altro e riparte col reset. Le azioni di turno non sono ancora nell'app. Gli incontri li vede solo il narratore. Per ora il meteo si pesca a ogni turno, senza estremi, e gli incontri sono segnaposto.
- Il tempo si misura in **turni di viaggio**: 3 al giorno da circa 8 ore (mattina, pomeriggio, notte). Terreno difficile e mancanza di sentieri aumentano i turni.
- Meteo a inizio giornata. In ogni turno si sceglie un'azione (viaggiare, esplorare i dintorni, foraggiare, accamparsi) e si ha **un evento**.
- Gli eventi (incontri, tracce, cambi ambientali, presagi) sono legati alla **regione** o bioma: una riserva per ogni area.
- La durata non ha un costo proprio: più turni significano più tiri e complicazioni.

### Viaggio (aperto)
- Conseguenze: legate a tiri falliti, mancanza di provviste, eventi e meteo avverso; anche viaggio notturno e mancato riposo. Da definire.
- Consumo delle provviste e beneficio dell'accamparsi.
- Numero di eventi per turno, da rivedere dopo il playtest.

## 6. Landmark

### Deciso
- Tutti scritti a mano, con molto spazio per il narratore e strumenti di casualità.
- Divisi per categoria (rovine, dungeon, caverne, santuari, ecc.).
- Ogni punto della mappa è uno **slot** con le categorie di landmark ammesse, impostate dall'autore. Il landmark non ha un "terreno compatibile".
- L'app ne pesca uno a caso, tra le categorie ammesse dallo slot, **quando il punto diventa visibile** e mostra solo il testo "Da lontano". Il contenuto resta nascosto fino all'arrivo, anche al narratore.
- La profondità (1-3) indica quanto è grande il luogo e quante serate occupa (da 1 a 3). Il peso delle rivelazioni non dipende dalla profondità ma dal rango del bottino.
- Ogni landmark ha **un solo bottino**: l'oggetto con la rivelazione di lore più grande del luogo. Gli oggetti comuni e altri un po' più rari escono dai Ritrovamenti, e alcuni di loro hanno informazioni di lore.

### Scheda landmark
| Campo | Contenuto |
|---|---|
| Identità | nome, categoria, profondità |
| Radice | una sola: una cultura o una rivelazione; determina quali bottini si possono trovare |
| Da lontano | una riga, da leggere prima del viaggio |
| Descrizione | testo breve da leggere all'arrivo |
| Aree (3-5) | nel teatro della mente, senza mappe da preparare; l'ultima è legata ai Punti Sfida |
| Tensione | solo testo: dà al narratore il sapore di cosa può accadere se le cose si mettono male |
| Punti Sfida | totale dei PS del landmark |
| Mosse speciali | 3 mosse proprie del landmark, che si sbloccano a soglie di PS spesi |
| Incontri e Complicazioni | tabelle "blind": il narratore tira con un tocco |
| Ritrovamenti | tabella "blind" separata: oggetti comuni, non comuni e rari (vedi sotto) |
| Punti Ritrovamento | quanto il gruppo può raccogliere nel luogo |
| Bottino | uno solo: dove si trova; fisso o pescato al momento |

### Esplorazione nell'app
- Sul luogo in cui si trova, se il bottino non è stato preso, il narratore tocca il punto e avvia **Esplora**. L'Hub non si esplora.
- Il narratore vede la scheda del landmark (divisa in Racconto: All'arrivo, Tensione, aree; e Gioco: aree, mosse, bottino, incontri, ritrovamenti; al posto della profondità quante sessioni potrebbe impegnare; la radice non si vede); i giocatori una schermata bloccata che dice dove stanno esplorando; il device condiviso resta sulla mappa.
- Narratore e Creatore possono interrompere e riprendere in seguito.
- Il narratore genera incontri e ritrovamenti dal pannello in basso, dove vede anche i Punti Ritrovamento rimasti. Gli incontri si possono ripescare (anche quelli di viaggio) e a ogni avvio dell'esplorazione la loro lista è vuota. Per i ritrovamenti vedi sotto.
- Se il landmark non ha un bottino fisso, il narratore lo pesca al momento (reliquia o chiave con la sua radice); può ripescarlo finché il gruppo non lo prende. L'estrazione è salvata nella campagna e non si ripete altrove.
- Prendere il bottino chiude l'esplorazione, e i Punti Ritrovamento avanzati si perdono: la conferma lo dice.
- Il bottino è uno e sta fuori dai Punti Ritrovamento. I Remnants ne percepiscono la presenza senza sapere dove sia: all'inizio dell'esplorazione la schermata dei giocatori lo dice (se non è già stato preso).
- Contenuti attuali: segnaposto. Non ci sono ancora narratore di turno per landmark né turni di esplorazione.

### Ritrovamenti (deciso)
- Tre rarità: **comune** (costa 1), **non comune** (2), **raro** (3).
- Ogni landmark ha i suoi **Punti Ritrovamento** (es. 6; nel test 4). Si scalano quando il gruppo prende (o, per ora, lascia) un oggetto, si salvano tra una serata e l'altra e li vede solo il narratore.
- La pesca segue percentuali per rarità (base: 70 comune, 25 non comune, 5 raro) ed esclude ciò che costa più dei punti rimasti. A zero non si pesca.
- Il narratore ha **un solo nuovo tiro** per ogni ritrovamento. Il risultato resta finché non viene preso o lasciato, anche interrompendo l'esplorazione.
- Prima della presa il narratore legge solo **nome e descrizione breve** (aspetto o uso, senza lore).
- **"Il gruppo lo prende"**: il testo completo compare a tutti, i punti scalano e l'oggetto finisce nel Diario.
- Solo i rari e i non comuni **possono** portare lore. Quelli con lore, una volta presi, non escono più nella campagna; gli altri possono ripetersi.

### Punti Sfida (PS)
- Ogni landmark ha dei PS, che il **narratore di turno** spende in mosse contro il gruppo.
- **L'ultima area, con il bottino del luogo, si apre solo quando i PS sono esauriti.** Vale sempre, che il bottino sia fisso o pescato.
- Le conseguenze di una prova fallita sono **gratuite**: i PS comprano solo minacce nuove.
- **Mosse base**, uguali per tutti i landmark (costi indicativi): 1 PS ostacolo con prova; 2 PS tiro su Incontri e Complicazioni; 3 PS complicazione inattesa.
- **Mosse speciali**: 3, scritte per ogni landmark. Si sbloccano dopo aver speso circa il 30%, 50% e 70% dei PS. Per ora costano 1 PS anche se hanno molto impatto.
- Nessun minimo di spesa: il narratore si giostra come preferisce. Più PS significa un luogo più duro e più lungo.
- I PS rimasti si conservano tra una serata e l'altra (per ora li annota il narratore) e sono **nascosti ai giocatori**.
- Nell'app le mosse sono un elenco di promemoria e la scheda mostra il totale dei PS; il conto lo tiene il narratore.

### Aperto
- **Che cosa succede se il gruppo fugge o ignora il landmark con PS ancora da spendere** (restano lì ad aspettare, o il luogo cresce).
- Soglie e costo delle mosse speciali sono provvisori, da provare nel playtest.
- Se una mossa speciale si possa usare più di una volta.
- Come arrotondare le soglie (proposta: per eccesso; con 8 PS dopo 3, 4 e 6).
- Etichette (regione, prerequisiti) e pesca senza ripetizioni.
- Pochi landmark fissi, fuori dalla pesca, per le rivelazioni decisive.
- Regola proposta: il narratore aggiunge colore, mai fatti sul mondo.
- Lasciare un ritrovamento pescato: nell'app, in via **provvisoria**, "Lascia" scarta l'oggetto al costo di 1 Punto Ritrovamento (altrimenti si aggira il limite del nuovo tiro). Da confermare nel playtest.
- Ogni area indica "porta a"; i risultati delle tabelle vengono salvati.

## 7. Bottino e rivelazioni

### Deciso
- Il bottino rivela verità sulla lore (non sulla trama) che spingono ad agire e a scegliere la tappa successiva.
- Frammenti alla FromSoftware. Esempio: «Spada di ferro. Una spada comune di fattura umana diffusasi nel periodo delle "Guerre antiche".»
- Divisione provvisoria del bottino: **reliquia** (porta un frammento di verità), **chiave** (apre un luogo, un ricordo o una rivelazione). Gli altri oggetti non sono bottino: escono dai Ritrovamenti; solo i rari e i non comuni possono portare lore.
- Il nome "bottino" è provvisorio.

- Ogni landmark ha un solo bottino: **fisso** nella sua scheda, oppure pescato al momento in base alla radice. Non ci sono bottini secondari.
- La **Radice** è la categoria del bottino e usa gli stessi valori dei landmark (culture o rivelazioni): è ciò che abbina un bottino al luogo in cui si può trovare. Un landmark ha una sola radice, un bottino può averne più di una.
- Ogni bottino ha un **rango** nascosto: serve all'autore e all'app. Né il narratore né i giocatori lo vedono.

### Aperto
- Rivelazione a strati, con soglie, per non svelare il segreto centrale troppo presto.
- Un landmark con un bottino fisso di rango alto viene pescato solo dopo la soglia corrispondente.
- Pesca senza ripetizioni; i bottini fissi restano fuori dalla riserva casuale.
- Le chiavi indispensabili non dipendono solo dal caso.
- Ogni frammento deve reggere letto in qualsiasi ordine.

## 8. Hub, pietra e risorse

### Deciso
- I personaggi raggiungono un hub dove un PNG li riunisce e li avvia.
- Nell'hub c'è una **pietra** con incisioni magiche (riferimento: le pietre della faglia di Dragon's Dogma) e 48 stelle, una per Remnant.
- Una stella si illumina solo quando il suo Remnant è vicino alla pietra. Per il resto è tutto anonimo e non preannuncia nulla.
- Toccando la pietra e offrendo materiali, i Remnants recuperano ricordi. Per i ricordi servono solo i materiali.
- Due risorse fisiche, da cercare in esplorazione: **materiale raro** per i ricordi, **materiale comune** per il resto.

### Aperto
- Hub e PNG da definire.
- Se alla pietra si avanza anche nelle capacità.
- Poche altre pietre nascoste in altri punti della mappa, come altri hub, raggiungibili con teletrasporto o viaggi nella faglia (idea).
- PNG erranti speciali per compravendite (probabilmente senza villaggi né città).
- Proposta: risorse del gruppo, non del singolo.
- Meccanica del ricordo (accantonata). Ipotesi: i giocatori narrano il ricordo collegando le rivelazioni, con un'immagine di partenza fornita dall'app.

## 9. Ambientazione

### Noto ai partecipanti (deciso)
- Dark fantasy medievale, low magic. Umani e mezzosangue (umanoidi ibridati con antiche stirpi dimenticate).
- I remnants si risvegliano in una regione mai vista, con ricordi frammentati.
- La regione è un altopiano antichissimo, prima inaccessibile (come il monte Olimpo o le Forbidden Lands di Shadow of the Colossus), che custodisce la storia più profonda del mondo.
- Spinta iniziale: sopravvivere, capire chi sono e perché sono lì, tornare indietro.
- Un elemento di lore (profezia, pietra incisa o altro) suggerisce che collaborare è fondamentale e che ce ne sono 48 sparsi nella regione.
- Un tatuaggio sulle mani permette di carpire la storia di ciò che si tocca e li rende speciali.

### Segreto
- I 48 erano una squadra di sicari riunita da un misterioso condottiero per uccidere il re bestia che governava il ciclo attuale.
- Probabilmente l'atto, proibito, è riuscito: ha stravolto il mondo e li ha portati lì senza memoria.
- Il gioco lo svela ricostruendo cosmogonia, storia e lore.
- La campagna può finire con le verità o con l'incontro con determinate entità.

### Aperto
- Nome del mondo.

## 10. Web app e dispositivi

### Deciso
- L'app è necessaria, registra gli avanzamenti e raccoglie le schede dei personaggi.
- Le azioni importanti le potrà fare solo il narratore.
- L'app sa chi è il narratore e gli mostra una vista diversa.
- **Muovere il gruppo**: solo il narratore, con conferma.
- **Reset dei dati della campagna**: il narratore o il Creatore, con conferma. Si perde tutto ciò che è stato scoperto o assegnato (luoghi, aree aperte, tiri, bottino); restano campagna, partecipanti e narratore.
- **Eliminare la campagna**: solo il Creatore.
- Ogni dato di gioco (pescate, stato della mappa, traguardi) è salvato e legato alla campagna.
- **Diario**, in "Altro", visibile a tutti: il racconto del gruppo, con data e ora. Luoghi raggiunti, ritrovamenti e bottini (toccabili per rileggere il testo), nodi scoperti, morti e cambi di personaggio. Mai PS o Punti Ritrovamento. Il reset lo cancella. Si potrà estendere ad altre informazioni. È distinto dalla cronologia tecnica (chi ha cambiato cosa). In "Altro" si vedono le ultime 10 voci, dalla più recente, con "Vedi tutti" per il resto. Ogni nuova voce fa comparire a tutti un avviso in alto a sinistra. Un nodo solo citato compare come pista senza nome. La morte di un personaggio non c'è ancora: oggi i cambi di personaggio sono scelta, rimozione e uscita dalla campagna.
- In presenza: basta lo smartphone del narratore; consigliato un dispositivo condiviso per la mappa. I giocatori possono usare schede cartacee.

### Aperto
- Chi può fare le altre azioni: da definire con la parte di gioco (supera l'idea di permessi uguali per tutti).
- Oggi chiunque abbia un account può nominarsi narratore, e quindi muovere il gruppo e resettare la campagna.
- Uso offline con sincronizzazione.
- Cronologia delle modifiche e annullamento.

## 11. Primo playtest

### Obiettivo
Il prima possibile, anche grezzo. Verificare:
- il narratore riesce a condurre leggendo l'app?
- i giocatori ritrovano e collegano le rivelazioni?
- la mappa fa venire voglia di scegliere dove andare?

Personaggi casuali e sistema fantasy generico.

### Contenuti minimi
- 1 hub, 1 mappa con 8 landmark più il punto di risveglio (sezione 13).
- Landmark brevi: almeno quanti i punti della mappa, più qualcuno per variare la pesca (ogni punto in vista ne occupa uno).
- 10-12 bottini, di cui 5-6 reliquie che si richiamano.

### App minima
- Accedere via email, creare una campagna ed entrare con un codice.
- Scegliere il narratore.
- Mappa a punti: noti, raggiunti, esplorati.
- Pesca del landmark quando il punto diventa visibile.
- Vista narratore, un'area alla volta, con rivelazione del bottino.
- Mappa delle scoperte condivisa (versione semplice).
- Pietra nell'hub: importante, portata nel test da definire.

### Svolgimento
3-4 persone, circa 3 ore, due landmark con cambio di narratore. L'autore osserva e non gioca, perché conosce i contenuti.

### Prossimi passi
1. Chiudere i punti aperti sui Punti Sfida.
2. Approfondire l'oggetto nell'hub.
3. Scrivere i contenuti di test.
4. Costruire l'app (chat tecnica).
5. Prova a secco, poi playtest.

## 12. Struttura della campagna e accesso (confermata, aggiornata il 27 dicembre)

Riferimento per la chat tecnica. Descrive cosa esiste nel gioco, non come realizzarlo.
La mappa è nell'app in versione di prova. Pesca dei landmark, scoperte, sessioni, risorse, cronologia e procedura di viaggio (turni, meteo, eventi) non ci sono ancora. La scelta dei personaggi è completa (scelta, rimozione, blocchi di mappa e movimento, come in sezione 3); nomi, stirpi, righe di carattere, ruoli e immagini sono ancora di prova, la scheda è vuota e la morte di un personaggio non c'è ancora.

### Contenuti (scritti dall'autore, uguali per tutte le campagne)
- 48 Remnants, landmark, bottini, tabelle, ricordi, mappa di base.

### Campagna (lo stato di un gruppo)
- **Campagna**: nome, codice di accesso.
  - **Partecipanti** (3-6): nickname, oppure nome per i Guest. Il Creatore della campagna è l'unico che può eliminarla e rimuovere giocatori.
    - **Personaggio attivo**: uno per partecipante. I precedenti restano in archivio (morti o abbandonati).
  - **Posizione del gruppo**, **luoghi già toccati** e **parti di mappa scoperte**.
  - **Tutorial**: se si è scelto di giocare il Risveglio.
  - **Narratore di turno**: uno dei partecipanti, sempre presente (all'inizio il Creatore), modificabile in qualsiasi momento.
  - **Sessioni**: data, presenti.
  - **Mappa del territorio**: punti nascosti, visibili, raggiunti, esplorati.
  - **Landmark pescati**: quale, in quale punto, narratore, stato, PS rimasti, mosse speciali sbloccate, risultati delle tabelle.
  - **Bottini trovati**: quale, dove, chi lo ha.
  - **Mappa delle scoperte**: voci e collegamenti.
  - **Risorse**: materiale comune e raro.
  - **Cronologia**: chi ha cambiato cosa.

### Accesso
- Ogni giocatore accede con la propria email e un codice ricevuto per posta, senza password. L'accesso dura 30 giorni.
- Il **nickname** è unico in tutta l'app, si sceglie alla prima campagna, vale per tutte e si può cambiare dal Profilo.
- Si entra in una campagna con il suo codice. In home ci sono le campagne create o a cui si partecipa.
- Un **Guest** è un partecipante senza dispositivo: lo aggiunge un membro della campagna.
- Il **device condiviso** si collega con il solo codice, senza email né nickname. È un giocatore neutro: non conta nei partecipanti, non può essere narratore e per ora mostra soltanto. Uno per campagna; i membri possono scollegarlo.

### Sezioni della campagna
- **Partecipanti**: codice, elenco, personaggio di ciascuno e scelta, narratore di turno, chi è online in quel momento.
- **Mappa**: vista di prova della sezione 13, che si scopre esplorando. Movimento e informazioni sui luoghi seguono le regole della sezione 13.
- **Scoperte**: interfaccia ancora vuota; misteri, nodi, frammenti e stato per campagna sono già a database.
- **Altro**: Diario (tutti), reset dei dati (Narratore e Creatore) ed eliminazione della campagna (Creatore).

### Viste
| Vista | Vede |
|---|---|
| Giocatore | mappa, scoperte, proprio personaggio |
| Narratore | quanto sopra, più il landmark in corso area per area |
| Device condiviso | mappa, scoperte e Diario |

### Nota per la chat tecnica
Il repository è pubblico: i contenuti riservati al narratore non dovrebbero stare nei file del sito.

## 13. Mappa di prova

Test sulla parte centrale della mappa. L'autore fornisce l'immagine intera: l'app la mostra tutta, anche se le zone remote sono vuote. Landmark e percorsi sono esattamente questi anche sulla mappa intera.

Coordinate in percentuale dell'immagine intera (larghezza / altezza, origine in alto a sinistra; immagine di riferimento 1426 x 1102 px).

### Regole (deciso)
- Percorsi a linee spezzate, con **crocevia** che dividono le strade. Al crocevia il gruppo può cambiare meta. Il crocevia non è un landmark.
- I turni si indicano sul singolo tratto.
- Tre tipi di tratto: **sentiero** (linea continua), **difficile** (tratteggiata), **senza percorso** (puntinata: la traversata più dura e pericolosa, senza sentieri conosciuti).
- Nella tabella eventi di ogni regione, una colonna **fuori sentiero**, più dura, per i tratti senza percorso.
- La visibilità è decisa dall'autore punto per punto e applicata dall'app. Anche alcuni crocevia possono rivelare landmark.
- Vedere un landmark e conoscere la strada per arrivarci sono cose distinte; per ora, nel test, compaiono insieme.
- Il **risveglio** è un landmark speciale e fisso, dove i personaggi compaiono; un solo tratto da 1 turno lo collega all'hub. Con quel breve viaggio farà da tutorial (da progettare). È l'unico tratto descritto nel manuale: introduce le meccaniche principali, compreso l'arrivo all'hub. Il tutorial è facoltativo: creando o resettando una campagna si sceglie se giocare il Risveglio o partire dall'hub.

### Partenza, movimento e informazioni (deciso)
- **Partenza**: creando o resettando una campagna l'app chiede se giocare il Risveglio. Se sì, il gruppo parte dal Risveglio; se no, dall'hub.
- **Raggiungibile**: un landmark o un crocevia è raggiungibile quando tra lui e il gruppo non c'è nient'altro, né landmark né crocevia. Il cambio di tratto sulla riva non conta come tappa.
- **La mappa si scopre esplorando.** All'inizio si vedono solo il terreno e le regioni. Un landmark compare quando si scorge dalla posizione del gruppo (tabella sotto) o è raggiungibile, **insieme a tutta la strada** che porta lì, crocevia compresi. È in questo momento che l'app lo pesca.
- Ciò che è comparso **resta per sempre**, salvato nella campagna. Il reset lo cancella. Ciò che non è mai comparso è nascosto del tutto.
- **Segni sul landmark**: occhio in alto a sinistra = visto ma mai visitato (sparisce quando il gruppo ci arriva); doppia spunta in alto a destra = trovato il bottino. Nessun segno = visitato.
- In futuro alcuni landmark potrebbero comparire senza che se ne conosca la strada (non per il test).
- Percorsi e punti raggiungibili sono **rossi**, tutto il resto è nero.
- Il gruppo si muove solo verso un punto raggiungibile, con "Muovi il gruppo" nel pop-up. Il narratore vede quei punti più grandi e animati; i giocatori leggono che solo il narratore può muovere.
- **Landmark scoperto e mai toccato**: si vedono categoria ("Rovina in lontananza…") e "Da lontano", non il nome.
- **Landmark già toccato** (il gruppo ci è arrivato): resta fissato nella campagna; si leggono nome e "Da lontano".
- Il pop-up di un landmark scoperto si apre sempre, anche se non è raggiungibile.
- **Crocevia**: titolo generico "Crocevia", senza "Da lontano". Se non è raggiungibile non si apre nulla.
- Risveglio e hub risultano sempre già toccati.

### Punti
Ogni punto è uno slot: nella mappa di prova la colonna Tipo è la categoria ammessa.

| Punto | Tipo | Posizione | Regione |
|---|---|---|---|
| Risveglio | risveglio (speciale) | 37.5 / 60.6 | C |
| Hub | hub | 41.4 / 60.3 | C |
| L1 | rovina | 38.9 / 41.9 | B |
| L2 | caverna | 54.9 / 35.5 | B |
| L3 | santuario | 51.5 / 53.5 | C |
| L4 | caverna | 33.0 / 52.1 | A |
| L5 | rovina | 28.4 / 36.3 | A |
| L6 | santuario | 36.1 / 70.3 | C |
| L7 | caverna | 50.5 / 75.1 | C |
| L8 | rovina | 65.9 / 65.3 | C |
| Crocevia 1 | crocevia | 39.3 / 52.1 | C |
| Crocevia 2 | crocevia | 45.6 / 42.2 | B |
| Crocevia 3 | crocevia | 43.1 / 69.1 | C |
| Riva | cambio di tratto sulla riva | 54.5 / 55.6 | C |

### Tratti
| Tratto | Tipo | Turni | Punti intermedi |
|---|---|---|---|
| Hub - Crocevia 1 | sentiero | 1 | (40.5 / 56.2) |
| Crocevia 1 - L1 | sentiero | 1 | (38.2 / 47.1) |
| Crocevia 1 - L4 | difficile | 1 | (36.5 / 53.7) |
| L1 - Crocevia 2 | sentiero | 1 | (42.1 / 43.5) |
| Crocevia 2 - L2 | difficile | 1 | (48.4 / 39.2), (52.0 / 38.1) |
| Crocevia 2 - L3 | difficile | 1 | (48.0 / 44.9), (50.6 / 49.0) |
| L1 - L5 | difficile | 2 | (35.1 / 39.7), (31.6 / 39.2) |
| L4 - L5 | difficile | 3 | (31.9 / 46.7), (29.3 / 42.6) |
| Hub - Crocevia 3 | sentiero | 1 | (42.9 / 64.8) |
| Crocevia 3 - L6 | sentiero | 1 | (39.6 / 68.6) |
| Crocevia 3 - L7 | sentiero | 1 | (45.9 / 73.0) |
| L7 - L8 | difficile | 2 | (56.1 / 72.1), (60.3 / 68.4) |
| Hub - L3 | senza percorso | 2 | (45.2 / 59.4), (48.7 / 55.8) |
| L3 - Riva | senza percorso | 1 | - |
| Riva - L8 | sentiero | 1 | (56.1 / 56.7), (61.0 / 60.6) |
| Risveglio - Hub | sentiero | 1 | - |

### Regioni (nomi e confini provvisori)
| Regione | Vertici del confine |
|---|---|
| A · Selve d'occidente | (21.0 / 27.2), (36.5 / 27.2), (37.5 / 47.1), (36.8 / 58.0), (33.0 / 63.5), (21.0 / 65.3) |
| B · Alte valli | (36.5 / 27.2), (63.1 / 27.2), (61.7 / 43.5), (54.7 / 48.5), (44.9 / 49.4), (37.5 / 47.1) |
| C · Piana degli Specchi | (21.0 / 65.3), (33.0 / 63.5), (36.8 / 58.0), (37.5 / 47.1), (44.9 / 49.4), (54.7 / 48.5), (61.7 / 43.5), (63.1 / 27.2), (75.7 / 27.2), (75.7 / 80.7), (21.0 / 80.7) |

### Visibilità
Cosa si scorge da ogni punto. Applicata nell'app; i valori si possono cambiare. Ai luoghi in tabella si aggiungono sempre quelli raggiungibili.

| Da | Si vedono |
|---|---|
| Risveglio | nessun landmark, solo l'hub |
| Hub | L1, L4, L6 |
| L1 | L2, L4, L5 |
| L2 | L1, L3 |
| L3 | L2, L8 |
| L4 | L1 |
| L5 | L1 |
| L6 | L7 |
| L7 | L6, L8 |
| L8 | L3, L7 |

### Aperto
- Cosa si vede da un crocevia, oltre ai luoghi raggiungibili.
- Quali crocevia rivelano landmark, e quali.
- Nessun percorso segreto in questa versione: il tipo resta disponibile per il futuro.
- Versione finale della mappa (la regione dovrebbe essere un altopiano chiuso) e licenza dell'immagine.
