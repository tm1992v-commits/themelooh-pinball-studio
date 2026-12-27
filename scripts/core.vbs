' SPDX-License-Identifier: GPL-3.0-or-later
' Copyright TheMelooh
' Ingresso del timer comune: variabili globali e caricamento delle parti.

Dim Controller
Dim vpmTimer

ExecuteGlobal GetTextFile("tps_timer.vbs")
ExecuteGlobal GetTextFile("tps_magneti.vbs")
ExecuteGlobal GetTextFile("tps_impulso.vbs")
ExecuteGlobal GetTextFile("tps_piatto.vbs")
ExecuteGlobal GetTextFile("tps_prigioniera.vbs")
ExecuteGlobal GetTextFile("tps_luci.vbs")
