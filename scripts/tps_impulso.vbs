' SPDX-License-Identifier: GPL-3.0-or-later
' Copyright TheMelooh
' Lancio a impulso: da' velocita' verso l'alto (Y negativa) alle palline sopra un sensore.
' La carica si conta in battiti del ritmo comune; la frazione si ricava solo quando serve.

Class cvpmImpulseP
	Public X
	Public Y
	Public Size
	Public Strength
	Public Sensore
	Public Sensori
	Public Palline
	Private tps_secondi
	Private tps_battiti
	Private tps_inCrescita
	Private tps_caso
	Private tps_numeroSwitch
	Private tps_haSwitch
	Private tps_suonoEntrata
	Private tps_suonoCon
	Private tps_suonoVuoto
	Private tps_pallinaDentro

	Public Sub InitImpulseP(sensore, forza, secondi)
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
		Me.Strength = forza
		tps_secondi = secondi
		tps_battiti = 0
		tps_inCrescita = False
		tps_caso = 0
		tps_numeroSwitch = 0
		tps_haSwitch = False
		tps_suonoEntrata = ""
		tps_suonoCon = ""
		tps_suonoVuoto = ""
		tps_pallinaDentro = False
		Me.Palline = Array()
		tps_RegistraBattente Me
		Set Me.Sensore = tps_PreparaSensore(s)
	End Sub

	Public Sub Random(ampiezza)
		tps_caso = ampiezza
	End Sub

	Public Sub InitEntrySnd(suono)
		tps_suonoEntrata = suono
	End Sub

	Public Sub InitExitSnd(conPallina, vuoto)
		tps_suonoCon = conPallina
		tps_suonoVuoto = vuoto
	End Sub

	Public Sub Switch(numero)
		tps_numeroSwitch = numero
		tps_haSwitch = True
	End Sub

	Public Property Get BallOn()
		If tps_pallinaDentro Then
			BallOn = 1
		Else
			BallOn = 0
		End If
	End Property

	Public Property Let BallOn(valore)
		If valore Then
			tps_pallinaDentro = True
		Else
			tps_pallinaDentro = False
		End If
	End Property

	' Vero solo mentre la carica sale.
	Public Property Get Serve()
		Serve = tps_inCrescita
	End Property

	' Battito del ritmo comune: un passo di carica finche' non si arriva a piena (o appena oltre).
	Public Sub Batti()
		If Not tps_inCrescita Then Exit Sub
		If tps_secondi <= 0 Then
			tps_inCrescita = False
			Exit Sub
		End If
		If tps_battiti * 0.01 >= tps_secondi - 0.000000001 Then
			tps_inCrescita = False
			Exit Sub
		End If
		tps_battiti = tps_battiti + 1
		If tps_battiti * 0.01 >= tps_secondi - 0.000000001 Then tps_inCrescita = False
	End Sub

	Public Sub Pullback()
		If tps_suonoEntrata <> "" Then PlaySound tps_suonoEntrata
		tps_battiti = 0
		If tps_secondi > 0 Then
			tps_inCrescita = True
		Else
			tps_inCrescita = False
		End If
		tps_AccendiRitmo
	End Sub

	Public Sub PullbackandRetract()
		Me.Pullback
	End Sub

	Public Sub AddBall(palla)
		Dim i, n, scheda, a
		n = UBound(Me.Palline)
		For i = 0 To n
			Set scheda = Me.Palline(i)
			If scheda.Palla Is palla Then
				scheda.Conteggio = scheda.Conteggio + 1
				tps_Entrata
				Exit Sub
			End If
		Next
		Set scheda = New tps_SchedaPallina
		Set scheda.Palla = palla
		scheda.Conteggio = 1
		a = Me.Palline
		ReDim Preserve a(n + 1)
		Set a(n + 1) = scheda
		Me.Palline = a
		tps_Entrata
	End Sub

	Private Sub tps_Entrata()
		tps_pallinaDentro = True
		If tps_haSwitch Then Controller.Switch(tps_numeroSwitch) = 1
		tps_AccendiRitmo
	End Sub

	Private Sub tps_TogliVoce(i)
		Dim j, n, a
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
	End Sub

	Public Sub RemoveBall(palla)
		Dim i, n, scheda
		n = UBound(Me.Palline)
		For i = 0 To n
			Set scheda = Me.Palline(i)
			If scheda.Palla Is palla Then
				scheda.Conteggio = scheda.Conteggio - 1
				If scheda.Conteggio <= 0 Then tps_TogliVoce i
				Exit For
			End If
		Next
		tps_pallinaDentro = False
		If tps_haSwitch Then Controller.Switch(tps_numeroSwitch) = 0
		tps_SpegniRitmo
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

	' Velocita del tiro automatico: forza piena piu' un pezzo a caso, con un solo Rnd.
	Private Function tps_VelocitaCaso()
		Dim r
		r = Rnd
		tps_VelocitaCaso = -Me.Strength + r * tps_caso
	End Function

	Public Sub AutoFire()
		Dim vel
		vel = tps_VelocitaCaso()
		tps_Tira vel
	End Sub

	Public Sub Fire()
		Dim r, carica, passo, vel
		If tps_secondi <= 0 Then
			Me.AutoFire
			Exit Sub
		End If
		r = Rnd
		passo = 0.01 / tps_secondi
		carica = tps_battiti * 0.01 / tps_secondi
		vel = -(carica + (r - 0.5) * tps_caso * passo) * Me.Strength
		tps_Tira vel
	End Sub

	' Tiro: azzera la carica, suona, spinge le palline presenti con la velocita' gia' decisa.
	Private Sub tps_Tira(vel)
		Dim i, n, p
		tps_battiti = 0
		tps_inCrescita = False
		If tps_pallinaDentro Then
			If tps_suonoCon <> "" Then PlaySound tps_suonoCon
		Else
			If tps_suonoVuoto <> "" Then PlaySound tps_suonoVuoto
		End If
		n = UBound(Me.Palline)
		For i = n To 0 Step -1
			Set p = Me.Palline(i).Palla
			If p.X >= 0 Then
				p.VelY = vel
			Else
				tps_TogliVoce i
			End If
		Next
		tps_SpegniRitmo
	End Sub
End Class
