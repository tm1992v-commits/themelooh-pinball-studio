' SPDX-License-Identifier: GPL-3.0-or-later
' Banco magneti e piatto insieme: scatola nera, stesse domande al vecchio e al nuovo.
Option Explicit
ExecuteGlobal GetTextFile("core.vbs")
Class CPalla
	Public X, Y, Z, VelX, VelY, VelZ, ID
End Class
Dim ora, t, m, p1, p2, p3, vecchie(4) : ora = 0
Function Palla(x, y, vx, vy, i)
	Dim p : Set p = New CPalla
	p.ID = i : p.X = x : p.Y = y : p.Z = 25 : p.VelX = vx : p.VelY = vy : p.VelZ = 0 : Set Palla = p
End Function
Function N(v) : N = Round(v * 1000000) / 1000000 : End Function
Sub Nota(s) : Debug.Print ora & " " & s : End Sub
Sub Guarda(i, s) : If vecchie(i) <> s Then vecchie(i) = s : Nota s
End Sub
Sub Sensori() : SensA.X = 200 : SensA.Y = 300 : SensA.Radius = 70 : SensB.X = 500 : SensB.Y = 600 : SensB.Radius = 80 : End Sub
Sub FaiPiatto() : Set t = New cvpmTurntable : t.InitTurntable SensA, 6 : t.CreateEvents "t" : End Sub
Sub FaiMagnete() : Set m = New cvpmMagnet : m.InitMagnet SensB, 8 : m.CreateEvents "m" : End Sub
Function Stato(p) : Stato = N(p.X) & " " & N(p.Y) & " " & N(p.VelX) & " " & N(p.VelY) : End Function
Sub Osserva()
	Guarda 0, "velocita' " & N(t.Speed)
	Guarda 1, "p1 " & Stato(p1)
	Guarda 2, "p2 " & Stato(p2)
	Guarda 3, "p3 " & Stato(p3)
End Sub
Sub Table1_Init()
	Sensori : FaiPiatto : FaiMagnete
	Set p1 = Palla(230, 300, 0, 0, 1) : Set p2 = Palla(550, 600, 1, -1, 2) : Set p3 = Palla(220, 310, 2, 1, 3)
End Sub
Sub Passo(ms)
	ora = ms
	Select Case ms
		Case 23 : t.AddBall p1 : t.MotorOn = True : Nota "piatto gira con p1"
		Case 507 : m.MagnetOn = True : m.AddBall p2 : Nota "magnete con p2"
		Case 1204 : m.RemoveBall p2 : Nota "via p2"
		Case 1503 : t.RemoveBall p1 : t.MotorOn = False : Nota "piatto si ferma, vuoto"
		Case 3203 : m.AddBall p2 : Nota "p2 torna, piatto fermo"
		Case 3604 : m.RemoveBall p2 : Nota "via p2"
		Case 3813 : t.AddBall p3 : m.AddBall p3 : t.MotorOn = True : Nota "p3 in tutti e due"
		Case 4408 : m.RemoveBall p3 : t.RemoveBall p3 : Nota "via p3"
	End Select
	If ms < 5000 Then Osserva
End Sub
