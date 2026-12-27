' SPDX-License-Identifier: GPL-3.0-or-later
' Banco T1: script di prova per confrontare due versioni di core.vbs (vpmTimer) come scatole nere.
' Il banco (tests/banco_timer.gd) chiama Passo(ms) a ogni ms; Nota scrive "<ms> <testo>".
Option Explicit
ExecuteGlobal GetTextFile("core.vbs")

Dim ora
Dim contatore
ora = 0
contatore = 0

Class CFinto
	Public Property Let Switch(n, v)
		Nota "SW " & n & " " & v
	End Property
End Class

Sub Nota(t)
	Debug.Print ora & " " & t
End Sub

Sub Table1_Init()
	Set Controller = New CFinto
	Nota "Init"
End Sub

Sub Passo(ms)
	ora = ms
	Select Case ms
		Case 50
			CasoA
		Case 1300
			CasoB
		Case 2500
			CasoC
		Case 2700
			CasoD
		Case 2900
			CasoE
		Case 3100
			CasoF
		Case 3400
			CasoG
		Case 3600
			CasoH1
		Case 3900
			CasoH2
		Case 4500
			CasoI
		Case 5000
			CasoL
		Case 5400
			CasoM
		Case 5420
			CasoM
		Case 5600
			CasoN
		Case 5700, 5730, 5770
			vpmTimer.PulseSw 15
		Case 5890
			vpmTimer.AddTimer2 0, GetRef("QOggetto"), Controller
			vpmTimer.AddTimer 0, "NonEsiste_1 '"
			vpmTimer.PulseSw 18
		Case 5810
			vpmTimer.AddTimer 0, "PImpulsi '"
	End Select
End Sub

' A: AddTimer con ritardi 0,1,39,40,41,79,80,81,119,120,400,1000, uno dopo l'altro.
Sub CasoA()
	vpmTimer.AddTimer 0, "APunto 0 '"
	vpmTimer.AddTimer 1, "APunto 1 '"
	vpmTimer.AddTimer 39, "APunto 39 '"
	vpmTimer.AddTimer 40, "APunto 40 '"
	vpmTimer.AddTimer 41, "APunto 41 '"
	vpmTimer.AddTimer 79, "APunto 79 '"
	vpmTimer.AddTimer 80, "APunto 80 '"
	vpmTimer.AddTimer 81, "APunto 81 '"
	vpmTimer.AddTimer 119, "APunto 119 '"
	vpmTimer.AddTimer 120, "APunto 120 '"
	vpmTimer.AddTimer 400, "APunto 400 '"
	vpmTimer.AddTimer 1000, "APunto 1000 '"
End Sub

Sub APunto(d)
	Nota "A ritardo " & d
End Sub

' B: come A ma in ordine inverso.
Sub CasoB()
	vpmTimer.AddTimer 1000, "BPunto 1000 '"
	vpmTimer.AddTimer 400, "BPunto 400 '"
	vpmTimer.AddTimer 120, "BPunto 120 '"
	vpmTimer.AddTimer 119, "BPunto 119 '"
	vpmTimer.AddTimer 81, "BPunto 81 '"
	vpmTimer.AddTimer 80, "BPunto 80 '"
	vpmTimer.AddTimer 79, "BPunto 79 '"
	vpmTimer.AddTimer 41, "BPunto 41 '"
	vpmTimer.AddTimer 40, "BPunto 40 '"
	vpmTimer.AddTimer 39, "BPunto 39 '"
	vpmTimer.AddTimer 1, "BPunto 1 '"
	vpmTimer.AddTimer 0, "BPunto 0 '"
End Sub

Sub BPunto(d)
	Nota "B ritardo " & d
End Sub

' C: ritardo -100, 100.5, 59.5, 60.5 e "200" (testo).
Sub CasoC()
	vpmTimer.AddTimer -100, "CPunto -100 '"
	vpmTimer.AddTimer 100.5, "CPunto 100.5 '"
	vpmTimer.AddTimer 59.5, "CPunto 59.5 '"
	vpmTimer.AddTimer 60.5, "CPunto 60.5 '"
	vpmTimer.AddTimer "200", "CPunto 200 '"
End Sub

Sub CPunto(d)
	Nota "C ritardo " & d
End Sub

' D: testo senza apostrofo, testo con apostrofo, testo vuoto, due comandi con ":".
Sub CasoD()
	vpmTimer.AddTimer 0, "DPunto 7"
	vpmTimer.AddTimer 0, "DPunto2 '"
	vpmTimer.AddTimer 0, ""
	vpmTimer.AddTimer 0, "DPunto 1 : DPunto 2 '"
End Sub

Sub DPunto(v)
	Nota "D testo arg=" & v
End Sub

Sub DPunto2()
	Nota "D testo con apostrofo"
End Sub

' E: GetRef con AddTimer e con AddTimer2 (id 7 e id "abc"); AddTimer2 con testo e id 7.
Sub CasoE()
	vpmTimer.AddTimer 0, GetRef("EGetTimer")
	vpmTimer.AddTimer2 0, GetRef("EGet2sette"), 7
	vpmTimer.AddTimer2 0, GetRef("EGet2abc"), "abc"
	vpmTimer.AddTimer2 0, "EPunto2 99 '", 7
End Sub

Sub EGetTimer(v)
	Nota "E GetRef AddTimer arg=" & v
End Sub

Sub EGet2sette(v)
	Nota "E GetRef AddTimer2 id7 arg=" & v
End Sub

Sub EGet2abc(v)
	Nota "E GetRef AddTimer2 idabc arg=" & v
End Sub

Sub EPunto2(v)
	Nota "E testo AddTimer2 id7 arg=" & v
End Sub

' F: una Sub che, quando scatta, aggiunge altri timer con ritardo 0, 40 e 200.
Sub CasoF()
	vpmTimer.AddTimer 0, "FPrimo '"
End Sub

Sub FPrimo()
	Nota "F scatta"
	vpmTimer.AddTimer 0, "FFiglio 0 '"
	vpmTimer.AddTimer 40, "FFiglio 40 '"
	vpmTimer.AddTimer 200, "FFiglio 200 '"
End Sub

Sub FFiglio(d)
	Nota "F figlio ritardo " & d
End Sub

' G: 60 timer nello stesso istante, numerati, ritardo 40.
Sub CasoG()
	Dim i
	For i = 1 To 60
		vpmTimer.AddTimer 40, "GPunto " & i & " '"
	Next
End Sub

Sub GPunto(n)
	Nota "G numero " & n
End Sub

' H: PulseSw 11; PulseSw 12 e subito ancora 12; a 3900 PulseSw 13 per otto volte di fila.
Sub CasoH1()
	vpmTimer.PulseSw 11
	vpmTimer.PulseSw 12
	vpmTimer.PulseSw 12
End Sub

Sub CasoH2()
	Dim i
	For i = 1 To 8
		vpmTimer.PulseSw 13
	Next
End Sub

' I: PulseSw 14 seguito da AddTimer 0 e AddTimer 40.
Sub CasoI()
	vpmTimer.PulseSw 14
	vpmTimer.AddTimer 0, "IPunto 0 '"
	vpmTimer.AddTimer 40, "IPunto 40 '"
End Sub

Sub IPunto(d)
	Nota "I dopo ritardo " & d
End Sub

' L: catena di 5 timer in cui ognuno aggiunge il successivo con ritardo 40.
Sub CasoL()
	vpmTimer.AddTimer 40, "LPunto 1 '"
End Sub

Sub LPunto(k)
	Nota "L anello " & k
	If k < 5 Then
		vpmTimer.AddTimer 40, "LPunto " & (k + 1) & " '"
	End If
End Sub

' M: due timer uguali con ritardo 40 aggiunti a 5400 e 5420.
Sub CasoM()
	vpmTimer.AddTimer 40, "MPunto '"
End Sub

Sub MPunto()
	Nota "M timer uguale"
End Sub

' N: testi che usano nomi di variabili globali dello script, poi una nota col valore.
Sub CasoN()
	vpmTimer.AddTimer 0, "contatore = contatore + 1 '"
	vpmTimer.AddTimer 40, "contatore = contatore + 1 '"
	vpmTimer.AddTimer 80, "NPunto '"
End Sub

Sub NPunto()
	Nota "N contatore=" & contatore
End Sub

' O: tre impulsi dello stesso contatto chiesti a 5700, 5730 e 5770 (vedi Passo).
' P: impulsi chiesti da un'azione, cioe' durante un battito.
Sub PImpulsi()
	Nota "P scatta"
	vpmTimer.PulseSw 16
	vpmTimer.PulseSw 16
	vpmTimer.PulseSw 17
End Sub

' Q: id oggetto; poi un'azione rotta interrompe il battito: l'impulso chiesto dopo si accende al battito seguente e si spegne a quello dopo ancora.
Sub QOggetto(v)
	Nota "Q id di tipo " & TypeName(v)
End Sub
