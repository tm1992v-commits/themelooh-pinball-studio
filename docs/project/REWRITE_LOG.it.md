# Diario della riscrittura: sostituire il codice che non possiamo rendere libero

*Versione inglese: [REWRITE_LOG.md](REWRITE_LOG.md). Aggiornato il 27 dicembre 2026. È un registro tecnico, non un parere legale.*

## Perché esiste
TPS deriva da Visual Pinball X (VPX). La fisica viene da lì, con licenza GPL. Insieme a quel codice sono arrivati anche file di altri autori senza
una licenza chiara, o con una licenza non libera. **Alcuni di quei file sono ancora in questo progetto.** Li stiamo togliendo uno alla volta.
Il merito dei file originali resta ai loro autori.

## Regole
1. Una parte si toglie del tutto, non si spegne soltanto. Se a TPS serve, se ne scrive una nuova da zero.
2. **Camera bianca.** Una parte descrive che cosa fa il vecchio pezzo, facendolo girare e misurandolo; questa parte può anche leggere il vecchio codice. L'altra scrive il codice nuovo e non riceve quello vecchio.
3. Gli script dei tavoli devono funzionare senza modifiche, quindi i nomi che chiamano restano uguali. Tutto il resto è nostro.
4. Una parte è finita solo dopo: stessi risultati della vecchia in prove conosciute e nascoste, confronto dei due codici, controllo indipendente e
   prova su un tavolo vero, uno accanto all'altro.
5. Si scrive tutto qui, compresi errori e versioni scartate.

## Come funziona la camera bianca
- **Ambiente isolato.** Il modello che scrive il codice (DeepSeek) lavora in uno spazio chiuso dove i vecchi file non esistono: né nel progetto, né nei backup, né nei registri dei lavori precedenti. Ha l'ordine di non cercarli
  in rete e di non ripeterli a memoria; è un ordine, l'ambiente non blocca la rete.
- **Solo descrizioni.** Riceve regole d'uso e tempi misurati, mai il vecchio codice. Per la versione 4 del timer ha ricevuto anche l'organizzazione da usare, scelta da noi diversa dalla vecchia, e la regola dei tempi dichiarata più sotto.
- **Prove nascoste.** Chi scrive vede una parte delle prove. Le altre restano da parte e si lanciano solo dopo la consegna.
- **Controlli a ogni consegna.** Prima il comportamento, che deve essere uguale; poi il confronto dei due codici, anche ignorando tutti i nomi, per scoprire una copia mascherata.
- **Controllo indipendente** di un altro verificatore, che cerca somiglianze e differenze di comportamento.
- **Registri.** Si conservano istruzioni, registri completi con le impronte, versioni scartate e risultati delle prove.

## Chi fa che cosa
Il responsabile del progetto decide e prova. Il codice è scritto con strumenti di intelligenza artificiale: un modello (Claude) descrive il
comportamento e controlla il risultato, un altro (DeepSeek) scrive il codice nuovo in un ambiente isolato dove i vecchi file non esistono.

## Avanzamento
| Data | File da togliere | Che cosa è cambiato |
|---|---|---|
| 27/12/2026 | 457 | partenza di questo progetto pubblico, dopo un esame file per file |

Il numero viene da un controllo automatico. Comprende anche file da cui non vogliamo dipendere e plugin interi che toglieremo, non solo file con problemi di licenza. Deve arrivare a 0.

## Parte 1.1: timer comune (prove al banco superate, manca il tavolo vero)
| Versione | Esito | Motivo |
|---|---|---|
| 1 | scartata | superava la prova conosciuta, non 3 prove nascoste: la nostra descrizione era incompleta |
| 2 | scartata | comportamento uguale in 10 prove su 10 e giudicata «diversa, non una traduzione» dal controllore, ma due nostre istruzioni dicevano come lavorava il vecchio codice, non solo che cosa faceva |
| 3 | scartata | 7 prove su 17; anche l'organizzazione era troppo vicina alla vecchia |
| 4 | **supera il banco** | 18 prove su 18 con gli stessi risultati; organizzazione scelta da noi diversa dalla vecchia (eventi in una lista collegata) |

Confronto dei codici della versione 4, ignorando tutti i nomi: 0,12 su una scala dove 1 è identico; un nostro script qualunque dà 0,06. Le sole righe in comune sono parole di base del linguaggio, e i soli nomi in comune sono quelli
che gli script dei tavoli devono chiamare e parole di base del linguaggio.

**Somiglianza dichiarata:** la regola dei tempi per gli impulsi ripetuti sullo stesso interruttore dà gli stessi ritardi del vecchio timer, e l'abbiamo indicata noi in modo esplicito a chi scriveva. Il controllo indipendente della versione 4 l'ha
giudicata «diversa», con questa sola regola ripresa dalla vecchia. Ha trovato anche quattro differenze in casi limite: una richiesta fatta mentre un interruttore si spegne, o con la fila piena, può superare i limiti di 5 e 50;
«31» scritto come testo e 31 come numero ora sono lo stesso interruttore; un ritardo che non è un numero dà errore più tardi. Non abbiamo trovato questi casi negli script dei tavoli in cui abbiamo cercato. Il timer nuovo non è ancora in questo progetto: arriverà dopo la prova su un tavolo vero.

## Limiti dichiarati
- Un modello di intelligenza artificiale può ricordare codice pubblico dal suo addestramento. Non possiamo escluderlo; possiamo solo confrontare i risultati, e lo facciamo.
  Nel registro della versione 1 il modello nomina il vecchio timer e prova a ricordarne la struttura, poi scrive che non deve copiarla. Quella versione è stata scartata.
- I vecchi file restano nella cronologia git di questo progetto anche dopo essere stati tolti dalla versione attuale.
