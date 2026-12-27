# Diario della riscrittura: sostituire il codice che non possiamo rendere libero

*Versione inglese: [REWRITE_LOG.md](REWRITE_LOG.md). Aggiornato il 27 dicembre 2026. È un registro tecnico, non un parere legale.*

## Perché esiste
TPS deriva da Visual Pinball X (VPX). La fisica viene da lì, con licenza GPL. Insieme a quel codice sono arrivati anche file di altri autori senza
una licenza chiara, o con una licenza non libera. **Alcuni di quei file sono ancora in questo progetto.** Li stiamo togliendo uno alla volta.
Il merito dei file originali resta ai loro autori.

## Regole
1. Una parte si toglie del tutto, non si spegne soltanto. Se a TPS serve, se ne scrive una nuova da zero.
2. **Camera bianca.** Uno osserva la vecchia parte da fuori e descrive che cosa fa. L'altro scrive il codice nuovo e non riceve quello vecchio.
3. Gli script dei tavoli devono funzionare senza modifiche, quindi i nomi che chiamano restano uguali. Tutto il resto è nostro.
4. Una parte è finita solo dopo: stessi risultati della vecchia in prove conosciute e nascoste, confronto dei due codici, controllo indipendente e
   prova su un tavolo vero, uno accanto all'altro.
5. Si scrive tutto qui, compresi errori e versioni scartate.

## Chi fa che cosa
Il responsabile del progetto decide e prova. Il codice è scritto con strumenti di intelligenza artificiale: un modello (Claude) descrive il
comportamento e controlla il risultato, un altro (DeepSeek) scrive il codice nuovo in un ambiente isolato dove i vecchi file non esistono.

## Avanzamento
| Data | File da togliere | Che cosa è cambiato |
|---|---|---|
| 27/12/2026 | 457 | partenza di questo progetto pubblico, dopo un esame file per file |

Il numero viene da un controllo automatico. Comprende anche file da cui non vogliamo dipendere e plugin interi che toglieremo, non solo file con problemi di licenza. Deve arrivare a 0.

## Parte 1.1: timer comune (in corso)
| Versione | Esito | Motivo |
|---|---|---|
| 1 | scartata | superava la prova conosciuta, non 3 prove nascoste: la nostra descrizione era incompleta |
| 2 | scartata | comportamento uguale in 10 prove su 10 e giudicata «diversa, non una traduzione» dal controllore, ma due nostre istruzioni dicevano come lavorava il vecchio codice, non solo che cosa faceva |
| 3 | in corso | da zero, solo con regole d'uso e tempi misurati |

## Limiti dichiarati
- Un modello di intelligenza artificiale può ricordare codice pubblico dal suo addestramento. Non possiamo escluderlo; possiamo solo confrontare i risultati, e lo facciamo.
- I vecchi file restano nella cronologia git di questo progetto anche dopo essere stati tolti dalla versione attuale.
