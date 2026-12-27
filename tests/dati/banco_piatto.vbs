' SPDX-License-Identifier: GPL-3.0-or-later
' Banco del piatto rotante: scatola nera, stesse domande al vecchio e al nuovo.
Option Explicit
ExecuteGlobal GetTextFile("core.vbs")
Class CPalla
	Public X, Y, Z, VelX, VelY, VelZ, ID
End Class
Dim ora, t, p1, p2, vecchie(3) : ora = 0
Function Palla(x, y, vx, vy, i)
	Dim p : Set p = New CPalla
	p.ID = i : p.X = x : p.Y = y : p.Z = 25 : p.VelX = vx : p.VelY = vy : p.VelZ = 0 : Set Palla = p
End Function
Function N(v) : N = Round(v * 1000000) / 1000000 : End Function
Sub Nota(s) : Debug.Print ora & " " & s : End Sub
Sub Guarda(i, s) : If vecchie(i) <> s Then vecchie(i) = s : Nota s
End Sub
Sub Sensori() : SensA.X = 200 : SensA.Y = 300 : SensA.Radius = 70 : End Sub
Sub Osserva()
	Guarda 0, "velocita' " & N(t.Speed)
	Guarda 1, "p1 " & N(p1.X) & " " & N(p1.Y) & " " & N(p1.VelX) & " " & N(p1.VelY)
	Guarda 2, "p2 " & N(p2.X) & " " & N(p2.Y) & " " & N(p2.VelX) & " " & N(p2.VelY)
End Sub
Sub Table1_Init()
	Sensori : Set t = New cvpmTurntable : t.InitTurntable SensA, 6 : t.CreateEvents "t"
	Set p1 = Palla(230, 300, 0, 0, 1) : Set p2 = Palla(200, 340, 1, -1, 2)
	Nota "salita " & t.SpinUp & " discesa " & t.SpinDown & " massima " & t.MaxSpeed & " motore " & CBool(t.MotorOn) & " orario " & CBool(t.SpinCW) & " velocita' " & t.Speed
End Sub
Sub Passo(ms)
	ora = ms
	Select Case ms
		Case 20 : t.AddBall p1 : Nota "dentro p1"
		Case 60 : t.MotorOn = True : Nota "motore"
		Case 300 : t.AddBall p2 : Nota "dentro p2"
		Case 900 : t.MotorOn = False : Nota "fermo"
		Case 1500 : t.MotorOn = True : t.SpinCW = False : Nota "motore, senso opposto"
		Case 2600 : t.SpinCW = True : Nota "cambia senso in corsa"
		Case 3200 : t.RemoveBall p1 : Nota "via p1"
		Case 3300 : t.SpinDown = 40 : t.MotorOn = False : Nota "frenata 40"
		Case 3600 : t.RemoveBall p2 : t.SpinUp = 50 : t.MotorOn = True : Nota "salita 50, nessuna pallina"
		Case 3800 : t.MaxSpeed = 3 : Nota "massima 3"
		Case 4300 : t.MaxSpeed = 9 : Nota "massima 9"
	End Select
	If ms < 5000 Then Osserva
End Sub
