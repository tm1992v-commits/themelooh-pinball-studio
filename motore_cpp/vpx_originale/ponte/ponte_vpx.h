// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - bridge between our GDExtension (StaticiVPX) and the ORIGINAL VPX hit objects (GPL files in
// ../vpx/, compiled unchanged). Plain C++ types only, so the Godot code and the VPX code never see each other's
// headers. The VPX objects are built once (Mondo) and tested with their own HitTest. Our own code, GPL-3.0-or-later.
#pragma once

namespace ponte_vpx {

struct Coll {
	float hitdistance = 0.f;
	float nx = 0.f, ny = 0.f, nz = 0.f;
	float hit_org_normalvelocity = 0.f;
	bool is_contact = false;
};

struct Palla {
	float pos[3];
	float vel[3];
	float radius;
};

struct Mondo; // the original VPX hit objects of one table

Mondo *crea();
void distruggi(Mondo *m);
// tipo = our object kind (UrtiVPX.Tipo: 0 normal, 4 spinner, 5 gate, 6 hit target, 7 primitive, 8 trigger, 9 kicker).
// Each function returns the handle of the new VPX object.
int linea(Mondo *m, const float v1[2], const float v2[2], float zlow, float zhigh, int tipo, bool end_tol, bool p109);
int cerchio(Mondo *m, const float centro[2], float raggio, float zlow, float zhigh, int tipo, bool p109);
int linea_z(Mondo *m, const float xy[2], float zlow, float zhigh, int tipo, bool p109);
int punto(Mondo *m, const float p[3], int tipo, bool p109);
int linea_3d(Mondo *m, const float a[3], const float b[3], int tipo, bool p109); // wire of a wire ramp
// triangles and polygons: `atteso` = the normal our loader computed; if VPX's own normal points the other way the
// vertex order is reversed (VPX wants counter-clockwise) and `girato` says so. A degenerate triangle returns -1.
int triangolo(Mondo *m, const float a[3], const float b[3], const float c[3], const float atteso[3], int tipo, bool p109, bool &girato);
int poligono(Mondo *m, const float *xyz, int n, const float atteso[3], int tipo, bool p109, bool &girato);
// the VPX HitTest of object h
float prova(const Mondo *m, int h, const Palla &b, float dtime, Coll &c);

} // namespace ponte_vpx
