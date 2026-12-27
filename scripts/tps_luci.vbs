' SPDX-License-Identifier: GPL-3.0-or-later
' Copyright TheMelooh
' Collegamento delle luci: elenco globale Lights (posti 0..260) e vpmMapLights.

' Posto di Lights in raccolta: le luci del gruppo destinate a un posto, in ordine d'arrivo.
' L'array interno cresce a blocchi (raddoppia) per reggere centinaia di luci sullo stesso posto.
Class tps_PostoLuce
	Public Quante
	Private tps_luci()
	Private tps_capienza

	Private Sub Class_Initialize
		tps_capienza = 16
		ReDim tps_luci(tps_capienza - 1)
		Quante = 0
	End Sub

	Public Sub Aggiungi(luce)
		If Quante >= tps_capienza Then
			tps_capienza = tps_capienza * 2
			ReDim Preserve tps_luci(tps_capienza - 1)
		End If
		Set tps_luci(Quante) = luce
		Quante = Quante + 1
	End Sub

	Public Function Luce(indice)
		Set Luce = tps_luci(indice)
	End Function
End Class

' Elenco globale: 261 posti, all'inizio vuoti (Empty).
Dim Lights(260)

Sub vpmMapLights(gruppo)
	Dim posti(260)
	Dim luce, n, i, k, quante, totale, esiste
	Dim posto, nuova()

	' Primo passaggio: si raccolgono le luci del gruppo per posto.
	For Each luce In gruppo
		n = luce.TimerInterval
		If n >= 0 And n <= 260 Then
			If IsObject(posti(n)) Then
				Set posto = posti(n)
			Else
				Set posto = New tps_PostoLuce
				Set posti(n) = posto
			End If
			posto.Aggiungi luce
		End If
	Next

	' Secondo passaggio: ogni posto toccato si scrive in Lights una volta sola.
	For n = 0 To 260
		If IsObject(posti(n)) Then
			Set posto = posti(n)
			quante = posto.Quante

			' Che cosa c'era gia' nel posto: 0 vuoto, 1 un oggetto, 2 un array.
			esiste = 0
			If IsObject(Lights(n)) Then
				esiste = 1
			ElseIf IsArray(Lights(n)) Then
				esiste = 2
			End If

			If esiste = 0 Then
				If quante = 1 Then
					Set Lights(n) = posto.Luce(0)
				Else
					ReDim nuova(quante - 1)
					For i = 0 To quante - 1
						Set nuova(i) = posto.Luce(i)
					Next
					Lights(n) = nuova
				End If
			ElseIf esiste = 1 Then
				totale = quante + 1
				ReDim nuova(totale - 1)
				Set nuova(0) = Lights(n)
				For i = 0 To quante - 1
					Set nuova(i + 1) = posto.Luce(i)
				Next
				Lights(n) = nuova
			Else
				k = UBound(Lights(n)) + 1
				totale = k + quante
				ReDim nuova(totale - 1)
				For i = 0 To k - 1
					Set nuova(i) = Lights(n)(i)
				Next
				For i = 0 To quante - 1
					Set nuova(k + i) = posto.Luce(i)
				Next
				Lights(n) = nuova
			End If
		End If
	Next
End Sub
