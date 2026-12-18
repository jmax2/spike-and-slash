# Spike and Slash - Game Design Document

Documento vivo, breve di proposito. Si aggiorna quando cambia una regola, non per ogni modifica al codice.
Ultimo aggiornamento: dopo lo step 10 (ruoli e salvataggio).

## 1. Visione
Hack 'n slash roguelike 2D con visuale laterale. Sei uno schiacciatore di pallavolo e la palla e' la tua arma: la schiacciata e' l'attacco. La palla rimbalza sui bordi dello schermo, quando si ferma resta li, e i colpi consecutivi in aria (rally) aumentano il danno.
Un solo creator, Godot 4.3, scope piccolo: un girone di 3 partite con boss finale.

## 2. Pilastri
1. **La palla e' l'arma.** Ogni decisione ruota attorno a dove sta la palla e a come tenerla in aria.
2. **Rally = rischio e ricompensa.** Piu' colpi senza toccare terra, piu' danno e punti. Se tocca terra si riparte.
3. **Run corte e leggibili.** Un girone dura pochi minuti; ogni scelta (ruolo, perk) si capisce a colpo d'occhio.
4. **Tutto guidato dai dati.** Perk, ruoli e ondate si cambiano da JSON/costanti, senza toccare la logica.

## 3. Ciclo di gioco
Scelta ruolo -> perk iniziale -> partita 1 (ondate) -> riepilogo -> perk -> partita 2 -> riepilogo -> perk -> partita 3 con boss -> classifica e sblocchi.
Sconfitta: HP a 0. Vittoria: sconfiggere il boss della partita 3.

## 4. Meccaniche
**Controlli:** A/D muovi, W/Spazio salta, J/X colpisci (a terra alza, in aria schiaccia), K/C richiama la palla (cooldown 3 s).
**Palla:** stati REST, IN_FLIGHT, GROUND. Rimbalza su pareti e soffitto senza azzerare il rally; il pavimento lo azzera.
**Danno:**
`10 x (1 + (0,25 + perk) x (rally - 1)) x decadimento^rimbalzi x (1 + danno%/100)`
con decadimento base 0,6 (+ perk, limitato tra 0,1 e 0,95). Primo colpo forte, rimbalzi che calano, nuovo colpo in aria che risale.
**Giocatore:** 100 HP base, invulnerabilita' 1 s dopo un danno, knockback.

## 5. Struttura del girone
| Partita | Ondate (nemici) | Note |
|---|---|---|
| 1 | 3, 4 | Runner base |
| 2 | 4, 6 | Runner +10% velocita' |
| 3 | 5, 7, boss | Boss "Il Muro Invalicabile" |
Tra le partite: +25 HP e scelta di un perk.

## 6. Ruoli (data/roles.json)
| Ruolo | Pro | Contro | Sblocco |
|---|---|---|---|
| Schiacciatore | +25% danno, +10% velocita' palla | -20 HP | subito |
| Libero | +30 HP, richiamo -40%, +10% velocita' | -15% danno | completa un girone |
| Centrale | +30 raggio colpo, +0,3 s invulnerabilita', +10% salto | -10% velocita' | classifica ARGENTO o ORO |

## 7. Perk (data/perks.json)
11 perk, due tipi: **stats** (bonus numerici sommati per livello) e **trigger** (effetto su evento: burst, heal).
Palla di fuoco, braccio pesante, mani d'oro, rimbalzo vivace, richiamo rapido, scarpe alate, ginocchiere, braccio lungo, spirito di squadra, potenza del servizio, pelle dura.
Nuovo perk = nuova voce JSON; serve codice solo per un nuovo effetto o una nuova statistica.

## 8. Nemici e boss
- **Runner:** 30 HP, corre verso il giocatore, 15 di danno al contatto.
- **Boss - Il Muro Invalicabile:** 260 HP. Stati: cammina, blocco (scudo, danno x0,2), carica, recupero (stordito, danno x1,5). Sotto il 50% HP: +30% velocita' e servizio (due palle a parabola).

## 9. Punteggio
Kill = 100 x moltiplicatore rally (boss 1000). Fine partita: +300 e +2 per ogni HP residuo. Classifica: ORO >= 6000, ARGENTO >= 4500, altrimenti BRONZO. Il punteggio non dipende dai perk, solo dal gioco.

## 10. Architettura tecnica
- Scene costruite da codice (`main.gd`), bus di segnali `Events` (autoload), input registrato da codice.
- `RunController` = flusso del girone; `PerkManager` = perk e statistiche (anche del ruolo); `Hud` = schermate e overlay.
- Salvataggio: `SaveGame` (user://save.json, tollerante a file mancanti o rovinati) e `RoleDB` (sblocchi).
- Test: script temporanei in Godot headless e con rendering (xvfb) con screenshot.

## 11. Da verificare / bilanciamento
- Nessun playtest umano: difficolta', soglie di classifica, valori dei perk e del boss sono stime.
- Il riavvio con R non e' stato provato con la tastiera reale.
- Le soglie ORO/ARGENTO vanno riviste dopo qualche partita.
- Nessun audio, nessuna animazione vera (solo forme disegnate).

## 12. Roadmap
Step 1-10 completati (palla, giocatore, bersagli, HUD, nemico, girone, perk, boss, ruoli e salvataggio).
Prossimo: playtest e bilanciamento, poi scegliere dalle estensioni.

## 13. Estensioni possibili
Ordinate per rapporto valore/costo per un solo creator.

**Basso costo, alto effetto**
1. **Game feel:** screen shake sulla schiacciata, hit stop di pochi frame, particelle, suoni. Cambia molto la sensazione dei colpi.
2. **Modificatori di run:** "massimo 3 perk", "niente richiamo", "nemici +50% HP". Rigiocabilita' quasi gratis, e la tua idea del vincolo sui potenziamenti diventa una sfida opzionale.
3. **Perk e sinergie:** nuovi perk per ruolo, rarita', perk che si potenziano a coppie.
4. **Statistiche e medaglie:** record per ruolo, obiettivi tipo "rally 10".

**Costo medio**
5. **Abilita' unica per ruolo:** Schiacciatore = super schiacciata caricata, Libero = tuffo che salva la palla, Centrale = muro che respinge i proiettili.
6. **Nuovi nemici:** volante (colpibile solo in aria), scudato (si rompe con un rimbalzo), lanciatore a distanza, nemico che ruba la palla.
7. **Piu' gironi/biomi:** palestra, spiaggia, stadio, ognuno con boss e una regola (vento che sposta la palla, sabbia che rallenta).
8. **Elementi di arena:** piattaforme, reti, bumper che deviano la palla.

**Costo alto**
9. **Meta-progressione:** negozio tra le run con valuta guadagnata, alberi di miglioramento.
10. **Modalita' a 2 giocatori** (cooperativa, palla condivisa).
11. **Controller, menu opzioni, rimappatura tasti e localizzazione**.
12. **Export e pubblicazione:** export Windows/Linux/Web; ricordare di includere `*.json` nei filtri di export per `data/`, altrimenti perk e ruoli non si caricano.

**Consiglio:** prima playtest e game feel (1), poi modificatori (2) e un'abilita' per ruolo (5). Sono le estensioni che rendono il gioco piu' divertente con meno codice.

---

# Piano v2 - dopo il primo playtest

## A. Cosa ha mostrato il playtest
Primo test (giocatore alla prima esperienza con la tastiera): riesce a chiudere solo un'ondata. Il segnale e' di **difficolta' d'ingresso**, non di mancanza di contenuti. Prima di aggiungere sistemi va resa giocabile la base. Il doppio salto aiuta ma da solo non basta: la causa va misurata (vedi Fase 0).

## B. Valutazione delle idee (obiettiva)
| Idea | Valore | Costo | Rischio | Decisione |
|---|---|---|---|---|
| Tuning e assist (hitbox piu' larga, input buffer, coyote time) | Alto | Basso | Nessuno | Fase 0 |
| Doppio salto | Medio-alto | Basso | Rende facili le schiacciate: ritoccare l'altezza | Fase 1 |
| Scatto/tuffo in aria con vulnerabilita' | Alto | Medio | Va leggibile; da fare dopo il doppio salto | Fase 1 |
| Parata perfetta (salvare la palla poco prima del pavimento) | Alto | Basso-medio | Finestra di tempo da tarare | Fase 2 |
| Drop dai nemici: cura, carica speciale, buff temporanei | Alto | Basso-medio | Sfrutta il motore dei perk gia' fatto | Fase 3 |
| Mossa speciale a carica | Alto | Medio | Una per ruolo, non tre insieme | Fase 3 |
| Piattaforme (una fissa + una attraversabile) | Medio-alto | Medio | La palla oggi rimbalza solo sui bordi: serve nuova collisione | Fase 4 |
| Nemico che interagisce con la palla (bloccatore) | Alto | Medio | Puo' confondere chi sta ancora imparando | Fase 5 |
| Ogni 3 colpi la palla cambia proprieta' | Medio | Basso | Serve un indicatore chiaro | Fase 6 |
| Una gimmick per arena | Medio | Medio | Solo dopo che le basi funzionano | Fase 7 |
| Compagni | Medio | Alto | Doppia IA, bilanciamento, confusione con ruoli | Rimandare |
| Equipaggiamenti | Medio | Medio-alto | Si sovrappone a ruoli e perk | Rimandare, forse unire ai perk |
| Perk permanenti "per la partita" | - | - | Gia' esistono come perk | Gia' fatto |
| Campo da pallavolo con rete e zone | Medio | Alto | Cambia tutta l'arena | Rimandare |

Nota sulle tue idee: i **drop** sono la migliore, perche' danno una ragione per cercare i kill e collegano cura, special e buff in un solo sistema. **Compagni ed equipaggiamenti** sono i piu' costosi e quelli che piu' facilmente fanno perdere il filo: meglio solo dopo che il gioco base e' divertente.

## C. Ordine di lavoro
Ogni fase e' piccola, si prova da sola e ha un criterio di successo.

**Fase 0 - Giocabilita' e misure. (IMPLEMENTATA, da provare a mano)**
- Costanti di tuning in un file dati (`data/tuning.json`): hitbox, HP, velocita' nemici, danno dei nemici.
- Input buffer (colpo premuto poco prima del contatto), coyote time (salto subito dopo aver lasciato il suolo), raggio di colpo piu' largo.
- Prima ondata piu' leggera (meno nemici, ingresso piu' lento).
- Log a fine partita (`user://playtest.csv`): ondata raggiunta, causa della morte, rally massimo, colpi riusciti/mancati, tempo. Cosi' decidiamo con numeri e non a sensazione.
- Successo: un giocatore alle prime armi chiude la partita 1 in pochi tentativi.

**Fase 1 - Movimento. (IMPLEMENTATA, da provare a mano)** Doppio salto; scatto (L) con 0,3 s di recupero lento e senza colpi. In piu': menu di pausa con regole, scelte con frecce e mouse.
**Fase 2 - Parata perfetta.** Colpire la palla a un'altezza minima dal pavimento conserva il rally e da' punti extra.
**Fase 3 - Drop e special.** Nemici lasciano cura, carica speciale o buff temporaneo (durata a tempo o a ondata). Barra special che si riempie con rally e drop; una mossa per ruolo, iniziare dallo Schiacciatore.
**Fase 4 - Piattaforme. (IMPLEMENTATA, da provare a mano; fatte prima delle Fasi 2-3 su richiesta)** Due piattaforme attraversabili da sotto, discesa con S; collisione palla-piattaforma (rimbalzo senza azzerare il rally). Resta da fare: colpo dall'alto piu' forte.
**Fase 5 - Bloccatore.** Un nemico che respinge la palla.
**Fase 6 - Proprieta' ogni 3 colpi** (trafigge, esplode, lancia in alto) con indicatore.
**Fase 7 - Gimmick di arena** (una sola).
**Dopo:** compagni, equipaggiamenti, meta-progressione.

## D. Regole di metodo
1. Una fase alla volta, con zip e prova a mano da parte tua prima della successiva.
2. Ogni valore di bilanciamento sta in JSON, mai nel codice.
3. Ogni fase ha un criterio di successo misurabile; se non e' raggiunto si ritocca prima di andare avanti.
4. Niente nuova meccanica se la precedente non e' risultata divertente.
