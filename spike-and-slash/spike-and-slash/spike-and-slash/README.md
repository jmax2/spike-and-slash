# Spike and Slash

Prototipo (step 1-9 del piano): arena, giocatore, palla con macchina a stati ed eventi, HUD, nemici, girone a 3 partite con ondate, punteggio, perk a scelta e boss finale.
Testato con Godot 4.3.

## Come aprirlo
1. Apri Godot 4.3 o successivo, "Importa" e seleziona `project.godot`.
2. Premi F5 per avviare.

## Comandi
| Azione | Tasti |
|---|---|
| Muovi | A / D (o frecce) |
| Salta (premilo ancora in aria: doppio salto) | W / Spazio / freccia su |
| Colpisci | J / X: a terra alza la palla, in aria schiaccia |
| Richiama la palla | K / C |
| Scatto (poi un attimo lento e senza colpi) | L / Maiusc |
| Scendi da una piattaforma | S / freccia giu' |
| Pausa, regole, riavvia, esci | Esc / P |
| Scegli ruolo o perk | frecce (o A/D) + INVIO/Spazio, oppure 1 / 2 / 3, oppure clic |
| Prossima partita (schermata di fine partita) | INVIO |
| Riavvia (game over o girone finito) | R |
| Mostra/nascondi HUD di debug | F1 |
| Sblocca tutti i ruoli (solo prove, schermata ruolo) | F2 |

**Menu di pausa (Esc):** Riprendi, Ricomincia, Regole e comandi (testo scorrevole), Apri cartella dei log, Esci dal gioco. Si usa con frecce + INVIO o col mouse. Il menu mostra anche il percorso della cartella dei salvataggi, dove si trova `playtest.csv`.
Se lanciando dal tasto Run di Godot non vedi la finestra con la X, usa "Esci dal gioco" nel menu, oppure il tasto Stop dell'editor (F8).

## Come provarlo
1. Avvicinati alla palla e premi J: la alza (rally 1).
2. Salta e premi J quando la palla scende vicino a te: schiacciata (rally 2, danno x1.25).
3. Guarda l'HUD: il contatore RALLY sale a ogni colpo in aria. Se la palla tocca terra il rally si azzera. Con F1 vedi anche stato, rimbalzi e danno corrente.

## Struttura
```
scenes/main.tscn          scena principale (solo lo script)
scripts/main.gd           costruisce arena, player, palla, HUD
scripts/core/events.gd    autoload "Events": bus dei segnali
scripts/core/input_setup.gd  azioni di input registrate da codice
scripts/ball/ball.gd      fisica manuale + FSM (REST, IN_FLIGHT, GROUND)
scripts/player/player.gd  movimento, salto, colpo, richiamo
scripts/enemies/dummy.gd  bersaglio base con HP (classe madre dei nemici)
scripts/enemies/runner.gd nemico che corre verso il giocatore
scripts/enemies/boss.gd   boss del girone (macchina a stati)
scripts/enemies/projectile.gd  palle lanciate dal boss
scripts/run/run_controller.gd  girone: ondate, punteggio, flusso tra le partite
scripts/perks/perk_manager.gd  motore dei perk (statistiche e trigger)
scripts/fx/burst_fx.gd    effetto visivo dell'esplosione
data/perks.json           definizione dei perk
data/roles.json           definizione dei ruoli e condizioni di sblocco
scripts/meta/save_game.gd salvataggio (user://save.json)
scripts/meta/role_db.gd   lettura ruoli e controllo sblocchi
docs/GDD.md               game design document (documento vivo)
scripts/ui/hud.gd         HUD definitivo + schermate
scripts/ui/debug_hud.gd   HUD di debug (F1)
```

## Modello di danno (in ball.gd)
`danno = BASE_DAMAGE * (1 + 0.25 * (rally - 1)) * 0.6 ^ rimbalzi`

- Un colpo azzera i rimbalzi e, se la palla era in volo, aumenta il rally.
- Toccare il pavimento azzera il rally. Muri e soffitto no.
- Tutti i valori sono costanti in cima a `ball.gd` e `player.gd`: modificali per il bilanciamento.

## Step 4: bersagli con HP
- `Dummy` e' la classe base: HP, barra, numeri di danno, cooldown di 0,2 s tra due colpi della palla.
- La palla attraversa i bersagli senza deviare (scelta provvisoria).

## Step 5-6: HUD, nemico, game over
- HUD: barra HP (alto a sinistra), RALLY e moltiplicatore (in alto nell'arena), stato della partita con punti (alto a destra), barra del richiamo (in basso) e anello pulsante sulla palla quando e' ferma.
- `Runner`: 30 HP, corre verso il giocatore a 110 px/s, 15 di danno al contatto. Muore e sparisce.
- Il giocatore ha 100 HP, 1 s di invulnerabilita' dopo un colpo (lampeggia) e un breve knockback.
- A 0 HP: game over, gioco in pausa, R riavvia.
- Nuovi segnali in `Events`: `player_hp_changed`, `player_died`.

## Step 7: girone a 3 partite
- `RunController` gestisce il flusso: partita = stanza a ondate, si vince quando le ondate sono finite e non restano nemici.
- Ondate (nemici per ondata): partita 1 = 3 + 4, partita 2 = 4 + 6, partita 3 = 5 + 7 + boss. Modificabile in `RunController.ROOMS` (la stringa `"boss"` indica l'ondata del boss).
- Ogni partita i Runner sono il 10% piu' veloci.
- Punti: `100 * moltiplicatore del rally` per ogni kill (rally 3 = 150). A fine partita: +300 e +2 per ogni HP residuo.
- Dopo ogni partita: riepilogo, INVIO, scelta di un perk, +25 HP di recupero e si riparte.
- Fine girone: tabella dei punteggi e classifica ORO (6000+), ARGENTO (4500+), BRONZO. Soglie in `RunController`.
- Nuovo segnale in `Events`: `room_cleared`.

## Step 8: perk
La scelta e' a 3 carte (tasti 1-3): una prima della prima partita (`START_WITH_PERK` in `run_controller.gd`) e una dopo ogni partita vinta. Un perk gia' posseduto torna come "Livello N -> N+1" fino al suo `max_stacks`. I perk non cambiano i punti.

I perk sono in `data/perks.json`. Ogni voce ha `id`, `name`, `desc`, `max_stacks` e almeno uno tra:
- `"stats"`: modificatori numerici, moltiplicati per i livelli e sommati. Statistiche disponibili: `damage_pct`, `rally_step`, `bounce_decay`, `recall_cooldown_pct`, `speed_pct`, `jump_pct`, `max_hp`, `hit_radius`, `spike_speed_pct`, `invuln_time`.
- `"trigger"`: un effetto lanciato da un evento. `event` puo' essere `ball_hit`, `ball_bounced` o `target_died`; `filter` (facoltativo) confronta valori come `kind`, `bounces`, `surface`, `last_hit`; `effect` puo' essere `burst` (danno ad area attorno alla palla: `radius`, `damage`) o `heal` (`amount`). I `params` sono moltiplicati per i livelli.

Esempio (Palla di Fuoco): al primo rimbalzo dopo una schiacciata la palla esplode.
```json
{"id": "fireball", "name": "Palla di Fuoco", "max_stacks": 3,
 "desc": "...",
 "trigger": {"event": "ball_bounced", "filter": {"bounces": 1, "last_hit": "spike"},
             "effect": "burst", "params": {"radius": 130, "damage": 12}}}
```
Un perk che usa solo statistiche e effetti esistenti si aggiunge senza toccare il codice. Una statistica nuova richiede di leggerla con `perks.bonus("nome")` dove serve; un effetto nuovo, un caso in `_apply_effect` di `perk_manager.gd`.

Gli 11 perk inclusi: Palla di Fuoco, Braccio pesante, Mani d'oro, Rimbalzo vivace, Richiamo rapido, Scarpe alate, Ginocchiere rinforzate, Presa ampia, Spirito di squadra, Servizio potente, Pelle dura.

Nota per l'export: se esporti il gioco, aggiungi `*.json` ai filtri di inclusione del preset, altrimenti `perks.json` non viene incluso.

## Step 9: boss "Il Muro Invalicabile"
E' l'ultima ondata della partita 3: si vince il girone sconfiggendolo (260 HP, +1000 punti). Barra HP grande in alto e banner "BOSS" prima dell'ingresso. Tutti i valori sono costanti in cima a `boss.gd`.

Dopo una camminata verso di te sceglie una mossa, mai la stessa due volte di fila:
- **MURO**: scudo azzurro per 2,2 s, la palla fa solo il 20% del danno. Meglio fare altro (o schivare).
- **CARICA**: 0,9 s di segnale rosso con freccia (direzione bloccata), poi scatto fino al bordo dell'arena (30 danni al contatto). Alla fine e' **STORDITO** per 1,1 s e subisce il 150% del danno: e' la finestra per colpirlo.
- **SERVIZIO** (solo fase 2): lancia due palle a parabola verso di te, una dopo l'altra. Si schivano muovendosi o saltando.

Sotto il 50% degli HP entra in fase 2 (barra rosa): tutto il 30% piu' veloce e compare il servizio. Il contatto col boss fa 15 danni. Lo scudo e lo stordimento valgono anche per le esplosioni dei perk.

## Step 10: ruoli e salvataggio
A inizio girone si sceglie il ruolo (1/2/3). Ogni ruolo e' una voce di `data/roles.json`: `id`, `name`, `desc`, `stats` (stesse statistiche dei perk, sommate a quelle dei perk), `unlock` (es. `{"type": "runs_completed", "value": 1}`) e `unlock_text`.

| Ruolo | Effetto | Sblocco |
|---|---|---|
| Schiacciatore | +25% danno, +10% velocita' palla, -20 HP | subito |
| Libero | +30 HP, richiamo -40%, +10% velocita', -15% danno | completa un girone |
| Centrale | +30 raggio colpo, +0,3 s invulnerabilita', +10% salto, -10% velocita' | girone con classifica ARGENTO o ORO |

Condizioni di sblocco: `default`, `runs_completed` (valore) e `best_rank` (BRONZO/ARGENTO/ORO). Il salvataggio e' `user://save.json` (ruoli sbloccati, gironi completati, record, ultima classifica, ultimo ruolo). Se il file manca o e' rovinato si riparte da zero. Per azzerare i progressi basta cancellarlo; F2 sblocca tutti i ruoli solo per le prove (non salva).

## Fase 0 (piano v2): giocabilita' e misure
- **`data/tuning.json`**: HP, invulnerabilita', raggio di colpo, danni e velocita' dei nemici, cura tra le partite, ondate (`rooms`). Una chiave mancante usa il valore nel codice. Cambia i numeri senza toccare gli script.
- **Aiuti all'ingresso**: raggio di colpo 70 -> 90; colpo premuto fino a 0,15 s prima che la palla sia a portata parte comunque; salto premuto fino a 0,12 s prima di atterrare; salto consentito fino a 0,10 s dopo aver lasciato il suolo.
- **Piu' facile all'inizio**: prima partita 2+3 nemici (era 3+4), runner un po' piu' lenti e con meno danno (10), cura tra le partite 35, invulnerabilita' 1,2 s.
- **Log di playtest**: a fine girone (completato, morto o abbandonato con R/chiusura) aggiunge una riga a `user://playtest.csv`: ruolo, esito, dove, punti, tempo, colpi riusciti e mancati, rally massimo, kill, danni subiti per fonte, causa di morte, perk.
  - Linux: `~/.local/share/godot/app_userdata/Spike and Slash/playtest.csv`
  - Windows: `%APPDATA%\Godot\app_userdata\Spike and Slash\playtest.csv`
  - macOS: `~/Library/Application Support/Godot/app_userdata/Spike and Slash/playtest.csv`
  - Riepilogo: `python3 tools/riepilogo_playtest.py percorso/playtest.csv`

## Fase 1 (piano v2): movimento e menu
- **Doppio salto**: un salto extra in aria (ricaricato atterrando), un po' piu' basso del primo. `air_jumps` e `air_jump_mult` in `data/tuning.json` (con `air_jumps` a 0 si disattiva).
- **Scatto** (L / Maiusc): corsa orizzontale di 0,16 s, anche in aria e senza gravita'. Poi 0,3 s di recupero: movimento al 35% e niente colpi (il personaggio diventa giallastro). Cooldown 1,4 s con barra "Scatto" nell'HUD. Il danno interrompe lo scatto. Valori: `dash_*` e `recovery_speed_mult`.
- **Menu e GUI**: pausa con Esc (`scripts/ui/pause_menu.gd`), scelte con frecce e mouse, carta evidenziata, suggerimento "Esc: pausa e regole" in alto.

## Fase 4 (piano v2): piattaforme
- Due piattaforme configurabili in `data/tuning.json` (`"platforms": [[x, y_superficie, larghezza], ...]`; lista vuota = arena piatta). Bassa a 130 px dal pavimento (serve il doppio salto), alta a 250 (solo dalla bassa).
- Giocatore: si attraversano da sotto, solide da sopra; S / freccia giu' per scendere (`drop_time`).
- Palla: stessa regola. Il rimbalzo su una piattaforma riduce il danno come gli altri ma non azzera il rally; se la palla si ferma sopra, il rally finisce. Rotolando oltre il bordo cade.
- Non fatti: colpo dall'alto piu' forte, nemici che saltano sulle piattaforme. Rischio da osservare nel playtest: stare sulla piattaforma alta e' un posto sicuro dai Runner.

## Limiti noti
- La palla rimbalza solo sui bordi dell'arena (niente piattaforme).
- Un solo tipo di nemico normale, un solo boss.
- Il bilanciamento di punti, ondate, soglie, perk e boss non e' stato provato giocando. Ho verificato il comportamento (mosse, danni, mira dei servizi) ma non quanto sia difficile o divertente.
- Con il boss i punti massimi del girone salgono: le soglie della classifica (ORO 6000, ARGENTO 4500) vanno riviste dopo qualche partita.
- Il riavvio con R non e' stato provato con la tastiera (solo il game over e la pausa).
- Salvataggio, sblocchi e schermata ruoli sono provati con test automatici e schermate, non a mano su piu' sessioni.

## Prossimi passi
I 10 step del piano sono completati. Idee per continuare: sezione Estensioni in `docs/GDD.md`.
