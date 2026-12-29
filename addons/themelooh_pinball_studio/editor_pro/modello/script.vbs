' Tavolo nuovo di TheMelooh Pinball Studio (script nostro, 28/12/2026)
' Si gioca con i crediti (gettoni): 3 palline per partita, al massimo 30 crediti.
Option Explicit

Const PALLINE = 3
Const CREDITI_MASSIMI = 30

Dim Punti, Crediti, Pallina, InPartita

Sub Table1_Init
	' A inizio tavolo: tutto a zero, nessuna pallina in gioco
	Punti = 0
	Crediti = 0
	Pallina = 0
	InPartita = False
End Sub

Sub NuovaPallina
	BallRelease.Enabled = True
	BallRelease.CreateBall
	BallRelease.Kick 180, 3
	BallRelease.Enabled = False   ' se no riprende la pallina lanciata
End Sub

Sub Drain_Hit
	Drain.DestroyBall
	If Pallina >= PALLINE Then
		' Terza pallina persa: fine partita
		InPartita = False
		LeftFlipper.RotateToStart
		RightFlipper.RotateToStart
		Plunger.Fire
		' La classifica di TPS: chiede il nome da sola se il punteggio basta
		TpsClassifica Punti
	Else
		' Si passa alla pallina dopo
		Pallina = Pallina + 1
		NuovaPallina
	End If
End Sub

Sub Bumper1_Hit
	If InPartita Then Punti = Punti + 100
End Sub

Sub Bumper2_Hit
	If InPartita Then Punti = Punti + 100
End Sub

Sub Bumper3_Hit
	If InPartita Then Punti = Punti + 100
End Sub

Sub Table1_KeyDown(ByVal keycode)
	If keycode = AddCreditKey Then
		' Gettona: un credito in più, al massimo 30
		If Crediti < CREDITI_MASSIMI Then Crediti = Crediti + 1
	End If
	If keycode = StartGameKey Then
		' Parte solo se non si sta giocando e c'è almeno un credito
		If (Not InPartita) And Crediti > 0 Then
			Crediti = Crediti - 1
			Punti = 0
			Pallina = 1
			InPartita = True
			NuovaPallina
		End If
	End If
	If InPartita Then   ' palette e lanciatore si muovono solo in partita
		If keycode = PlungerKey Then Plunger.PullBack
		If keycode = LeftFlipperKey Then LeftFlipper.RotateToEnd
		If keycode = RightFlipperKey Then RightFlipper.RotateToEnd
	End If
End Sub

Sub Table1_KeyUp(ByVal keycode)
	If keycode = PlungerKey Then Plunger.Fire
	If keycode = LeftFlipperKey Then LeftFlipper.RotateToStart
	If keycode = RightFlipperKey Then RightFlipper.RotateToStart
End Sub
