' SPDX-License-Identifier: GPL-3.0-or-later
' Banco del lancio a impulso: scatola nera, stesse domande al vecchio e al nuovo. Tiro automatico e carica col tempo.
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
Sub Tiro(k, che)
	Semi k : p1.VelX = 1.5 : p1.VelY = 0.25
	If che = "auto" Then im.AutoFire Else im.Fire
	Nota che & " seme " & k & " -> " & V(p1)
End Sub
Sub Table1_Init()
	Dim k : Sensori : Set im = Nuovo(SensA, 45, 0.6, 0) : Set p1 = Palla(900, 1800, 0, 0)
	im.AddBall p1 : Tiro 1, "auto" : Tiro 1, "carica"
	im.Random 1.5 : Semi 1 : Nota "caso " & N(Rnd) : Semi 2 : Nota "caso " & N(Rnd) : Semi 3 : Nota "caso " & N(Rnd)
	For k = 1 To 3 : Tiro k, "auto" : Next
	im.Strength = 20 : Tiro 1, "auto" : im.Strength = 45 : im.Random 0
End Sub
Sub Passo(ms)
	ora = ms
	Select Case ms
		Case 105, 505, 1005, 1905, 2905, 3905 : im.Pullback : Nota "tira"
		Case 208, 808, 1608, 2908 : Tiro 1, "carica"
		Case 3700 : Tiro 1, "carica" : Tiro 1, "carica"
		Case 3800 : im.Random 1.5
		Case 4208 : Tiro 1, "carica"
		Case 4305 : im.Pullback
		Case 4608 : Tiro 2, "carica"
		Case 4705 : im.Pullback
		Case 4808 : im.Pullback
		Case 4908 : Tiro 3, "carica"
		Case 5005 : im.Pullback
		Case 5108 : Tiro 3, "auto"
		Case 5208 : Tiro 3, "carica"
	End Select
End Sub
