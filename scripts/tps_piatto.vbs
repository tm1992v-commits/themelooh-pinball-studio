' SPDX-License-Identifier: GPL-3.0-or-later
' Copyright TheMelooh
' Piatto rotante dei tavoli: velocita' a passi, trascinamento delle palline, eventi del sensore.

Class cvpmTurntable
	Public X
	Public Y
	Public Size
	Public Sensore
	Public Sensori
	Public Palline
	Private tps_speed
	Private tps_maxSpeed
	Private tps_spinUp
	Private tps_spinDown
	Private tps_motorOn
	Private tps_spinCW

	Private Sub Class_Initialize()
		tps_AccendiRitmo
	End Sub

	Public Property Get Speed()
		Speed = tps_speed
	End Property

	Public Property Let Speed(valore)
		tps_speed = valore
	End Property

	Public Property Get MaxSpeed()
		MaxSpeed = tps_maxSpeed
	End Property

	Public Property Let MaxSpeed(valore)
		tps_maxSpeed = valore
	End Property

	Public Property Get SpinUp()
		SpinUp = tps_spinUp
	End Property

	Public Property Let SpinUp(valore)
		tps_spinUp = valore
	End Property

	Public Property Get SpinDown()
		SpinDown = tps_spinDown
	End Property

	Public Property Let SpinDown(valore)
		tps_spinDown = valore
	End Property

	Public Property Get MotorOn()
		MotorOn = tps_motorOn
	End Property

	Public Property Let MotorOn(valore)
		If valore Then
			tps_motorOn = True
		Else
			tps_motorOn = False
		End If
		tps_AccendiRitmo
	End Property

	Public Property Get SpinCW()
		SpinCW = tps_spinCW
	End Property

	Public Property Let SpinCW(valore)
		If valore Then
			tps_spinCW = True
		Else
			tps_spinCW = False
		End If
	End Property

	Public Sub SolMotorState(orario, acceso)
		Me.SpinCW = orario
		Me.MotorOn = acceso
		tps_AccendiRitmo
	End Sub

	Public Sub InitTurntable(sensore, velocitaMassima)
		Dim s
		If IsArray(sensore) Then
			Set s = sensore(0)
			Me.Sensori = sensore
		Else
			Set s = sensore
			Set Me.Sensori = sensore
		End If
		Me.X = s.X
		Me.Y = s.Y
		Me.Size = s.Radius
		tps_spinUp = 10
		tps_spinDown = 4
		tps_maxSpeed = velocitaMassima
		tps_motorOn = False
		tps_spinCW = True
		tps_speed = 0
		Me.Palline = Array()
		tps_RegistraBattente Me
		Set Me.Sensore = tps_PreparaSensore(s)
		tps_AccendiRitmo
	End Sub

	Public Sub AddBall(palla)
		Dim i, n, scheda, a
		n = UBound(Me.Palline)
		For i = 0 To n
			Set scheda = Me.Palline(i)
			If scheda.Palla Is palla Then
				tps_AccendiRitmo
				Exit Sub
			End If
		Next
		Set scheda = New tps_SchedaPallina
		Set scheda.Palla = palla
		a = Me.Palline
		ReDim Preserve a(n + 1)
		Set a(n + 1) = scheda
		Me.Palline = a
		tps_AccendiRitmo
	End Sub

	Public Sub RemoveBall(palla)
		Dim i, j, n, scheda, a
		n = UBound(Me.Palline)
		For i = 0 To n
			Set scheda = Me.Palline(i)
			If scheda.Palla Is palla Then
				If n = 0 Then
					Me.Palline = Array()
				Else
					a = Me.Palline
					For j = i To n - 1
						Set a(j) = a(j + 1)
					Next
					ReDim Preserve a(n - 1)
					Me.Palline = a
				End If
				tps_SpegniRitmo
				Exit Sub
			End If
		Next
	End Sub

	Public Sub AffectBall(palla)
		Dim dx, dy, d
		dx = palla.X - Me.X
		dy = palla.Y - Me.Y
		d = Sqr(dx * dx + dy * dy)
		If d < 1 Then Exit Sub
		If d > Me.Size Then Exit Sub
		palla.VelX = palla.VelX - dy * tps_speed / 8000
		palla.VelY = palla.VelY + dx * tps_speed / 8000
	End Sub

	Public Property Get Balls()
		Dim n, i, r, p
		n = UBound(Me.Palline)
		If n < 0 Then
			Balls = Array()
		Else
			ReDim r(n)
			For i = 0 To n
				Set p = Me.Palline(i).Palla
				Set r(i) = p
			Next
			Balls = r
		End If
	End Property

	Public Sub CreateEvents(nome)
		Dim i, s
		If IsArray(Me.Sensori) Then
			For i = 0 To UBound(Me.Sensori)
				Set s = Me.Sensori(i)
				tps_CreaEventi s.Name, nome
			Next
		Else
			Set s = Me.Sensori
			tps_CreaEventi s.Name, nome
		End If
	End Sub

	Public Function Serve()
		Serve = True
	End Function

	Public Sub Batti()
		Dim voluta, passo, d, i, j, n, scheda, palla, a
		If tps_motorOn Then
			voluta = tps_maxSpeed
			If Not tps_spinCW Then voluta = -voluta
			passo = tps_spinUp / 100
		Else
			voluta = 0
			passo = tps_spinDown / 100
		End If
		d = voluta - tps_speed
		If passo > Abs(d) Then passo = Abs(d)
		tps_speed = tps_speed + passo * Sgn(d)
		If tps_speed = 0 Then Exit Sub
		i = 0
		Do While i <= UBound(Me.Palline)
			Set scheda = Me.Palline(i)
			Set palla = scheda.Palla
			If palla.X < 0 Then
				n = UBound(Me.Palline)
				If n = 0 Then
					Me.Palline = Array()
				Else
					a = Me.Palline
					For j = i To n - 1
						Set a(j) = a(j + 1)
					Next
					ReDim Preserve a(n - 1)
					Me.Palline = a
				End If
			Else
				Me.AffectBall palla
				i = i + 1
			End If
		Loop
	End Sub
End Class
