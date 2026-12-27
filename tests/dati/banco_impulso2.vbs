' SPDX-License-Identifier: GPL-3.0-or-later
' Banco del lancio a impulso: scatola nera, stesse domande al vecchio e al nuovo. Piu palline, entrate doppie, uscite, contatto, suoni, eventi.
Option Explicit
ExecuteGlobal GetTextFile("core.vbs")
Class CPalla
	Public X, Y, Z, VelX, VelY, VelZ, ID
End Class
Class CContatti
	Public Property Let Switch(n, v) : Nota "contatto " & n & " " & CBool(v) : End Property
End Class
Dim ora : ora = 0
Function N(v) : N = Round(v * 100000) / 100000 : End Function
Sub Nota(s) : Debug.Print ora & " " & s : End Sub
Sub PlaySound(s) : Nota "suono [" & s & "]" : End Sub
Function Palla(x, y, vx, vy)
	Dim p : Set p = New CPalla
	p.X = x : p.Y = y : p.Z = 25 : p.VelX = vx : p.VelY = vy : p.VelZ = 0 : Set Palla = p
End Function
Function V(p) : V = N(p.VelX) & " " & N(p.VelY) : End Function
Sub Sensori() : SensA.X = 900 : SensA.Y = 1800 : SensA.Radius = 60 : SensB.X = 200 : SensB.Y = 300 : SensB.Radius = 70 : End Sub
Function Nuovo(sens, forza, tempo, caso)
	Dim i : Set i = New cvpmImpulseP
	i.InitImpulseP sens, forza, tempo : i.Random caso : i.InitExitSnd "con", "senza" : i.InitEntrySnd "tira" : Set Nuovo = i
End Function
Dim im, p1, p2, p3
Sub Semi(k) : Rnd -1 : Randomize k : End Sub
Dim ActiveBall
Sub Dice(s) : Nota s & " | " & V(p1) & " | " & V(p2) & " | " & V(p3) & " | dentro " & (UBound(im.Balls) + 1) & " accesa " & im.BallOn : End Sub
Sub Table1_Init()
	Sensori : Set im = Nuovo(SensA, 30, 1.1, 0) : im.CreateEvents "im"
	Set p1 = Palla(900, 1800, 1, 2) : Set p2 = Palla(910, 1790, -1, 3) : Set p3 = Palla(100, 100, 4, 4)
	Set Controller = New CContatti
	Nota "misure " & im.X & " " & im.Y & " " & im.Size & " " & im.Strength
End Sub
Sub Passo(ms)
	ora = ms
	Select Case ms
		Case 5 : im.AutoFire : Dice "vuoto"
		Case 15 : im.AddBall p1 : im.AutoFire : Dice "una"
		Case 25 : im.AddBall p2 : im.AddBall p2 : p1.VelY = 0 : im.AutoFire : Dice "due"
		Case 35 : im.RemoveBall p2 : p2.VelY = 7 : p1.VelY = 0 : im.AutoFire : Dice "p2 entrata due volte, uscita una"
		Case 45 : im.RemoveBall p2 : p2.VelY = 7 : p1.VelY = 0 : im.AutoFire : Dice "p2 fuori"
		Case 55 : p1.X = -10 : p1.VelY = 1 : im.AutoFire : p1.X = 900 : im.AutoFire : Dice "p1 persa"
		Case 65 : im.RemoveBall p3 : im.Switch 23 : im.AddBall p3 : im.RemoveBall p3 : Dice "contatto"
		Case 75 : Set ActiveBall = p1 : Execute "SensA_Hit" : p1.VelY = 0 : im.AutoFire : Dice "evento entra" : Execute "SensA_UnHit" : Dice "evento esce"
		Case 85 : im.AddBall p1 : im.Pullback
		Case 385 : p1.VelY = 0 : im.RemoveBall p1 : im.AddBall p1 : im.Fire : Dice "tiro dopo 300 ms"
		Case 405 : im.PullbackandRetract
		Case 1905 : p1.VelY = 0 : im.Fire : Dice "tiro pieno"
	End Select
End Sub
