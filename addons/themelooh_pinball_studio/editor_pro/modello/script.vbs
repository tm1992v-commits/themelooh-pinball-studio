' Tavolo nuovo di TheMelooh Pinball Studio (script nostro, 28/12/2026)
Option Explicit

Dim Punti, PallinaInGioco

Sub Table1_Init
	Punti = 0
	PallinaInGioco = False
	NuovaPallina
End Sub

Sub NuovaPallina
	BallRelease.Enabled = True
	BallRelease.CreateBall
	BallRelease.Kick 180, 3
	BallRelease.Enabled = False   ' se no riprende la pallina lanciata
	PallinaInGioco = True
End Sub

Sub Drain_Hit
	Drain.DestroyBall
	NuovaPallina
End Sub

Sub Bumper1_Hit : Punti = Punti + 100 : End Sub
Sub Bumper2_Hit : Punti = Punti + 100 : End Sub
Sub Bumper3_Hit : Punti = Punti + 100 : End Sub

Sub Table1_KeyDown(ByVal keycode)
	If keycode = PlungerKey Then Plunger.PullBack
	If keycode = LeftFlipperKey Then LeftFlipper.RotateToEnd
	If keycode = RightFlipperKey Then RightFlipper.RotateToEnd
End Sub

Sub Table1_KeyUp(ByVal keycode)
	If keycode = PlungerKey Then Plunger.Fire
	If keycode = LeftFlipperKey Then LeftFlipper.RotateToStart
	If keycode = RightFlipperKey Then RightFlipper.RotateToStart
End Sub
