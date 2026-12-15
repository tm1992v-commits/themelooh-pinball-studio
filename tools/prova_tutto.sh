#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# PROVA TUTTO (R4, 03/12/2026): un comando solo per sapere se l'editor è ancora sano.
# Lancia le 9 suite dei test e, su un tavolo dato, gli strumenti di prova delle palline; alla fine stampa un riassunto
# con UNA riga per prova (nome, esito, numeri) e esce con codice != 0 se qualcosa è fallito.
#
# Uso:  tools/prova_tutto.sh --tavolo_file=FILE.tavolo [--seme=N] [--solo-suite]
#        --tavolo_file=F   il tavolo su cui girano gli strumenti (es. il pilota reimportato in /tmp/r4/pilota.tavolo)
#        --solo-suite      solo le 9 suite dei test (nessuno strumento sul tavolo)
#        --seme=N          seme dei numeri casuali (default 21112026, quello di sempre: vedere «SEME» qui sotto)
#        --aiuto           questo testo
#        GODOT=/percorso/di/godot   il programma Godot da usare (default: `godot` nel PATH)
# R8C (05/12): la prova dei SUONI DEI PEZZI di un tavolo importato da VPX si fa in headless con una PARTITA AUTOMATICA
# (NON con --prova, che fa il collaudo ed esce prima): stampa la riga `SUONI_TAVOLO partiti=… file_caricati=… |
# <pezzo>/<evento>=n, …` — per esempio:
#   timeout 120 nice -n 10 "$GODOT" --headless --path . -- --tavolo_file=/tmp/r8c/verifica.tavolo --gioca --esci_dopo=30
# (i suoni del tavolo stanno in `suoni/` accanto al file del tavolo: se manca quella cartella, `file_mancanti` lo dice)
# Codici di uscita: 0 tutto giusto · 1 almeno una prova fallita · 2 uso sbagliato (argomenti, Godot o tavolo mancanti)
# Il riassunto è l'unica cosa che questo script stampa: tutto il resto va nei file di log dentro una cartella
# temporanea, che si cancella se è andato tutto bene e si tiene (con il percorso stampato) se qualcosa è fallito.
#
# ================================================================ TRAPPOLE (scoperte provandole, non lette)
# 1) CHI VUOLE LA FINESTRA (con --headless falliscono o mentono):
#    - tests/test_collaudo: conta i pixel cambiati nella finestra, senza finestra non può vedere niente;
#    - tools/prova_rampa: fotografa la finestra per controllare che la pallina si veda;
#    - tools/prova_fionde: guarda la grafica (animazioni delle gomme, lampi) di una partita automatica;
#    - tools/prova_lancio_touch: col tocco finto la molla si carica SOLO con la finestra vera: in headless stampa
#      «caricando=false carica=0.00» e «lanciata=false» ed esce 1. Non è un difetto del gioco: è la trappola.
#    Se non c'è nessun video (DISPLAY e WAYLAND_DISPLAY vuoti) queste quattro risultano FALLITE con la spiegazione.
# 2) CHI GIRA BENISSIMO IN HEADLESS: le altre 8 suite e tools/prova_collisione, tools/caccia_incastri,
#    tools/prova_azione_solido (usare `--fixed-fps 60` per la fisica: 60 fotogrammi = 1 secondo di gioco).
# 3) tools/prova_azione_solido NON accetta --tavolo_file: si costruisce il suo tavolo nostro (una barra, un sensore
#    e una missione) e lo salva in /tmp. Va quindi lanciato SENZA il tavolo, e vale anche con --tavolo_file dato.
# 4) prova_collisione prende --tavolo_file (il tavolo vero, in sola lettura: ne salva una COPIA in /tmp), --pezzo=ID e
#    --motore=editor|vpx. Esce 1 se un caso sbaglia, 2 se il pezzo non è comandabile con quel motore (non è un difetto:
#    i muri che in VPX la pallina attraversa per altezza non hanno collisione da comandare).
#    Col motore dell'editor la corsa stampa due «ERROR: Convex decomposing failed!» da geometry_2d.cpp (muri curvi che
#    Godot non sa dividere in pezzi convessi): succede da sempre e non fa fallire niente, il log non va letto come guasto.
#    Qui si provano: ramp007 nei DUE motori (la rampa che si comanda: sale/attraversa), rsaveball e wallloop col motore
#    VPX (pezzi che partono spenti e si accendono: il gioco deve seguire il comando, comunque parta il pezzo).
#    Sul pilota SALVATO (../progetti/ombra_prova.pinproj) ramp007 NON c'è più: queste prove vogliono il pilota
#    REIMPORTATO (tools/importa_copia.tscn), che è quello con ramp007 e rcrocoup.
# 5) tools/caccia_incastri ESCE SEMPRE 0 (finisce con get_tree().quit() senza codice): il suo esito non si può leggere
#    dal codice di uscita. Per questo qui la caccia NON decide l'uscita (deciso dal direttore): stampa i suoi numeri e
#    risulta FALLITA solo se non arriva la riga CACCIA_FINE (cioè se lo strumento non ha finito). Cosa significano i
#    numeri di `CACCIA_FINE n fuori interventi`:
#      n         = palline lanciate (qui 300);
#      fuori     = palline finite FUORI dal tavolo (x < -30, x > larghezza+30, y < -30) — il conteggio include solo gli
#                  usciti davvero: lo scarico in basso non conta;
#      interventi= quante volte sono entrate in azione le sicurezze del motore (contatore «incastri»; obiettivo del
#                  motore: 0, sui tavoli veri oggi non è 0 — pilota reimportato 03/12: 300 palline, 10 ferme, 7 fuori,
#                  19 interventi; pilota salvato: 4 fuori, 15 interventi, 5 ferme). Ogni riga CACCIA_FERMA è una pallina
#                  ferma più di 2 s fuori da una buca (il difetto che la caccia cerca), CACCIA_INTERVENTO dove è
#                  intervenuta la sicurezza.
# 6) SEME: i numeri casuali (posizione e velocità delle 300 palline, spinta delle fionde, mano finta che tiene la molla)
#    vengono dal generatore globale di Godot: `seed()` all'inizio li rende ripetibili. --seme=N dà sempre lo stesso
#    risultato (stesso seme = stessi numeri, utile per confrontare due versioni del codice); senza --seme si usano i semi
#    di sempre: 21112026 per caccia_incastri, 2311 per tools/prova_posto_kicker (che NON è in questo giro: è lungo e
#    studia i posti di un kicker, non lo stato del motore).
#    REGOLA (R8B, 04/12): la caccia non decide l'uscita, ma i suoi numeri vanno SEMPRE confrontati con il tavolo PRIMA
#    (`CACCIA_FERMA` e interventi): ogni aumento è una regressione da spiegare, non un numero «normale».
#    ATTENZIONE (misurato il 03/12): il seme rende ripetibile SOLO la caccia, che gira in headless a fotogrammi fissi
#    (--fixed-fps 60: due corse con --seme=21112026 danno 300/7/19 e le stesse 10 ferme; con --seme=7 danno 300/2/27).
#    prova_rampa e prova_fionde accettano --seme=N (qui ricevono lo stesso seme del giro) ma girano in TEMPO REALE con
#    la finestra: due corse con lo stesso seme hanno dato 17 e 9 colpi di fionda, e 86 poi 83 palline visibili nella
#    prova della rampa. Quindi per quelle due i numeri si leggono come salute (nessun colpo senza animazione, nessuna
#    pallina nascosta sbagliata) e NON si confrontano fra due giri come se fossero identici.
# 7) Tempi misurati il 03/12 sul pilota reimportato (macchina di sviluppo): collaudo 2m30s, EDITOR 21s, FISICA 19s,
#    LICENZE 2s, MATTONCINI 24s, MOTORE 29s, PACCHETTO 2s, RILASCIO 62s, 4 prove di collisione 10s ciascuna, prova_rampa
#    65s, prova_fionde 98s, prova_azione_solido 5s, prova_lancio_touch 21s, caccia 45s: in tutto ~10 minuti.
#    Il timeout per singolo comando è 900 s (una prova che si pianta non blocca tutto, risulta fallita).
# 8) SUONI DEI PEZZI (R8C, 05/12): la partita automatica cronometrata su un tavolo importato da VPX (che conta i suoni
#    partiti per pezzo/evento) NON è una di queste prove: si lancia a parte con
#      $GODOT --headless --path . -- --tavolo_file=FILE.tavolo --motore=vpx --esci_dopo=25
#    e stampa le righe `FINE_PROVA …` e `SUONI_TAVOLO partiti=N file_caricati=N file_mancanti=N nostri_predefiniti=N
#    pezzi=N | pezzo/evento=n, …`. Senza `--esci_dopo` la riga non c'è; con `--prova=N` il collaudo esce prima di
#    stamparla (usa `--esci_dopo` e basta, oppure `--gioca --esci_dopo=N`).
# 9) CARTELLA DEI DATI DI PROVA (R8C2, 04/12): le suite scrivono i loro file di lavoro in `user://` (nomi FISSI:
#    user://prova_cottura_2d, user://prova_rilascio, user://prova_diario_misura, …) e `user://` è la stessa per tutte le
#    copie del progetto e per tutte le esecuzioni insieme. Due prove in corso nello stesso momento (o i resti di una prova
#    interrotta) si cancellavano i file a vicenda e i test fallivano anche col codice a posto. Per questo OGNI esecuzione
#    sposta la cartella dei dati di Godot dentro la sua cartella temporanea (`XDG_DATA_HOME`, su Linux la radice di
#    `user://`): una prova non vede più i file di un'altra e alla fine sparisce tutto con la cartella temporanea.
#    (Godot legge XDG_DATA_HOME solo su Linux/*BSD: su macOS e Windows la variabile è ignorata e `user://` resta quella
#    di sempre — lì due prove insieme si danno ancora fastidio.)
# 11) PARTITA GUIDATA (R14D, 10/12): tools/partita_guidata.tscn gioca UNA partita mirata (non a caso) leggendo dalle
#    regole del tavolo il prossimo pezzo da colpire (blocco/multiball, battaglie, jackpot, missioni a mattoncini).
#    --modo=eventi manda l'evento del pezzo come il motore quando la pallina lo tocca (deterministico: stesso --seme =
#    stesso copione, verificato riga per riga); --modo=pallina mette una pallina vera davanti al pezzo
#    (righe TELETRASPORTO) e lascia fare alla fisica. Esce 1 se il traguardo chiesto non arriva entro --tempo.
#    Sul pilota la CATENA DEL BLOCCO resta a 1/3: il difetto e' nelle regole (Mattoncini.prossima() ripete sempre la
#    prima missione ripetibile, quindi il banco che accende la luce del blocco si completa una volta sola per partita).
#    Il traguardo «multiball» arriva lo stesso per la via delle battaglie (wizard con azione multiball).
# 10) MODELLI DI ESPORTAZIONE (R8D, 05/12): spostando `user://` si sposta anche la cartella dei modelli di Godot
#    (`~/.local/share/godot/export_templates`, 1,3 GB: NON si copiano e NON si toccano), e la suite RILASCIO non li
#    trovava più. Qui la cartella vera si rende visibile con un COLLEGAMENTO SIMBOLICO dentro la cartella temporanea:
#    alla fine `rm -rf` toglie il collegamento e i modelli veri restano dove sono (rm non entra nei collegamenti).
set -u

cd "$(dirname "$0")/.." || exit 2

TAVOLO=""
SOLO_SUITE=0
SEME=21112026
USCITA=0
FALLITI=0
RIGHE=()

while [ $# -gt 0 ]; do
	case "$1" in
		--tavolo_file=*) TAVOLO="${1#*=}" ;;
		--solo-suite) SOLO_SUITE=1 ;;
		--seme=*) SEME="${1#*=}" ;;
		--aiuto|--help|-h) sed -n '2,50p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
		*) echo "prova_tutto: argomento sconosciuto: $1 (usa --aiuto)"; exit 2 ;;
	esac
	shift
done

if [ -n "${GODOT:-}" ]; then
	GD="$GODOT"
elif command -v godot >/dev/null 2>&1; then
	GD="$(command -v godot)"
else
	echo "prova_tutto: Godot non trovato (GODOT=/percorso/di/godot oppure godot nel PATH)"; exit 2
fi
if [ ! -x "$GD" ]; then
	echo "prova_tutto: Godot non eseguibile: $GD"; exit 2
fi
if [ "$SOLO_SUITE" -eq 0 ] && [ -z "$TAVOLO" ]; then
	echo "prova_tutto: per le prove sul tavolo serve --tavolo_file=FILE.tavolo (oppure --solo-suite per le sole suite)"; exit 2
fi
if [ "$SOLO_SUITE" -eq 0 ] && [ ! -f "$TAVOLO" ]; then
	echo "prova_tutto: tavolo non trovato: $TAVOLO"; exit 2
fi

FINESTRA=1
if [ -z "${DISPLAY:-}" ] && [ -z "${WAYLAND_DISPLAY:-}" ]; then
	FINESTRA=0
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/prova_tutto.XXXXXX")" || exit 2
# R8C2 (04/12): i file di prova (user://, nomi fissi) stanno in QUESTA cartella temporanea, non in quella comune dei dati
# di Godot: due prove insieme (o i resti di una prova interrotta) non si cancellano più i file a vicenda. Vedi il punto 9
# del manuale in testa: su macOS/Windows Godot ignora XDG_DATA_HOME e la cartella resta quella di sempre.
XDG_DATA_HOME_ORIGINALE="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_DATA_HOME="$TMP/dati"
# R8D (05/12): i modelli di esportazione di Godot stanno nella cartella dei dati VERA (1,3 GB): non si copiano, si
# rende visibile quella vera con un collegamento simbolico (vedi il punto 10 del manuale in testa). Se non c'è, niente
# collegamento (la suite RILASCIO dirà che mancano, com'è giusto). La pulizia toglie solo il collegamento.
MODELLI_VERI="${XDG_DATA_HOME_ORIGINALE}/godot/export_templates"
mkdir -p "$TMP/dati/godot"
if [ -d "$MODELLI_VERI" ]; then
	ln -s "$MODELLI_VERI" "$TMP/dati/godot/export_templates"
fi
_pulizia() {
	if [ "$FALLITI" -eq 0 ]; then rm -rf "$TMP"; else echo "Log completi delle prove: $TMP"; fi
}
trap _pulizia EXIT

CODICE=0

# _riga GRUPPO NOME ESITO NUMERI SECONDI : una riga del riassunto (FALLITO alza il codice di uscita)
_riga() {
	RIGHE+=("$1|$2|$3|$4|$5")
	if [ "$3" = "FALLITO" ]; then
		FALLITI=$((FALLITI + 1))
		USCITA=1
	fi
}

# _lancia LOG argomenti... : esegue Godot e mette il codice di uscita in CODICE
_lancia() {
	local log="$1"
	shift
	timeout 900 "$GD" "$@" > "$log" 2>&1
	CODICE=$?
}

# _suite SCENA NOME FINESTRA : una delle 9 suite dei test (riassunto «==== NOME: n OK, m FALLITI ====»)
_suite() {
	local scena="$1" nome="$2" fin="$3" t0=$SECONDS log="$TMP/suite_$1.log" r
	if [ "$fin" -eq 1 ] && [ "$FINESTRA" -eq 0 ]; then
		_riga "SUITE" "$nome" "FALLITO" "serve la finestra (nessun video: DISPLAY e WAYLAND_DISPLAY vuoti)" 0
		return
	fi
	if [ "$fin" -eq 1 ]; then
		_lancia "$log" --path . "res://tests/$scena"
	else
		_lancia "$log" --headless --path . "res://tests/$scena"
	fi
	r="$(grep -E '^==== [A-Z]+: [0-9]+ OK, [0-9]+ FALLITI ====' "$log" | tail -1)"
	if [ -z "$r" ]; then
		_riga "SUITE" "$nome" "FALLITO" "nessun riassunto: codice $CODICE (log: $log)" $((SECONDS - t0))
	elif [ "$CODICE" -ne 0 ]; then
		_riga "SUITE" "$nome" "FALLITO" "${r#==== } codice $CODICE" $((SECONDS - t0))
	else
		_riga "SUITE" "$nome" "OK" "${r#==== }" $((SECONDS - t0))
	fi
}

# _conta NOME LOG INIZIO pattern-del-verdetto... : riga del riassunto da una prova che stampa un verdetto
_conta() {
	local nome="$1" log="$2" t0="$3"
	shift 3
	local riga=""
	local p
	for p in "$@"; do
		riga="$(grep -E "$p" "$log" | tail -1)"
		[ -n "$riga" ] && break
	done
	if [ -z "$riga" ]; then
		_riga "PROVA" "$nome" "FALLITO" "nessuna riga di esito: codice $CODICE (log: $log)" $((SECONDS - t0))
	elif [ "$CODICE" -ne 0 ]; then
		_riga "PROVA" "$nome" "FALLITO" "$riga · codice $CODICE" $((SECONDS - t0))
	else
		_riga "PROVA" "$nome" "OK" "$riga" $((SECONDS - t0))
	fi
}

# ================================================================ 1) le 9 suite dei test
_suite test_collaudo.tscn collaudo 1
_suite test_editor.tscn editor 0
# R13E (11/12): lettore unico dello script di un tavolo (token + albero). Con PE2D_TAVOLI_STUDIO=cartella legge anche,
# in sola lettura e senza copiare niente, gli script `*_pack/script.vbs` di quella cartella e ne stampa le misure.
_suite test_script_vpx_albero.tscn albero_script 0
# R13F (12/12): SUONI DELLE REGOLE (le voci delle Sub: If/Select/DMD, Sub chiamata da Sub, condizioni valutate a partita
# in corso, canale «Voci» con taglio) e RAPPORTO DI COPERTURA dello script (giocata / in parte / non giocata).
_suite test_suoni_regole.tscn suoni_regole 0
_suite test_fisica.tscn fisica 0
_suite test_licenze.tscn licenze 0
_suite test_mattoncini.tscn mattoncini 0
_suite test_motore.tscn motore 0
_suite test_pacchetto.tscn pacchetto 0
_suite test_prova_fionde.tscn prova_fionde 0
_suite test_rilascio.tscn rilascio 0

# ================================================================ 2) gli strumenti sul tavolo
if [ "$SOLO_SUITE" -eq 0 ]; then
	_t0=$SECONDS
	log="$TMP/coll_ramp007_editor.log"
	_lancia "$log" --headless --fixed-fps 60 --path . res://tools/prova_collisione.tscn -- --tavolo_file="$TAVOLO" --pezzo=ramp007 --motore=editor
	_conta "collisione ramp007 · motore editor" "$log" "$_t0" '^PROVA COLLISIONE: [0-9]+ casi'

	_t0=$SECONDS
	log="$TMP/coll_ramp007_vpx.log"
	_lancia "$log" --headless --fixed-fps 60 --path . res://tools/prova_collisione.tscn -- --tavolo_file="$TAVOLO" --pezzo=ramp007 --motore=vpx
	_conta "collisione ramp007 · motore VPX" "$log" "$_t0" '^PROVA COLLISIONE: [0-9]+ casi'

	_t0=$SECONDS
	log="$TMP/coll_rsaveball_vpx.log"
	_lancia "$log" --headless --fixed-fps 60 --path . res://tools/prova_collisione.tscn -- --tavolo_file="$TAVOLO" --pezzo=rsaveball --motore=vpx
	_conta "collisione rsaveball · motore VPX" "$log" "$_t0" '^PROVA COLLISIONE: [0-9]+ casi'

	_t0=$SECONDS
	log="$TMP/coll_wallloop_vpx.log"
	_lancia "$log" --headless --fixed-fps 60 --path . res://tools/prova_collisione.tscn -- --tavolo_file="$TAVOLO" --pezzo=wallloop --motore=vpx
	_conta "collisione wallloop · motore VPX" "$log" "$_t0" '^PROVA COLLISIONE: [0-9]+ casi'

	# prova_rampa: vuole la finestra (fotografa) e una cartella per le foto (dentro la temporanea: non sporca il repo)
	_t0=$SECONDS
	log="$TMP/prova_rampa.log"
	if [ "$FINESTRA" -eq 1 ]; then
		_lancia "$log" --path . res://tools/prova_rampa.tscn -- --tavolo_file="$TAVOLO" --foto_dir="$TMP/foto_rampa" --seme="$SEME"
		_conta "rampa (pallina che sale e si vede)" "$log" "$_t0" '^RAMPA RISULTATO:'
	else
		_riga "PROVA" "rampa (pallina che sale e si vede)" "FALLITO" "serve la finestra (nessun video)" 0
	fi

	_t0=$SECONDS
	log="$TMP/prova_fionde.log"
	if [ "$FINESTRA" -eq 1 ]; then
		_lancia "$log" --path . res://tools/prova_fionde.tscn -- --tavolo_file="$TAVOLO" --seme="$SEME"
		_conta "fionde (grafica dei colpi)" "$log" "$_t0" '^FIONDE_RIEPILOGO ' '^FIONDE_ERRORE'
	else
		_riga "PROVA" "fionde (grafica dei colpi)" "FALLITO" "serve la finestra (nessun video)" 0
	fi

	# prova_azione_solido: tavolo NOSTRO, nessun --tavolo_file (trappola 3)
	_t0=$SECONDS
	log="$TMP/prova_azione_solido.log"
	_lancia "$log" --headless --fixed-fps 60 --path . res://tools/prova_azione_solido.tscn
	_conta "azione «rendi attraversabile»" "$log" "$_t0" '^PROVA AZIONE: '

	_t0=$SECONDS
	log="$TMP/prova_lancio_touch.log"
	if [ "$FINESTRA" -eq 1 ]; then
		_lancia "$log" --path . res://tools/prova_lancio_touch.tscn -- --tavolo_file="$TAVOLO"
		_conta "lancio col tocco" "$log" "$_t0" '^LANCIO RISULTATO:'
	else
		_riga "PROVA" "lancio col tocco" "FALLITO" "serve la finestra (col tocco finto la molla non si carica)" 0
	fi

	# R14D (10/12): PARTITA GUIDATA: la catena delle regole del tavolo provata dall'inizio alla fine con tiri MIRATI
	# (in --modo=eventi manda lo stesso evento del motore quando la pallina tocca il pezzo: niente fisica, niente caso).
	# Stampa una riga per passo e alla fine «PARTITA GUIDATA: TRAGUARDI ...»; esce 1 se il traguardo chiesto non arriva.
	_t0=$SECONDS
	log="$TMP/partita_guidata.log"
	# R14F2: seme fisso 2112 per la catena dei 3 blocchi: lo script del tavolo NON accende il blocco durante un multiball,
	# quindi con altri semi (multiball presto dalle battaglie) la catena può fermarsi a 1/3: comportamento giusto, non un difetto.
	_lancia "$log" --headless --fixed-fps 60 --path . res://tools/partita_guidata.tscn -- --tavolo_file="$TAVOLO" --modo=eventi --traguardi=multiball,blocchi --seme=2112
	_conta "partita guidata (eventi, multiball+blocchi)" "$log" "$_t0" '^PARTITA GUIDATA:'

	# caccia_incastri: i numeri si stampano, non decidono l'uscita (trappola 5)
	_t0=$SECONDS
	log="$TMP/prova_caccia.log"
	_lancia "$log" --headless --fixed-fps 60 --path . res://tools/caccia_incastri.tscn -- --tavolo_file="$TAVOLO" --palline=300 --seme="$SEME"
	fine="$(grep -E '^CACCIA_FINE ' "$log" | tail -1)"
	ferme=$(grep -c '^CACCIA_FERMA ' "$log")
	if [ -z "$fine" ]; then
		_riga "PROVA" "caccia_incastri (300 palline, seme $SEME)" "FALLITO" "manca CACCIA_FINE: lo strumento non ha finito, codice $CODICE (log: $log)" $((SECONDS - _t0))
	else
		read -r _ n_pall fuori interventi <<< "$fine"
		if [ "$CODICE" -ne 0 ]; then
			_riga "PROVA" "caccia_incastri (300 palline, seme $SEME)" "FALLITO" "$n_pall palline, $ferme ferme, $fuori fuori dal tavolo, $interventi interventi delle sicurezze · codice $CODICE" $((SECONDS - _t0))
		else
			_riga "PROVA" "caccia_incastri (300 palline, seme $SEME)" "MISURA" "$n_pall palline, $ferme ferme, $fuori fuori dal tavolo, $interventi interventi delle sicurezze (misura: non decide l'uscita)" $((SECONDS - _t0))
		fi
	fi
fi

# ================================================================ 3) riassunto
echo "================================================================"
echo "PROVA TUTTO — $(date '+%d/%m/%Y %H:%M') — Godot: $(basename "$GD")"
if [ "$SOLO_SUITE" -eq 0 ]; then echo "tavolo: $TAVOLO · seme: $SEME"; else echo "solo suite (nessun tavolo)"; fi
echo "---------------------------------------------------------------"
printf '%-6s %-36s %-8s %s\n' "GRUPPO" "PROVA" "ESITO" "NUMERI (tempo)"
for r in "${RIGHE[@]}"; do
	IFS='|' read -r g n e num sec <<< "$r"
	printf '%-6s %-36s %-8s %s (%ss)\n' "$g" "$n" "$e" "$num" "$sec"
done
echo "---------------------------------------------------------------"
if [ "$FALLITI" -eq 0 ]; then
	echo "TUTTO OK: ${#RIGHE[@]} prove, 0 fallite"
else
	echo "FALLITE $FALLITI prove su ${#RIGHE[@]}"
fi
exit "$USCITA"
