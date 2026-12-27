' SPDX-License-Identifier: GPL-3.0-or-later
' Banco della pallina prigioniera: scatola nera, stesse domande al vecchio e al nuovo. Forza per velocita e angolo, due ceste, una fissa.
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
Dim c, k0, k1, ang
Sub Colpo(x, y, vx, vy)
	Nota "colpo da " & x & " " & y & " velocita' " & vx & " " & vy
	c.BallHit Palla(x, y, vx, vy) : c.BallReturn k1
End Sub
Sub Prepara(a, tr, mi)
	Set c = New cvpmCaptiveBall
	Nota "nuova " & c.ForceTrans & " " & c.MinForce & " " & c.NailedBalls & " angolo " & a
	c.InitCaptive Pezzo("T1"), Pezzo("M1"), Array(k0, k1), a
	c.NailedBalls = 1 : c.ForceTrans = tr : c.MinForce = mi : c.Start
End Sub
Sub Table1_Init()
	Set k0 = Cesta("k0", 500, 800) : Set k1 = Cesta("k1", 500, 749)
End Sub
Sub Passo(ms)
	Dim v
	ora = ms
	Select Case ms
		Case 1 : Prepara 0, 1, 0
		Case 2 : For Each v In Array(0, 0.5, 0.99, 1, 1.01, 2, 5, 10, 20, 40) : Colpo 500, 850, 0, -v : Next
		Case 3 : For Each v In Array(-50, -40, -30, -20, -10, 10, 20, 30, 40, 50) : Colpo 500 + v, 800 + Sqr(2500 - v * v), 0, -20 : Next
		Case 4 : For Each v In Array(-20, -10, -5, 5, 10, 20) : Colpo 500, 850, v, -20 : Colpo 530, 840, v, -20 : Next
		Case 5 : Colpo 500, 850, 0, 10 : Colpo 500, 750, 0, 10 : Colpo 500, 900, 0, -20 : Colpo 530, 840, -20, 0
		Case 10 : Prepara 345, 0.9, 3.5
		Case 11 : For Each v In Array(-50, -40, -30, -20, -10, 0, 10, 20, 30, 40, 50) : Colpo 500 + v, 800 + Sqr(2500 - v * v), 0, -20 : Next
		Case 12 : For Each v In Array(1, 1.2, 1.5, 3, 4, 4.2, 6, 30) : Colpo 500, 850, 0, -v : Next
		Case 13 : For Each v In Array(-10, 10) : Colpo 500, 850, v, -20 : Colpo 530, 840, v, -20 : Colpo 470, 840, v, -20 : Next
		Case 20 : Prepara 0, 0.9, 3.5
		Case 21 : For Each v In Array(-30, 0, 30) : Colpo 500 + v, 840, 0, -20 : Colpo 500 + v, 840, 3, -4 : Next
		Case 30 : Prepara 90, 1, 0
		Case 31 : Colpo 540, 830, -10, -10 : Colpo 460, 830, 10, -10 : Colpo 450, 800, 10, 0 : Colpo 550, 800, -10, 0
	End Select
End Sub
