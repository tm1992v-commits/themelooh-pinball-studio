' SPDX-License-Identifier: GPL-3.0-or-later
' Banco degli impulsi: richieste a ore precise, una riga ASK per ogni richiesta.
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
		If n = richiama And v Then
			richiama = 0
			Chiedi n
		End If
	End Property
End Class

Sub Nota(t)
	Debug.Print ora & " " & t
End Sub

Dim richiama
richiama = 0

Sub Table1_Init()
	Set Controller = New CFinto
End Sub

Sub Chiedi(n)
	Nota "ASK " & n
	vpmTimer.PulseSw n
End Sub

Sub ChiediS(n, ritardo, azione)
	Nota "ASK " & n & " ritardo " & ritardo
	vpmTimer.PulseSwitch n, ritardo, azione
End Sub

Sub Fatto()
	Nota "azione"
End Sub

Sub FattoN(v)
	Nota "azione con argomento " & v
End Sub

Sub Riempi(quanti)
	Dim i
	For i = 1 To quanti
		vpmTimer.AddTimer 280, "Pieno '"
	Next
	Nota "ASK " & quanti & " azioni con ritardo 280"
End Sub

Sub Pieno()
	Nota "pieno"
End Sub

Sub Passo(ms)
	ora = ms
	Select Case ms
		Case 50
			Chiedi 21
		Case 210
			Chiedi 22
			Chiedi 22
		Case 410
			Chiedi 23
			Chiedi 23
			Chiedi 23
		Case 690
			Chiedi 24
			Chiedi 24
			Chiedi 24
			Chiedi 24
			Chiedi 24
			Chiedi 24
			Chiedi 24
		Case 1210
			Chiedi 25
		Case 1250
			Chiedi 25
		Case 1290
			Chiedi 25
		Case 1450
			Chiedi 26
			Chiedi 26
		Case 1490
			Chiedi 26
		Case 1530
			Chiedi 26
		Case 1770
			vpmTimer.AddTimer 0, "Chiedi 27 : Chiedi 27 '"
		Case 1970
			Chiedi 28
		Case 2010
			Chiedi 28
			Chiedi 28
		Case 2210
			ChiediS 31, 0, "Fatto '"
		Case 2370
			ChiediS 32, 80, "Fatto '"
		Case 2610
			ChiediS 33, 40, "FattoN"
		Case 2810
			ChiediS 34, 59.5, GetRef("FattoN")
		Case 3010
			Nota "ASK 35 breve" : vpmTimer 35, 40, "Fatto '"
		Case 3210
			ChiediS 36, 80, "Fatto '"
			Chiedi 36
			Chiedi 36
		Case 3490
			ChiediS 37, 0, "Fatto '"
			ChiediS 37, 0, "Fatto '"
		Case 3730
			Chiedi 38
			ChiediS 38, 120, "Fatto '"
			Chiedi 38
		Case 4050
			Riempi 49
			Chiedi 41
		Case 4090
			Chiedi 42
		Case 4130
			Chiedi 43
		Case 4170
			Chiedi 44
		Case 4410
			vpmTimer.AddTimer 0, 0
			vpmTimer.AddTimer 0, "Fatto '"
		Case 4610
			Chiedi 45
			Chiedi 45
			Chiedi 45
			Chiedi 45
			Chiedi 45
			Chiedi 45
		Case 4650
			Chiedi 45
			Chiedi 45
		Case 4690
			Chiedi 45
			Chiedi 45
		Case 5010
			richiama = 46
			Chiedi 46
			Chiedi 46
		Case 5410
			ChiediS 47, -50, "Fatto '"
			ChiediS 48, 200, ""
			Chiedi 48
	End Select
End Sub
