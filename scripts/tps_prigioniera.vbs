' SPDX-License-Identifier: GPL-3.0-or-later
' Copyright TheMelooh
' Pallina prigioniera (cesta): idea in cinque righe.
' 1) La prigioniera e' solo l'indice della cesta in cui sta, -1 quando e' fuori; il riposo si ricava ogni volta.
' 2) L'urto passa lungo la direzione cesta-pallina: spinta = componente della corsa su quella linea,
'    proiettata con un coseno sulla direzione d'uscita, per ForceTrans e con il minimo MinForce.
' 3) Un tps_Rincorsa memorizza la velocita' del primo passaggio sul sensore e la consuma al primo colpo.
' 4) Spostare la pallina fra ceste e aggiornare il contatto sono una Sub ciascuno.
' 5) Le ceste, il riposo e le proprieta' si leggono sempre al momento, mai copiati in InitCaptive.

Dim tps_raggioPallina
Dim tps_massaPallina
Dim tps_PIgreco

tps_PIgreco = 4 * Atn(1)
tps_raggioPallina = Eval("BallSize")
If IsEmpty(tps_raggioPallina) Then
	tps_raggioPallina = 25
Else
	tps_raggioPallina = tps_raggioPallina / 2
End If
tps_massaPallina = Eval("BallMass")
If IsEmpty(tps_massaPallina) Then tps_massaPallina = 1

' Angolo in gradi su tutto il giro (0 = +X, 90 = +Y).
Public Function tps_Direzione(dx, dy)
	Dim a
	If dx > 0 Then
		a = Atn(dy / dx)
	ElseIf dx < 0 Then
		a = Atn(dy / dx) + tps_PIgreco
	ElseIf dy > 0 Then
		a = tps_PIgreco / 2
	ElseIf dy < 0 Then
		a = -tps_PIgreco / 2
	Else
		tps_Direzione = 0
		Exit Function
	End If
	a = a * 180 / tps_PIgreco
	If a < 0 Then a = a + 360
	tps_Direzione = a
End Function

' Scarto fra due direzioni, fra -180 e 180 gradi.
Public Function tps_Scarto(a, b)
	Dim d
	d = a - b
	If d > 180 Then d = d - 360
	If d < -180 Then d = d + 360
	tps_Scarto = d
End Function

' Forza del colpo: direzioni in gradi e coseni degli scarti.
Public Function tps_ForzaUrt(atx, aty, px, py, vx, vy, angoloUscita, trasmissione, forzaMinima)
	Dim dx, dy, dirLinea, dirPallina, dirCorsa, dirUscita, corsa, spinta, uscita, forza
	dx = px - atx
	dy = py - aty
	If dx = 0 And dy = 0 Then
		tps_ForzaUrt = 0
		Exit Function
	End If
	dirLinea = tps_Direzione(dx, dy)
	dirPallina = dirLinea + 180
	If dirPallina >= 360 Then dirPallina = dirPallina - 360
	dirCorsa = tps_Direzione(vx, vy)
	corsa = Sqr(vx * vx + vy * vy)
	spinta = corsa * Cos(tps_Scarto(dirCorsa, dirPallina) * tps_PIgreco / 180)
	dirUscita = tps_Direzione(-Sin(angoloUscita * tps_PIgreco / 180), -Cos(angoloUscita * tps_PIgreco / 180))
	uscita = Cos(tps_Scarto(dirPallina, dirUscita) * tps_PIgreco / 180)
	forza = spinta * uscita * trasmissione
	If forza < 1 Then
		tps_ForzaUrt = 0
		Exit Function
	End If
	If forza < forzaMinima Then forza = forzaMinima
	tps_ForzaUrt = forza
End Function

Class tps_Rincorsa
	Private tps_ha
	Private tps_vx
	Private tps_vy

	Private Sub Class_Initialize()
		tps_ha = False
		tps_vx = 0
		tps_vy = 0
	End Sub

	Public Sub Ricorda(x, y)
		tps_vx = x
		tps_vy = y
		tps_ha = True
	End Sub

	Public Sub Dimentica()
		tps_ha = False
	End Sub

	Public Function Dai(ByRef x, ByRef y)
		If tps_ha Then
			x = tps_vx
			y = tps_vy
			Dai = True
		Else
			Dai = False
		End If
	End Function

	Public Sub Consuma()
		tps_ha = False
	End Sub
End Class

Class cvpmCaptiveBall
	Private tps_forzaTrans
	Private tps_forzaMinima
	Private tps_chiodi
	Private tps_ritornoSwitch
	Private tps_sensore
	Private tps_muro
	Private tps_ceste
	Private tps_angolo
	Private tps_cesta
	Private tps_ricordo

	Private Sub Class_Initialize()
		tps_forzaTrans = 0.5
		tps_forzaMinima = 3
		tps_chiodi = 0
		tps_ritornoSwitch = Empty
		Set tps_sensore = Nothing
		Set tps_muro = Nothing
		tps_angolo = 0
		tps_cesta = -1
		Set tps_ricordo = New tps_Rincorsa
	End Sub

	Public Property Get ForceTrans()
		ForceTrans = tps_forzaTrans
	End Property
	Public Property Let ForceTrans(valore)
		tps_forzaTrans = valore
	End Property

	Public Property Get MinForce()
		MinForce = tps_forzaMinima
	End Property
	Public Property Let MinForce(valore)
		tps_forzaMinima = valore
	End Property

	Public Property Get NailedBalls()
		NailedBalls = tps_chiodi
	End Property
	Public Property Let NailedBalls(valore)
		tps_chiodi = valore
	End Property

	Public Property Get RestSwitch()
		RestSwitch = tps_ritornoSwitch
	End Property
	Public Property Let RestSwitch(valore)
		tps_ritornoSwitch = valore
	End Property

	Public Sub InitCaptive(sensore, muro, ceste, angoloUscita)
		Dim a(0)
		Set tps_sensore = sensore
		Set tps_muro = muro
		If IsArray(ceste) Then
			tps_ceste = ceste
		Else
			Set a(0) = ceste
			tps_ceste = a
		End If
		tps_angolo = angoloUscita
		tps_cesta = tps_Riposo()
	End Sub

	Private Function tps_Riposo()
		Dim n
		n = UBound(tps_ceste)
		If n < 1 Then
			tps_Riposo = 0
		ElseIf tps_chiodi = n Then
			tps_Riposo = n
		Else
			tps_Riposo = n - 1
		End If
	End Function

	Public Function CestaFinale()
		Set CestaFinale = tps_ceste(UBound(tps_ceste))
	End Function

	Private Sub tps_Contatto(valore)
		If IsEmpty(tps_ritornoSwitch) Then Exit Sub
		If tps_ritornoSwitch = "" Then Exit Sub
		If tps_ritornoSwitch = 0 Then Exit Sub
		If valore Then
			Controller.Switch(tps_ritornoSwitch) = True
		Else
			Controller.Switch(tps_ritornoSwitch) = False
		End If
	End Sub

	Private Sub tps_Sposta(origine, destinazione)
		destinazione.CreateSizedBallWithMass tps_raggioPallina, tps_massaPallina
		If Not (origine Is destinazione) Then origine.DestroyBall
	End Sub

	Public Sub Start()
		Dim c
		tps_cesta = tps_Riposo()
		Set c = tps_ceste(tps_cesta)
		c.CreateSizedBallWithMass tps_raggioPallina, tps_massaPallina
		tps_Contatto True
	End Sub

	Public Sub TrigHit(palla)
		If IsObject(palla) Then
			If palla Is Nothing Then
				tps_ricordo.Dimentica
			Else
				tps_ricordo.Ricorda palla.VelX, palla.VelY
			End If
		Else
			tps_ricordo.Dimentica
		End If
	End Sub

	Public Sub BallHit(palla)
		Dim casa, vx, vy, forza, prima, da, ultima, n
		casa = tps_Riposo()
		If tps_cesta = -1 Then Exit Sub
		If tps_ricordo.Dai(vx, vy) Then
			tps_ricordo.Consuma
		Else
			vx = palla.VelX
			vy = palla.VelY
		End If
		Set prima = tps_ceste(0)
		forza = tps_ForzaUrt(prima.X, prima.Y, palla.X, palla.Y, vx, vy, tps_angolo, tps_forzaTrans, tps_forzaMinima)
		If forza < 1 Then Exit Sub
		n = UBound(tps_ceste)
		Set ultima = tps_ceste(n)
		If casa < n Then
			Set da = tps_ceste(casa)
			tps_Sposta da, ultima
			tps_cesta = n
		End If
		ultima.Kick tps_angolo, forza
		tps_cesta = -1
		tps_Contatto False
	End Sub

	Public Sub BallReturn(cesta)
		Dim casa, n
		casa = tps_Riposo()
		n = UBound(tps_ceste)
		If casa <> n Then
			tps_Sposta cesta, tps_ceste(casa)
		End If
		tps_cesta = casa
		tps_Contatto True
	End Sub

	Public Sub Reset()
		tps_Contatto True
	End Sub

	Public Sub CreateEvents(nome)
		Dim u
		If Not (tps_sensore Is Nothing) Then
			ExecuteGlobal "Sub " & tps_sensore.Name & "_Hit()" & vbCrLf & _
				"  " & nome & ".TrigHit ActiveBall" & vbCrLf & _
				"End Sub"
			ExecuteGlobal "Sub " & tps_sensore.Name & "_UnHit()" & vbCrLf & _
				"  " & nome & ".TrigHit 0" & vbCrLf & _
				"End Sub"
		End If
		ExecuteGlobal "Sub " & tps_muro.Name & "_Hit()" & vbCrLf & _
			"  " & nome & ".BallHit ActiveBall" & vbCrLf & _
			"End Sub"
		Set u = tps_ceste(UBound(tps_ceste))
		ExecuteGlobal "Sub " & u.Name & "_Hit()" & vbCrLf & _
			"  " & nome & ".BallReturn " & nome & ".CestaFinale()" & vbCrLf & _
			"End Sub"
	End Sub
End Class
