' SPDX-License-Identifier: GPL-3.0-or-later
' Banco dei magneti, prova 2: nel tempo. Palline aggiunte e tolte, acceso e spento, conteggi, eventi, due magneti.
Option Explicit
ExecuteGlobal GetTextFile("core.vbs")
Class CPalla
	Public X, Y, Z, VelX, VelY, VelZ, ID
End Class
Dim ora, ma, mb, p1, p2, p3, visti : ora = 0
Set visti = CreateObject("Scripting.Dictionary")
Function Palla(x, y, vx, vy, i)
	Dim p : Set p = New CPalla
	p.ID = i : p.X = x : p.Y = y : p.Z = 25 : p.VelX = vx : p.VelY = vy : p.VelZ = 0 : Set Palla = p
End Function
Function N(v) : N = FormatNumber(v, 6, -1, 0, 0) : End Function
Sub Guarda(nome, p)
	Dim t : t = N(p.X) & " " & N(p.Y) & " " & N(p.VelX) & " " & N(p.VelY)
	If visti(nome) <> t Then visti(nome) = t : Debug.Print ora & " " & nome & " " & t
End Sub
Sub Nota(t) : Debug.Print ora & " " & t : End Sub
Sub Table1_Init()
	SensA.X = 200 : SensA.Y = 300 : SensA.Radius = 70 : SensB.X = 500 : SensB.Y = 600 : SensB.Radius = 40
	Set ma = New cvpmMagnet : ma.InitMagnet SensA, 10 : ma.CreateEvents "ma"
	Set mb = New cvpmMagnet : mb.InitMagnet SensB, 20 : mb.CreateEvents "mb"
	Nota "presa " & CBool(ma.GrabCenter) & " " & CBool(mb.GrabCenter) & " acceso " & CBool(ma.MagnetOn) & " " & CBool(mb.MagnetOn)
	ma.Strength = 1 : mb.Strength = 1 : mb.GrabCenter = False : ma.MagnetOn = True : mb.MagnetOn = True : Set p1 = Palla(250, 300, 0, 0, 1) : Set p2 = Palla(180, 340, 3, -2, 2) : Set p3 = Palla(525, 600, -1, 0, 3)
End Sub
Sub Passo(ms)
	ora = ms
	Select Case ms
		Case 23 : ma.AddBall p1 : Nota "entra p1 in ma"
		Case 57 : mb.AddBall p3 : Nota "entra p3 in mb"
		Case 95 : ma.RemoveBall p1 : Nota "esce p1"
		Case 131 : ma.AddBall p2 : Nota "entra p2 in ma"
		Case 166 : mb.RemoveBall p3 : ma.RemoveBall p2 : Nota "vuoti"
		Case 204 : mb.AddBall p3 : Nota "entra p3 in mb"
		Case 239 : ma.AddBall p1 : Nota "entra p1 in ma"
		Case 281 : mb.RemoveBall p3 : Nota "esce p3"
	End Select
	If ms < 330 Then Guarda "p1", p1 : Guarda "p2", p2 : Guarda "p3", p3
End Sub
