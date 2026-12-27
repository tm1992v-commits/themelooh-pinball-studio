' SPDX-License-Identifier: GPL-3.0-or-later
' Copyright TheMelooh
' Magneti dei tavoli: presa, spinta da tabella misurata, ritmo unico del tavolo.

' Elenco comune di oggetti che battono (magneti e, in futuro, altri pezzi con Batti e Serve).
Dim tps_battenti
Dim tps_numeroBattenti

' Ritmo unico del tavolo: un battito ogni 10 ms sul timer di ogni sensore acceso.
' Sensore corrente: quello preparato per ultimo, si accende a ogni richiesta di ritmo.
Dim tps_sensoreRitmo

' Sensori per cui esiste gia' la Sub <Nome>_Timer.
Dim tps_sensoriTimer
Dim tps_numeroSensoriTimer

' Tabella misurata della spinta (d/Size -> velocita con Strength 1).
Dim tps_tabellaPronta
Dim tps_Tx
Dim tps_Ty

' Scheda di una pallina presente in un magnete.
Class tps_SchedaPallina
	Public Palla
	Public Conteggio
End Class

' Carica una volta sola la tabella dei punti misurati.
Sub tps_CaricaTabella()
	If tps_tabellaPronta Then Exit Sub
	tps_tabellaPronta = True
	tps_Tx = Array(0.01, 0.015, 0.02, 0.025, 0.03, 0.035, 0.04, 0.045, 0.05, 0.055, 0.06, 0.065, 0.07, 0.075, 0.08, 0.085, 0.09, 0.1, 0.12, 0.14, 0.16, 0.18, 0.2, 0.22, 0.24, 0.26, 0.28, 0.3, 0.32, 0.34, 0.36, 0.38, 0.4, 0.42, 0.44, 0.46, 0.48, 0.5, 0.52, 0.54, 0.56, 0.58, 0.6, 0.62, 0.64, 0.66, 0.68, 0.7, 0.72, 0.74, 0.76, 0.78, 0.8, 0.82, 0.84, 0.86, 0.88, 0.9, 0.92, 0.94, 0.96, 0.98, 1)
	tps_Ty = Array(0, 0, 0.00005, 0.00058, 0.00299, 0.00918, 0.02052, 0.03731, 0.05886, 0.08393, 0.11111, 0.13908, 0.16675, 0.1933, 0.21814, 0.24092, 0.26145, 0.29556, 0.33839, 0.35533, 0.35561, 0.34606, 0.33115, 0.31366, 0.29528, 0.27699, 0.25935, 0.24265, 0.22702, 0.2125, 0.19907, 0.18668, 0.17526, 0.16475, 0.15506, 0.14614, 0.13791, 0.13032, 0.1233, 0.1168, 0.11079, 0.1052, 0.10002, 0.09519, 0.0907, 0.0865, 0.08259, 0.07892, 0.07549, 0.07228, 0.06926, 0.06642, 0.06375, 0.06124, 0.05887, 0.05663, 0.05451, 0.05251, 0.05062, 0.04883, 0.04713, 0.04551, 0.04398)
End Sub

' Curva cubica di Hermite sui punti misurati.
Function tps_Curva(x)
	tps_CaricaTabella
	Dim i, n, x0, x1, y0, y1, h, t, t2, t3, m0, m1
	n = UBound(tps_Tx)
	If x <= tps_Tx(0) Then
		tps_Curva = 0
		Exit Function
	End If
	If x >= tps_Tx(n) Then
		tps_Curva = tps_Ty(n)
		Exit Function
	End If
	For i = 0 To n - 1
		If x <= tps_Tx(i + 1) Then Exit For
	Next
	x0 = tps_Tx(i)
	x1 = tps_Tx(i + 1)
	y0 = tps_Ty(i)
	y1 = tps_Ty(i + 1)
	h = x1 - x0
	If i = 0 Then
		m0 = (y1 - y0) / h
	Else
		m0 = (tps_Ty(i + 1) - tps_Ty(i - 1)) / (tps_Tx(i + 1) - tps_Tx(i - 1))
	End If
	If i + 1 = n Then
		m1 = (y1 - y0) / h
	Else
		m1 = (tps_Ty(i + 2) - tps_Ty(i)) / (tps_Tx(i + 2) - tps_Tx(i))
	End If
	t = (x - x0) / h
	t2 = t * t
	t3 = t2 * t
	tps_Curva = (2 * t3 - 3 * t2 + 1) * y0 + (t3 - 2 * t2 + t) * h * m0 + (-2 * t3 + 3 * t2) * y1 + (t3 - t2) * h * m1
End Function

' Spinta di una pallina: presa al centro oppure velocita verso il centro con perdita dell'1,5%.
Sub tps_Spingi(palla, cx, cy, size, forza, presa)
	Dim dx, dy, d, k, t
	dx = cx - palla.X
	dy = cy - palla.Y
	d = Sqr(dx * dx + dy * dy)
	If d > size Then Exit Sub
	If d < 1 Then Exit Sub
	If presa Then
		If d < 20 Then
			palla.X = cx
			palla.Y = cy
			palla.VelX = 0
			palla.VelY = 0
			Exit Sub
		End If
	End If
	t = tps_Curva(d / size)
	k = forza * t / d
	palla.VelX = palla.VelX * 0.985 + dx * k
	palla.VelY = palla.VelY * 0.985 + dy * k
End Sub

' Crea le Sub di entrata e uscita del sensore.
Sub tps_CreaEventi(nomeEvento, nomeVariabile)
	ExecuteGlobal "Sub " & nomeEvento & "_Hit() : " & nomeVariabile & ".AddBall ActiveBall : End Sub"
	ExecuteGlobal "Sub " & nomeEvento & "_UnHit() : " & nomeVariabile & ".RemoveBall ActiveBall : End Sub"
End Sub

' Registra un oggetto che batte nell'elenco comune.
Sub tps_RegistraBattente(b)
	Dim i, x
	For i = 0 To tps_numeroBattenti - 1
		Set x = tps_battenti(i)
		If x Is b Then Exit Sub
	Next
	If tps_numeroBattenti = 0 Then
		tps_numeroBattenti = 1
		ReDim tps_battenti(0)
	Else
		tps_numeroBattenti = tps_numeroBattenti + 1
		ReDim Preserve tps_battenti(tps_numeroBattenti - 1)
	End If
	Set tps_battenti(tps_numeroBattenti - 1) = b
End Sub

' Accende il ritmo del tavolo: il sensore corrente batte ogni 10 ms.
Sub tps_AccendiRitmo()
	If Not IsObject(tps_sensoreRitmo) Then Exit Sub
	' TimerInterval riscrive sempre il valore e fa ripartire il conteggio (VPX ieditable.cpp 187-195):
	' si scrive solo se non e' gia' 10, cosi' le richieste non spostano il battito.
	If tps_sensoreRitmo.TimerInterval <> 10 Then tps_sensoreRitmo.TimerInterval = 10
	If Not tps_sensoreRitmo.TimerEnabled Then tps_sensoreRitmo.TimerEnabled = True
End Sub

' Spegne il ritmo del tavolo quando nessun oggetto dell'elenco lo vuole piu'.
Sub tps_SpegniRitmo()
	Dim i, b
	For i = 0 To tps_numeroBattenti - 1
		Set b = tps_battenti(i)
		If b.Serve Then Exit Sub
	Next
	If IsObject(tps_sensoreRitmo) Then tps_sensoreRitmo.TimerEnabled = False
End Sub

' Battito del ritmo comune: tutti gli oggetti dell'elenco che hanno Batti e Serve.
Sub tps_BattitoComune()
	Dim i, b
	For i = 0 To tps_numeroBattenti - 1
		Set b = tps_battenti(i)
		b.Batti
	Next
	tps_SpegniRitmo
End Sub

' Prepara il sensore del ritmo: crea la Sub <Nome>_Timer, imposta 10 ms e sceglie il sensore del ritmo.
Function tps_PreparaSensore(sensore)
	Dim i, nome, s, trovato
	If IsArray(sensore) Then
		Set s = sensore(0)
	Else
		Set s = sensore
	End If
	nome = s.Name
	trovato = False
	For i = 0 To tps_numeroSensoriTimer - 1
		If tps_sensoriTimer(i) = nome Then trovato = True
	Next
	If Not trovato Then
		If tps_numeroSensoriTimer = 0 Then
			tps_numeroSensoriTimer = 1
			ReDim tps_sensoriTimer(0)
		Else
			tps_numeroSensoriTimer = tps_numeroSensoriTimer + 1
			ReDim Preserve tps_sensoriTimer(tps_numeroSensoriTimer - 1)
		End If
		tps_sensoriTimer(tps_numeroSensoriTimer - 1) = nome
		ExecuteGlobal "Sub " & nome & "_Timer() : tps_BattitoComune : End Sub"
	End If
	s.TimerInterval = 10
	s.TimerEnabled = False
	Set tps_sensoreRitmo = s
	Set tps_PreparaSensore = s
End Function

Class cvpmMagnet
	Public X
	Public Y
	Public Size
	Public Strength
	Public GrabCenter
	Private tps_su

	Public Property Get MagnetOn()
		MagnetOn = tps_su
	End Property

	Public Property Let MagnetOn(valore)
		If valore Then
			tps_su = True
		Else
			tps_su = False
		End If
	End Property

	Public Sensore
	Public Sensori
	Public Palline

	Public Sub InitMagnet(sensore, forza)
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
		If forza > 14 Then
			Me.GrabCenter = True
		Else
			Me.GrabCenter = False
		End If
		Me.MagnetOn = False
		Me.Palline = Array()
		tps_RegistraBattente Me
		Set Me.Sensore = tps_PreparaSensore(s)
	End Sub

	Public Sub AddBall(palla)
		Dim i, n, scheda, a
		n = UBound(Me.Palline)
		For i = 0 To n
			Set scheda = Me.Palline(i)
			If scheda.Palla Is palla Then
				scheda.Conteggio = scheda.Conteggio + 1
				tps_AccendiRitmo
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
		tps_AccendiRitmo
	End Sub

	Public Sub RemoveBall(palla)
		Dim i, j, n, scheda, a
		n = UBound(Me.Palline)
		For i = 0 To n
			Set scheda = Me.Palline(i)
			If scheda.Palla Is palla Then
				scheda.Conteggio = scheda.Conteggio - 1
				If scheda.Conteggio <= 0 Then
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
				End If
				tps_SpegniRitmo
				Exit Sub
			End If
		Next
	End Sub

	Public Sub AttractBall(palla)
		Dim px, py, ps, pf, pg
		px = Me.X
		py = Me.Y
		ps = Me.Size
		pf = Me.Strength
		pg = Me.GrabCenter
		tps_Spingi palla, px, py, ps, pf, pg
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
		Serve = (UBound(Me.Palline) >= 0)
	End Function

	Public Sub Batti()
		If Not Me.MagnetOn Then Exit Sub
		Dim i, j, n, scheda, palla, a, px, py, ps, pf, pg
		px = Me.X
		py = Me.Y
		ps = Me.Size
		pf = Me.Strength
		pg = Me.GrabCenter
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
				tps_Spingi palla, px, py, ps, pf, pg
				i = i + 1
			End If
		Loop
	End Sub
End Class
