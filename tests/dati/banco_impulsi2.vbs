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
			Chiedi 51
			Chiedi 51
		Case 130
			Chiedi 51
		Case 410
			Chiedi 53
			Chiedi 53
			Chiedi 53
		Case 570
			Chiedi 53
		Case 850
			Chiedi 55
			Chiedi 55
			Chiedi 55
			Chiedi 55
		Case 1090
			Chiedi 55
		Case 1370
			Chiedi 57
			Chiedi 57
		Case 1450
			Chiedi 57
			Chiedi 57
		Case 1810
			Chiedi 59
			Chiedi 59
			Chiedi 59
		Case 1970
			Chiedi 59
			Chiedi 59
			Chiedi 59
		Case 2290
			vpmTimer.AddTimer 0, "NonEsiste_1 '"
			Chiedi 61
			Chiedi 61
		Case 2330
			Chiedi 61
		Case 2370
			Chiedi 61
		Case 2610
			Chiedi 62
			vpmTimer.AddTimer 40, "NonEsiste_1 '"
			Chiedi 62
		Case 2650
			Chiedi 62
		Case 2690
			Chiedi 62
		Case 2930
			vpmTimer.AddTimer 0, "NonEsiste_1 '"
			vpmTimer.AddTimer 0, "Chiedi 63 : Chiedi 63 '"
		Case 2970
			Chiedi 63
		Case 3010
			Chiedi 63
		Case 3259
			vpmTimer.AddTimer 40, "Chiedi 72 '"
		Case 3456
			Chiedi 71
		Case 3463
			Chiedi 72
		Case 3483
			vpmTimer.AddTimer 80, "Chiedi 73 '"
		Case 3574
			Chiedi 73
		Case 3581
			Chiedi 71
		Case 3602
			vpmTimer.AddTimer 0, "Chiedi 71 '"
		Case 3639
			ChiediS 71, 120, "Fatto '"
		Case 3672
			Chiedi 71
			Chiedi 72
		Case 3721
			Chiedi 72
		Case 3741
			ChiediS 73, 40, "Fatto '"
		Case 3747
			ChiediS 72, 120, "Fatto '"
		Case 3816
			vpmTimer.AddTimer 0, "Chiedi 72 '"
		Case 3828
			vpmTimer.AddTimer 0, "Chiedi 71 '"
		Case 3849
			Chiedi 71
		Case 3927
			Chiedi 71
		Case 3957
			Chiedi 71
		Case 3999
			ChiediS 72, 80, "Fatto '"
		Case 4118
			ChiediS 73, 120, "Fatto '"
		Case 4224
			Chiedi 71
		Case 4278
			Chiedi 72
		Case 4285
			vpmTimer.AddTimer 0, "Chiedi 72 '"
		Case 4294
			Chiedi 72
		Case 4381
			Chiedi 72
		Case 4401
			Chiedi 72
		Case 4516
			ChiediS 71, 40, "Fatto '"
		Case 4655
			Chiedi 71
		Case 4695
			ChiediS 72, 120, "Fatto '"
		Case 4722
			vpmTimer.AddTimer 80, "Chiedi 73 '"
			Chiedi 72
		Case 4793
			Chiedi 71
		Case 4863
			Chiedi 73
		Case 4897
			Chiedi 71
		Case 4959
			Chiedi 72
		Case 5022
			Chiedi 71
		Case 5135
			Chiedi 72
		Case 5159
			Chiedi 71
		Case 5208
			Chiedi 73
		Case 5242
			vpmTimer.AddTimer 80, "Chiedi 71 '"
		Case 5252
			Chiedi 71
		Case 5340
			Chiedi 71
		Case 5394
			Chiedi 72
		Case 5424
			Chiedi 71
		Case 5437
			Chiedi 72
		Case 5456
			vpmTimer.AddTimer 80, "Chiedi 71 '"
	End Select
End Sub
