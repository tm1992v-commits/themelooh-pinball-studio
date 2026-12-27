' SPDX-License-Identifier: GPL-3.0-or-later
' Copyright TheMelooh
' Controller TPS: fondale B2S, effetti DOF e suoni dei tavoli.

' Stati degli eventi DOF
Const DOFOff = 0
Const DOFOn = 1
Const DOFPulse = 2

' Categorie degli effetti
Const DOFContactors = 1
Const DOFKnocker = 2
Const DOFChimes = 3
Const DOFBell = 4
Const DOFGear = 5
Const DOFShaker = 6
Const DOFFlippers = 7
Const DOFTargets = 8
Const DOFDropTargets = 9

' Variabili globali viste dagli script dei tavoli
Dim Controller
Dim B2SOn
Dim B2SOff
Dim DOFeffects(9)

B2SOn = False
B2SOff = False

' Decide che cosa fare del suono e dei comandi per una categoria di effetti.
Class tps_Banditore
	' Il suono si sente tranne quando la categoria chiede il solo effetto (1).
	Public Function SiSente(categoria)
		Dim scelta
		scelta = DOFeffects(categoria)
		SiSente = (scelta <> 1)
	End Function

	' Il comando si manda al fondale con scelta 1 (solo effetto) o 2 (tutti e due).
	Public Function SiMuove(categoria)
		Dim scelta
		scelta = DOFeffects(categoria)
		SiMuove = (scelta = 1 Or scelta = 2)
	End Function

	' Manda al fondale gli stati: uno solo, oppure 1 e 0 per il Pulse.
	Public Sub Manda(evento, stato)
		Dim stati(1), quanti, i
		If stato = DOFPulse Then
			stati(0) = 1
			stati(1) = 0
			quanti = 1
		Else
			stati(0) = stato
			quanti = 0
		End If
		If B2SOn Then
			For i = 0 To quanti
				Controller.B2SSetData evento, stati(i)
			Next
		End If
	End Sub
End Class

' Crea il fondale B2S; rende True se il fondale è pronto.
Function tps_CreaFondale()
	Dim pronto, creato
	pronto = False
	creato = False
	On Error Resume Next
	Err.Clear
	Set Controller = CreateObject("B2S.Server")
	If Err.Number = 0 Then
		creato = True
	End If
	If creato Then
		If IsObject(Controller) Then
			If Not Controller Is Nothing Then
				Controller.B2SName = cGameName
				Controller.TableName = ActiveTable.FileName
				Controller.Run
				pronto = True
			End If
		End If
	End If
	If Not pronto Then
		Set Controller = Nothing
	End If
	Err.Clear
	tps_CreaFondale = pronto
End Function

' Avvia il fondale e azzera la scelta degli effetti.
Sub LoadEM()
	Dim i
	For i = 0 To 9
		DOFeffects(i) = 0
	Next
	If B2SOff Then
		B2SOn = False
	Else
		B2SOn = tps_CreaFondale()
	End If
End Sub

' Manda un evento al fondale, con gli stati come sono (Pulse = prima 1 poi 0).
Sub DOF(evento, stato)
	Dim b
	Set b = New tps_Banditore
	b.Manda evento, stato
End Sub

' Rende il suono del tavolo, o "" se il fondale si occupa del suono.
Function SoundFX(suono, categoria)
	Dim b
	Set b = New tps_Banditore
	If b.SiSente(categoria) And Not (categoria = 0 And B2SOn) Then
		SoundFX = suono
	Else
		SoundFX = ""
	End If
End Function

' Rende il suono del tavolo e manda anche l'evento al fondale.
Function SoundFXDOF(suono, evento, stato, categoria)
	Dim b
	Set b = New tps_Banditore
	If b.SiMuove(categoria) Then b.Manda evento, stato
	If b.SiSente(categoria) Then
		SoundFXDOF = suono
	Else
		SoundFXDOF = ""
	End If
End Function
