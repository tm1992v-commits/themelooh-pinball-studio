' SPDX-License-Identifier: GPL-3.0-or-later
' Banco della pallina prigioniera: scatola nera, stesse domande al vecchio e al nuovo. Palline fisse e ceste: una, due, tre ceste.
Option Explicit
ExecuteGlobal GetTextFile("core.vbs")
Class CPalla
	Public X, Y, Z, VelX, VelY, VelZ, ID
End Class
Dim ora : ora = 0
Function N(v) : N = Round(v * 100000) / 100000 : End Function
Sub Nota(s) : Debug.Print ora & " " & s : End Sub
Class CCesta
	Public X, Y, Name
	Public Sub CreateSizedBallWithMass(r, m) : Nota Name & " crea pallina raggio " & r & " massa " & m : End Sub
	Public Sub DestroyBall() : Nota Name & " toglie pallina" : End Sub
	Public Sub Kick(a, f) : Nota Name & " calcia " & N(a) & " forza " & N(f) : End Sub
End Class
Class CPezzo
	Public Name
End Class
Class CContatti
	Public Property Let Switch(n, v) : Nota "contatto " & n & " " & CBool(v) : End Property
End Class
Function Cesta(nome, x, y)
	Dim c : Set c = New CCesta : c.Name = nome : c.X = x : c.Y = y : Set Cesta = c
End Function
Function Pezzo(nome) : Dim c : Set c = New CPezzo : c.Name = nome : Set Pezzo = c : End Function
Function Palla(x, y, vx, vy)
	Dim p : Set p = New CPalla
	p.X = x : p.Y = y : p.Z = 25 : p.VelX = vx : p.VelY = vy : p.VelZ = 0 : Set Palla = p
End Function
Dim c, k(2)
Sub Prova(ceste, fisse, a)
	Dim u : u = k(0).Name
	Set c = New cvpmCaptiveBall
	Nota "fisse " & fisse
	c.InitCaptive Nothing, Pezzo("M1"), ceste, a
	c.NailedBalls = fisse : c.Start
End Sub
Sub Table1_Init() : Dim i
	For i = 0 To 2 : Set k(i) = Cesta("k" & i, 500, 800 - 50 * i) : Next
End Sub
Sub Giro(u) : Nota "colpo" : c.BallHit Palla(500, 850, 0, -20) : c.BallHit Palla(500, 850, 0, -20) : Nota "ritorno" : c.BallReturn u : End Sub
Sub Passo(ms)
	ora = ms
	Select Case ms
		Case 1 : Prova k(0), 0, 10 : Giro k(0) : Giro k(0)
		Case 2 : Prova Array(k(0)), 0, 20 : Giro k(0)
		Case 3 : Prova Array(k(0), k(1)), 0, 0 : Giro k(1) : Giro k(1)
		Case 4 : Prova Array(k(0), k(1)), 1, 0 : Giro k(1)
		Case 5 : Prova Array(k(0), k(1), k(2)), 0, 0 : Giro k(2)
		Case 6 : Prova Array(k(0), k(1), k(2)), 1, 0 : Giro k(2) : Giro k(2)
		Case 7 : Prova Array(k(0), k(1), k(2)), 2, 0 : Giro k(2)
		Case 8 : c.NailedBalls = 0 : Giro k(2)
	End Select
End Sub
