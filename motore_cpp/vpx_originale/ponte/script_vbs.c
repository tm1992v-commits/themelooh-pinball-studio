// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - bridge to the VBScript engine of VUPIICS (libwinevbs, LGPL-2.1-or-later). Our own code,
// written from scratch following the API example src/winevbs_test.c of libwinevbs (LGPL-2.1-or-later): a site, an
// IDispatch object "Debug" with Print, CoCreateInstance(CLSID_VBScript), AddNamedItem, ParseScriptText.
// The library is loaded at runtime (dlopen/dlsym) so the extension also builds and runs without it.
// Our own code, GPL-3.0-or-later.
#ifndef _GNU_SOURCE
#define _GNU_SOURCE // locale_t in the Wine headers
#endif
#ifndef COBJMACROS
#define COBJMACROS
#endif
#if !defined(INITGUID) && !defined(__EMSCRIPTEN__) // web: libwinevbs is in the same binary and already defines them
#define INITGUID
#endif

#include "libwinevbs.h"
#include "script_vbs.h"

#ifndef __EMSCRIPTEN__
#include <dlfcn.h>
#endif
#include <oleauto.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#if defined(__linux__) || defined(__EMSCRIPTEN__)
#include <wchar.h>
#endif

DEFINE_GUID(CLSID_VBScript, 0xb54f3741, 0x5b07, 0x11cf, 0xa4, 0xb0, 0x0, 0xaa, 0x0, 0x4a, 0x55, 0xe8);

// Functions taken from the library with dlsym (only the ones the bridge uses).
typedef void (*t_libwinevbs_init)(const libwinevbs_callbacks_t *);
typedef HRESULT (WINAPI *t_CoCreateInstance)(REFCLSID, LPUNKNOWN, DWORD, REFIID, LPVOID *);
typedef BSTR (WINAPI *t_SysAllocString)(const OLECHAR *);
typedef void (WINAPI *t_SysFreeString)(BSTR);
typedef void (WINAPI *t_VariantInit)(VARIANT *);
typedef HRESULT (WINAPI *t_VariantClear)(VARIANT *);
typedef HRESULT (WINAPI *t_VariantChangeType)(VARIANTARG *, const VARIANTARG *, USHORT, VARTYPE);
// TPS (E14b, 20/12/2026): game clock of the script engine (libwinevbs wine.c: VBScript's Randomize seeds Rnd with
// GetTickCount). Optional: if the library does not export it, the script engine keeps the PC clock.
typedef void (*t_set_clock_ms)(double);
#if defined(__EMSCRIPTEN__)
// libwinevbs src/wine.c: game clock for VBScript Randomize (no header declares it).
extern void winevbs_set_clock_ms(double);
#include <objbase.h>
#endif

static void *g_lib = NULL;
static int g_caricata = 0;
static t_libwinevbs_init p_init = NULL;
static t_CoCreateInstance p_CoCreateInstance = NULL;
static t_SysAllocString p_SysAllocString = NULL;
static t_SysFreeString p_SysFreeString = NULL;
static t_VariantInit p_VariantInit = NULL;
static t_VariantClear p_VariantClear = NULL;
static t_VariantChangeType p_VariantChangeType = NULL;
static t_set_clock_ms p_set_clock_ms = NULL;

typedef struct OggettoDebug {
	IDispatchVtbl *lpVtbl;
} OggettoDebug;

typedef struct Sito {
	IActiveScriptSiteVtbl *lpVtbl;
} Sito;

typedef struct Motore Motore;

// One table piece exposed to the script as an IDispatch object (nome NULL = unnamed piece).
typedef struct Pezzo {
	IDispatchVtbl *lpVtbl;
	Motore *motore;
	int parte;
	WCHAR *nome;
	WCHAR *classe; // class name (IDL coclass) returned by TypeName(); NULL = none -> "Object"
	int globale; // added with SCRIPTITEM_GLOBALMEMBERS: GetIDsOfNames asks the host if the member exists
	unsigned char *esiste; // per member index: 1 = host confirmed the member exists in this call
	int cap_esiste;
} Pezzo;

struct Motore {
	IActiveScriptParse *parser;
	IActiveScript *engine;
	OggettoDebug debug;
	Sito sito;
	char **righe;
	int n_righe;
	int cap_righe;
	char errore[1024];
	Pezzo **pezzi;
	int n_pezzi;
	int cap_pezzi;
	Pezzo **per_parte; // piece index by part; the first created piece wins
	int cap_per_parte;
	IDispatch **estranei; // foreign objects (e.g. VBScript class instances) kept alive for the host
	int n_estranei;
	int cap_estranei;
	char **membri; // lowercase member names, index = dispid - DISPID_BASE
	int n_membri;
	int cap_membri;
	int *hash_membri; // open addressing: member index + 1, 0 = empty
	int cap_hash;
	sv_chiamata_t chiamata_fn;
	void *chiamata_utente;
};

static IDispatchVtbl g_pezzo_vtbl;

static Motore *da_debug(IDispatch *iface) { return (Motore *)((char *)iface - offsetof(Motore, debug)); }
static Motore *da_sito(IActiveScriptSite *iface) { return (Motore *)((char *)iface - offsetof(Motore, sito)); }

// UTF-8 <-> WCHAR (WCHAR is wchar_t, 4 bytes, with WINE_UNICODE_NATIVE). No locale calls: Godot keeps its own.
#if defined(__linux__) || defined(__EMSCRIPTEN__)
_Static_assert(sizeof(WCHAR) == 4, "WCHAR must be 32-bit (WINE_UNICODE_NATIVE on Linux)");
#endif

static WCHAR *utf8_a_wide(const char *s)
{
	size_t n = strlen(s);
	WCHAR *w = (WCHAR *)malloc((n + 1) * sizeof(WCHAR));
	if (!w)
		return NULL;
	size_t i = 0, j = 0;
	while (i < n) {
		unsigned char c = (unsigned char)s[i];
		unsigned int cp;
		if (c < 0x80) {
			cp = c;
			i += 1;
		} else if ((c & 0xE0) == 0xC0 && i + 1 < n) {
			cp = ((unsigned int)(c & 0x1F) << 6) | ((unsigned int)s[i + 1] & 0x3F);
			i += 2;
		} else if ((c & 0xF0) == 0xE0 && i + 2 < n) {
			cp = ((unsigned int)(c & 0x0F) << 12) | (((unsigned int)s[i + 1] & 0x3F) << 6) | ((unsigned int)s[i + 2] & 0x3F);
			i += 3;
		} else if ((c & 0xF8) == 0xF0 && i + 3 < n) {
			cp = ((unsigned int)(c & 0x07) << 18) | (((unsigned int)s[i + 1] & 0x3F) << 12) |
				(((unsigned int)s[i + 2] & 0x3F) << 6) | ((unsigned int)s[i + 3] & 0x3F);
			i += 4;
		} else {
			cp = 0xFFFD;
			i += 1;
		}
		w[j++] = (WCHAR)cp;
	}
	w[j] = 0;
	return w;
}

static char *wide_a_utf8(const WCHAR *w)
{
	size_t n = 0;
	while (w[n])
		n++;
	char *out = (char *)malloc(n * 4 + 1);
	if (!out)
		return NULL;
	size_t j = 0;
	for (size_t i = 0; i < n; i++) {
		unsigned int cp = (unsigned int)w[i];
		if (cp < 0x80) {
			out[j++] = (char)cp;
		} else if (cp < 0x800) {
			out[j++] = (char)(0xC0 | (cp >> 6));
			out[j++] = (char)(0x80 | (cp & 0x3F));
		} else if (cp < 0x10000) {
			out[j++] = (char)(0xE0 | (cp >> 12));
			out[j++] = (char)(0x80 | ((cp >> 6) & 0x3F));
			out[j++] = (char)(0x80 | (cp & 0x3F));
		} else {
			out[j++] = (char)(0xF0 | (cp >> 18));
			out[j++] = (char)(0x80 | ((cp >> 12) & 0x3F));
			out[j++] = (char)(0x80 | ((cp >> 6) & 0x3F));
			out[j++] = (char)(0x80 | (cp & 0x3F));
		}
	}
	out[j] = 0;
	return out;
}

// ASCII case-insensitive compare (VBScript names are case-insensitive).
static int uguale_nocase(const WCHAR *a, const WCHAR *b)
{
	for (;; a++, b++) {
		WCHAR ca = *a, cb = *b;
		if (ca >= 'A' && ca <= 'Z')
			ca += 'a' - 'A';
		if (cb >= 'A' && cb <= 'Z')
			cb += 'a' - 'A';
		if (ca != cb)
			return 0;
		if (!ca)
			return 1;
	}
}

// UTF-8 lowercase (ASCII only) copy of a wide string; malloc'ed.
static char *utf8_minuscolo(const WCHAR *w)
{
	char *u = wide_a_utf8(w);
	if (!u)
		return NULL;
	for (char *p = u; *p; p++) {
		if (*p >= 'A' && *p <= 'Z')
			*p += 'a' - 'A';
	}
	return u;
}

// Indexes a piece by part (the first created piece of a part wins).
static void indicizza_pezzo(Motore *m, Pezzo *p)
{
	if (!m || !p || p->parte < 0 || p->parte >= 1000000)
		return;
	if (p->parte >= m->cap_per_parte) {
		int cap = m->cap_per_parte ? m->cap_per_parte : 64;
		while (cap <= p->parte)
			cap *= 2;
		Pezzo **r = (Pezzo **)realloc(m->per_parte, (size_t)cap * sizeof(Pezzo *));
		if (!r)
			return;
		memset(r + m->cap_per_parte, 0, (size_t)(cap - m->cap_per_parte) * sizeof(Pezzo *));
		m->per_parte = r;
		m->cap_per_parte = cap;
	}
	if (!m->per_parte[p->parte])
		m->per_parte[p->parte] = p;
}

// Removes a piece from the part index; the linear scan still finds any other piece of that part.
static void deindicizza_pezzo(Motore *m, Pezzo *p)
{
	if (!m || !p || p->parte < 0 || p->parte >= m->cap_per_parte)
		return;
	if (m->per_parte[p->parte] == p)
		m->per_parte[p->parte] = NULL;
}

// Piece of a part, or NULL if no piece was created for it yet.
static Pezzo *pezzo_per_parte(Motore *m, int parte)
{
	if (!m)
		return NULL;
	if (parte >= 0 && parte < m->cap_per_parte && m->per_parte[parte])
		return m->per_parte[parte];
	for (int i = 0; i < m->n_pezzi; i++) {
		if (m->pezzi[i]->parte == parte)
			return m->pezzi[i];
	}
	return NULL;
}

// Creates an unnamed piece (no AddNamedItem) and stores it in the engine list.
static Pezzo *crea_pezzo_anonimo(Motore *m, int parte)
{
	if (!m)
		return NULL;
	if (m->n_pezzi == m->cap_pezzi) {
		int cap = m->cap_pezzi ? m->cap_pezzi * 2 : 16;
		Pezzo **r = (Pezzo **)realloc(m->pezzi, (size_t)cap * sizeof(Pezzo *));
		if (!r)
			return NULL;
		m->pezzi = r;
		m->cap_pezzi = cap;
	}
	Pezzo *p = (Pezzo *)calloc(1, sizeof(Pezzo));
	if (!p)
		return NULL;
	p->lpVtbl = &g_pezzo_vtbl;
	p->motore = m;
	p->parte = parte;
	p->nome = NULL;
	m->pezzi[m->n_pezzi++] = p;
	indicizza_pezzo(m, p);
	return p;
}

// Keeps a foreign IDispatch with AddRef; returns its index in the engine table (or -1).
static int estraneo_aggiungi(Motore *m, IDispatch *disp)
{
	for (int i = 0; i < m->n_estranei; i++) {
		if (m->estranei[i] == disp)
			return i;
	}
	if (m->n_estranei == m->cap_estranei) {
		int cap = m->cap_estranei ? m->cap_estranei * 2 : 8;
		IDispatch **r = (IDispatch **)realloc(m->estranei, (size_t)cap * sizeof(IDispatch *));
		if (!r)
			return -1;
		m->estranei = r;
		m->cap_estranei = cap;
	}
	disp->lpVtbl->AddRef(disp);
	m->estranei[m->n_estranei] = disp;
	return m->n_estranei++;
}

int sv_estraneo_aggiungi(void *handle, void *disp)
{
	Motore *m = (Motore *)handle;
	if (!m || !disp)
		return -1;
	return estraneo_aggiungi(m, (IDispatch *)disp);
}

// VARIANT -> sv_valore. Text is malloc'ed (caller frees when tipo == 3 or tipo == 7).
// Tipo 4 = our piece (numero = parte); tipo 5 = foreign object (numero = index in m->estranei).
// Tipo 7 = elenco di numeri (testo = numeri separati da virgola, separatore decimale il punto).
static void variante_a_valore(Motore *m, const VARIANT *v, sv_valore *out)
{
	out->tipo = 0;
	out->numero = 0.0;
	out->testo = NULL;
	if (!v)
		return;
	if (v->vt & VT_ARRAY) {
		// Elenco a una dimensione di Variant (VBScript Array): vale prima del blocco VT_BYREF.
		SAFEARRAY *sa = (v->vt & VT_BYREF) ? *(SAFEARRAY **)v->byref : v->parray;
		if (!sa || sa->cDims != 1 || (sa->fFeatures & FADF_VARIANT) == 0 || sa->cbElements != sizeof(VARIANT))
			return;
		ULONG n = sa->rgsabound[0].cElements;
		if (n > 4096)
			return;
		if (n == 0) {
			// Elenco vuoto = testo vuoto.
			char *vuoto = (char *)malloc(1);
			if (!vuoto)
				return;
			vuoto[0] = '\0';
			out->tipo = 7;
			out->testo = vuoto;
			return;
		}
		const VARIANT *el = (const VARIANT *)sa->pvData;
		if (!el)
			return;
		char *buf = (char *)malloc((size_t)n * 32 + 1);
		if (!buf)
			return;
		size_t len = 0;
		for (ULONG i = 0; i < n; i++) {
			sv_valore ev;
			variante_a_valore(m, &el[i], &ev);
			double d = 0.0;
			if (ev.tipo == 1 || ev.tipo == 2 || ev.tipo == 6)
				d = ev.numero;
			else if ((ev.tipo == 3 || ev.tipo == 7) && ev.testo)
				free((void *)ev.testo);
			// Testo e oggetti contano 0.
			if (i > 0)
				buf[len++] = ',';
			if (d >= -9007199254740992.0 && d <= 9007199254740992.0 && d == (double)(long long)d)
				len += (size_t)snprintf(buf + len, 32, "%lld", (long long)d);
			else {
				char num[32];
				snprintf(num, sizeof(num), "%.17g", d);
				for (char *q = num; *q; q++)
					buf[len++] = (*q == ',') ? '.' : *q;
			}
		}
		buf[len] = '\0';
		out->tipo = 7;
		out->testo = buf;
		return;
	}
	if (v->vt & VT_BYREF) {
		VARTYPE base = (VARTYPE)(v->vt & ~VT_BYREF);
		if (!v->byref)
			return;
		if (base == VT_VARIANT) {
			variante_a_valore(m, (const VARIANT *)v->byref, out);
			return;
		}
		// Dereference the pointed-to value into a plain VARIANT.
		VARIANT tmp;
		memset(&tmp, 0, sizeof(tmp));
		tmp.vt = base;
		switch (base) {
		case VT_DISPATCH: tmp.pdispVal = *(IDispatch **)v->byref; break;
		case VT_BSTR: tmp.bstrVal = *(BSTR *)v->byref; break;
		case VT_BOOL: tmp.boolVal = *(VARIANT_BOOL *)v->byref; break;
		case VT_I1: tmp.cVal = *(CHAR *)v->byref; break;
		case VT_UI1: tmp.bVal = *(BYTE *)v->byref; break;
		case VT_I2: tmp.iVal = *(SHORT *)v->byref; break;
		case VT_UI2: tmp.uiVal = *(USHORT *)v->byref; break;
		case VT_I4: tmp.lVal = *(LONG *)v->byref; break;
		case VT_UI4: tmp.ulVal = *(ULONG *)v->byref; break;
		case VT_INT: tmp.intVal = *(INT *)v->byref; break;
		case VT_UINT: tmp.uintVal = *(UINT *)v->byref; break;
		case VT_I8: tmp.llVal = *(LONGLONG *)v->byref; break;
		case VT_UI8: tmp.ullVal = *(ULONGLONG *)v->byref; break;
		case VT_R4: tmp.fltVal = *(FLOAT *)v->byref; break;
		case VT_R8: tmp.dblVal = *(DOUBLE *)v->byref; break;
		case VT_DATE: tmp.date = *(DATE *)v->byref; break;
		case VT_CY: tmp.cyVal = *(CY *)v->byref; break;
		case VT_DECIMAL: tmp.decVal = *(DECIMAL *)v->byref; break;
		default: return;
		}
		variante_a_valore(m, &tmp, out);
		return;
	}
	switch (v->vt) {
	case VT_EMPTY:
	case VT_NULL:
		return;
	case VT_BOOL:
		out->tipo = 2;
		out->numero = (v->boolVal != VARIANT_FALSE) ? 1.0 : 0.0;
		return;
	case VT_BSTR:
		out->tipo = 3;
		out->testo = v->bstrVal ? wide_a_utf8(v->bstrVal) : NULL;
		return;
	case VT_DISPATCH:
		if (!v->pdispVal)
			return;
		if (v->pdispVal->lpVtbl == &g_pezzo_vtbl) {
			Pezzo *p = (Pezzo *)v->pdispVal;
			out->tipo = 4;
			out->numero = (double)p->parte;
		} else if (m) {
			int idx = estraneo_aggiungi(m, v->pdispVal);
			if (idx >= 0) {
				out->tipo = 5;
				out->numero = (double)idx;
			}
		}
		return;
	case VT_I1:
	case VT_UI1:
	case VT_I2:
	case VT_UI2:
	case VT_I4:
	case VT_UI4:
	case VT_INT:
	case VT_UINT:
	case VT_I8:
	case VT_UI8:
	case VT_R4:
	case VT_R8:
	case VT_CY:
	case VT_DECIMAL:
	case VT_DATE: {
		VARIANT tmp;
		p_VariantInit(&tmp);
		if (SUCCEEDED(p_VariantChangeType(&tmp, v, 0, VT_R8))) {
			out->tipo = 1;
			out->numero = tmp.dblVal;
		}
		p_VariantClear(&tmp);
		return;
	}
	default:
		return;
	}
}

// sv_valore -> VARIANT (result owned by the caller, cleared with VariantClear). 1 = ok.
static int valore_a_variante(Motore *m, const sv_valore *v, VARIANT *out)
{
	p_VariantInit(out);
	if (!v)
		return 1;
	switch (v->tipo) {
	case 4: {
		// Our piece: reuse the one of that part or create an unnamed one (e.g. a new ball).
		int parte = (int)v->numero;
		Pezzo *p = pezzo_per_parte(m, parte);
		if (!p)
			p = crea_pezzo_anonimo(m, parte);
		if (!p)
			return 0;
		out->vt = VT_DISPATCH;
		out->pdispVal = (IDispatch *)p;
		p->lpVtbl->AddRef(out->pdispVal);
		return 1;
	}
	case 5: {
		int idx = (int)v->numero;
		if (!m || idx < 0 || idx >= m->n_estranei)
			return 0;
		out->vt = VT_DISPATCH;
		out->pdispVal = m->estranei[idx];
		out->pdispVal->lpVtbl->AddRef(out->pdispVal);
		return 1;
	}
	case 1: {
		double d = v->numero;
		if (d >= -2147483648.0 && d <= 2147483647.0 && d == (double)(long long)d) {
			out->vt = VT_I4;
			out->lVal = (LONG)(long long)d;
		} else {
			out->vt = VT_R8;
			out->dblVal = d;
		}
		return 1;
	}
	case 8:
		// Nessun oggetto (Nothing): VT_DISPATCH con puntatore NULL.
		out->vt = VT_DISPATCH;
		out->pdispVal = NULL;
		return 1;
	case 6:
		// Single (VT_R4): proprietà e metodi float dell'IDL di VUPIICS (S3b), come li dà VPX.
		out->vt = VT_R4;
		out->fltVal = (float)v->numero;
		return 1;
	case 2:
		out->vt = VT_BOOL;
		out->boolVal = (v->numero != 0.0) ? VARIANT_TRUE : VARIANT_FALSE;
		return 1;
	case 3: {
		WCHAR *w = utf8_a_wide(v->testo ? v->testo : "");
		if (!w)
			return 0;
		out->vt = VT_BSTR;
		out->bstrVal = p_SysAllocString(w);
		free(w);
		if (!out->bstrVal) {
			out->vt = VT_EMPTY;
			return 0;
		}
		return 1;
	}
	default:
		return 1;
	}
}

// ---- IEnumVARIANT over a script collection: asks the host "count" then "item" [i] ----
typedef struct Enumeratore {
	IEnumVARIANTVtbl *lpVtbl;
	Motore *motore;
	int parte;
	int quanti;
	int indice;
	LONG rif;
} Enumeratore;

static IEnumVARIANTVtbl g_enum_vtbl;

static HRESULT WINAPI enum_qi(IEnumVARIANT *iface, REFIID riid, void **ppv)
{
	if (IsEqualGUID(riid, &IID_IUnknown) || IsEqualGUID(riid, &IID_IEnumVARIANT)) {
		Enumeratore *e = (Enumeratore *)iface;
		e->rif++;
		*ppv = iface;
		return S_OK;
	}
	if (ppv)
		*ppv = NULL;
	return E_NOINTERFACE;
}

static ULONG WINAPI enum_addref(IEnumVARIANT *iface)
{
	Enumeratore *e = (Enumeratore *)iface;
	return (ULONG)++e->rif;
}

static ULONG WINAPI enum_release(IEnumVARIANT *iface)
{
	Enumeratore *e = (Enumeratore *)iface;
	LONG r = --e->rif;
	if (r <= 0)
		free(e);
	return (ULONG)(r > 0 ? r : 0);
}

static HRESULT WINAPI enum_next(IEnumVARIANT *iface, ULONG celt, VARIANT *rgVar, ULONG *pCeltFetched)
{
	Enumeratore *e = (Enumeratore *)iface;
	Motore *m = e->motore;
	ULONG fatti = 0;
	if (pCeltFetched)
		*pCeltFetched = 0;
	if (!m || !m->chiamata_fn)
		return E_FAIL;
	while (fatti < celt) {
		if (e->indice >= e->quanti)
			break;
		sv_valore arg;
		arg.tipo = 1;
		arg.numero = (double)e->indice;
		arg.testo = NULL;
		sv_valore ris;
		ris.tipo = 0;
		ris.numero = 0.0;
		ris.testo = NULL;
		if (!m->chiamata_fn(m->chiamata_utente, e->parte, "item", 2, 1, &arg, &ris))
			break;
		if (rgVar) {
			p_VariantInit(&rgVar[fatti]);
			if (!valore_a_variante(m, &ris, &rgVar[fatti]))
				break;
		}
		e->indice++;
		fatti++;
	}
	if (pCeltFetched)
		*pCeltFetched = fatti;
	return fatti == celt ? S_OK : S_FALSE;
}

static HRESULT WINAPI enum_skip(IEnumVARIANT *iface, ULONG celt)
{
	Enumeratore *e = (Enumeratore *)iface;
	while (celt > 0 && e->indice < e->quanti) {
		e->indice++;
		celt--;
	}
	return celt == 0 ? S_OK : S_FALSE;
}

static HRESULT WINAPI enum_reset(IEnumVARIANT *iface)
{
	((Enumeratore *)iface)->indice = 0;
	return S_OK;
}

static HRESULT WINAPI enum_clone(IEnumVARIANT *iface, IEnumVARIANT **ppEnum)
{
	Enumeratore *e = (Enumeratore *)iface;
	if (!ppEnum)
		return E_POINTER;
	*ppEnum = NULL;
	Enumeratore *n = (Enumeratore *)calloc(1, sizeof(Enumeratore));
	if (!n)
		return E_OUTOFMEMORY;
	n->lpVtbl = &g_enum_vtbl;
	n->motore = e->motore;
	n->parte = e->parte;
	n->quanti = e->quanti;
	n->indice = e->indice;
	n->rif = 1;
	*ppEnum = (IEnumVARIANT *)n;
	return S_OK;
}

static IEnumVARIANTVtbl g_enum_vtbl = {
	enum_qi,
	enum_addref,
	enum_release,
	enum_next,
	enum_skip,
	enum_reset,
	enum_clone
};

// Builds the enumerator for a collection piece. DISP_E_MEMBERNOTFOUND if the host has no "count".
static HRESULT nuovo_enumeratore(Motore *m, int parte, VARIANT *risultato)
{
	sv_valore ris;
	ris.tipo = 0;
	ris.numero = 0.0;
	ris.testo = NULL;
	if (!m->chiamata_fn(m->chiamata_utente, parte, "count", 0, 0, NULL, &ris))
		return DISP_E_MEMBERNOTFOUND;
	int quanti = (ris.tipo == 1) ? (int)ris.numero : 0;
	Enumeratore *e = (Enumeratore *)calloc(1, sizeof(Enumeratore));
	if (!e)
		return E_OUTOFMEMORY;
	e->lpVtbl = &g_enum_vtbl;
	e->motore = m;
	e->parte = parte;
	e->quanti = quanti;
	e->indice = 0;
	e->rif = 1;
	if (risultato) {
		risultato->vt = VT_UNKNOWN;
		risultato->punkVal = (IUnknown *)e;
	} else {
		free(e);
	}
	return S_OK;
}

// ---- Table piece IDispatch ----
#define DISPID_BASE 1000

static unsigned int hash_nome(const char *s)
{
	unsigned int h = 2166136261u; // FNV-1a 32-bit
	while (*s) {
		h ^= (unsigned char)*s++;
		h *= 16777619u;
	}
	return h;
}

static void hash_togli(Motore *m)
{
	free(m->hash_membri);
	m->hash_membri = NULL;
	m->cap_hash = 0;
}

// Rebuilds the member hash table with capacity cap (power of two). Returns 0 on memory failure.
static int ricostruisci_hash(Motore *m, int cap)
{
	while (cap < m->n_membri * 2)
		cap *= 2; // always at least half empty
	int *t = (int *)calloc((size_t)cap, sizeof(int));
	if (!t)
		return 0;
	unsigned int maschera = (unsigned int)(cap - 1);
	for (int i = 0; i < m->n_membri; i++) {
		unsigned int h = hash_nome(m->membri[i]) & maschera;
		while (t[h])
			h = (h + 1) & maschera;
		t[h] = i + 1;
	}
	free(m->hash_membri);
	m->hash_membri = t;
	m->cap_hash = cap;
	return 1;
}

// Inserts a member index in the hash table, doubling it when members exceed half capacity.
static void hash_aggiungi(Motore *m, int idx)
{
	if (!m->hash_membri)
		return;
	if (m->n_membri * 2 > m->cap_hash) {
		if (!ricostruisci_hash(m, m->cap_hash * 2))
			hash_togli(m); // no memory: fall back to the linear scan
		return;
	}
	unsigned int maschera = (unsigned int)(m->cap_hash - 1);
	unsigned int h = hash_nome(m->membri[idx]) & maschera;
	while (m->hash_membri[h])
		h = (h + 1) & maschera;
	m->hash_membri[h] = idx + 1;
}

// Member index of a lowercase name without adding it; -1 if unknown.
static int trova_membro(Motore *m, const char *nome)
{
	if (!m)
		return -1;
	if (m->hash_membri) {
		unsigned int maschera = (unsigned int)(m->cap_hash - 1);
		unsigned int h = hash_nome(nome) & maschera;
		while (m->hash_membri[h]) {
			int idx = m->hash_membri[h] - 1;
			if (idx >= 0 && idx < m->n_membri && strcmp(m->membri[idx], nome) == 0)
				return idx;
			h = (h + 1) & maschera;
		}
		return -1;
	}
	for (int i = 0; i < m->n_membri; i++) {
		if (strcmp(m->membri[i], nome) == 0)
			return i;
	}
	return -1;
}

// Fixed DISPID for a lowercase member name, shared by all pieces of this engine.
static DISPID dispid_membro(Motore *m, const char *nome)
{
	int trovato = trova_membro(m, nome);
	if (trovato >= 0)
		return DISPID_BASE + trovato;
	if (m->n_membri == m->cap_membri) {
		int cap = m->cap_membri ? m->cap_membri * 2 : 16;
		char **r = (char **)realloc(m->membri, (size_t)cap * sizeof(char *));
		if (!r)
			return DISPID_UNKNOWN;
		m->membri = r;
		m->cap_membri = cap;
	}
	size_t len = strlen(nome);
	char *copia = (char *)malloc(len + 1);
	if (!copia)
		return DISPID_UNKNOWN;
	memcpy(copia, nome, len + 1);
	m->membri[m->n_membri] = copia;
	int nuovo = m->n_membri++;
	if (!m->hash_membri) {
		// First member: build the initial table of 512 (no memory = linear search stays).
		ricostruisci_hash(m, 512);
	} else {
		hash_aggiungi(m, nuovo);
	}
	return DISPID_BASE + nuovo;
}

// Records that the host confirmed member idx exists for this piece.
static void segna_esiste(Pezzo *p, int idx)
{
	if (!p || idx < 0)
		return;
	if (idx >= p->cap_esiste) {
		int cap = p->cap_esiste ? p->cap_esiste : 32;
		while (cap <= idx)
			cap *= 2;
		unsigned char *r = (unsigned char *)realloc(p->esiste, (size_t)cap);
		if (!r)
			return;
		memset(r + p->cap_esiste, 0, (size_t)(cap - p->cap_esiste));
		p->esiste = r;
		p->cap_esiste = cap;
	}
	p->esiste[idx] = 1;
}

static int esiste_confermato(const Pezzo *p, int idx)
{
	return p && idx >= 0 && idx < p->cap_esiste && p->esiste[idx] == 1;
}

static HRESULT WINAPI pezzo_qi(IDispatch *iface, REFIID riid, void **ppv)
{
	if (IsEqualGUID(riid, &IID_IUnknown) || IsEqualGUID(riid, &IID_IDispatch)) {
		*ppv = iface;
		return S_OK;
	}
	*ppv = NULL;
	return E_NOINTERFACE;
}

static ULONG WINAPI pezzo_addref(IDispatch *iface)
{
	(void)iface;
	return 2;
}
static ULONG WINAPI pezzo_release(IDispatch *iface)
{
	(void)iface;
	return 1;
}
// ---- Minimal ITypeInfo: only GetDocumentation(MEMBERID_NIL) gives the class name (what Global_TypeName asks).
// Wine global.c get_object_typeinfo tries IProvideClassInfo first, then IDispatch::GetTypeInfo(0); we give the
// ITypeInfo directly. All other ITypeInfo methods answer E_NOTIMPL.
typedef struct TipoPezzo {
	ITypeInfoVtbl *lpVtbl;
	LONG rif;
	WCHAR *nome;
} TipoPezzo;

static ITypeInfoVtbl g_tipo_vtbl;

static HRESULT WINAPI tipo_qi(ITypeInfo *iface, REFIID riid, void **ppv)
{
	if (IsEqualGUID(riid, &IID_IUnknown) || IsEqualGUID(riid, &IID_ITypeInfo)) {
		TipoPezzo *t = (TipoPezzo *)iface;
		t->rif++;
		*ppv = iface;
		return S_OK;
	}
	if (ppv)
		*ppv = NULL;
	return E_NOINTERFACE;
}
static ULONG WINAPI tipo_addref(ITypeInfo *iface)
{
	TipoPezzo *t = (TipoPezzo *)iface;
	return (ULONG)++t->rif;
}
static ULONG WINAPI tipo_release(ITypeInfo *iface)
{
	TipoPezzo *t = (TipoPezzo *)iface;
	LONG r = --t->rif;
	if (r <= 0) {
		free(t->nome);
		free(t);
		return 0;
	}
	return (ULONG)r;
}
static HRESULT WINAPI tipo_get_type_attr(ITypeInfo *iface, TYPEATTR **pp)
{
	(void)iface;
	if (pp)
		*pp = NULL;
	return E_NOTIMPL;
}
static HRESULT WINAPI tipo_get_type_comp(ITypeInfo *iface, ITypeComp **pp)
{
	(void)iface;
	if (pp)
		*pp = NULL;
	return E_NOTIMPL;
}
static HRESULT WINAPI tipo_get_func_desc(ITypeInfo *iface, UINT i, FUNCDESC **pp)
{
	(void)iface;
	(void)i;
	if (pp)
		*pp = NULL;
	return E_NOTIMPL;
}
static HRESULT WINAPI tipo_get_var_desc(ITypeInfo *iface, UINT i, VARDESC **pp)
{
	(void)iface;
	(void)i;
	if (pp)
		*pp = NULL;
	return E_NOTIMPL;
}
static HRESULT WINAPI tipo_get_names(ITypeInfo *iface, MEMBERID id, BSTR *names, UINT max, UINT *quanti)
{
	(void)iface;
	(void)id;
	(void)names;
	(void)max;
	if (quanti)
		*quanti = 0;
	return E_NOTIMPL;
}
static HRESULT WINAPI tipo_get_ref_type_of_impl(ITypeInfo *iface, UINT i, HREFTYPE *pr)
{
	(void)iface;
	(void)i;
	if (pr)
		*pr = 0;
	return E_NOTIMPL;
}
static HRESULT WINAPI tipo_get_impl_flags(ITypeInfo *iface, UINT i, INT *pf)
{
	(void)iface;
	(void)i;
	if (pf)
		*pf = 0;
	return E_NOTIMPL;
}
static HRESULT WINAPI tipo_ids(ITypeInfo *iface, LPOLESTR *nomi, UINT quanti, MEMBERID *ids)
{
	(void)iface;
	(void)nomi;
	(void)quanti;
	(void)ids;
	return E_NOTIMPL;
}
static HRESULT WINAPI tipo_invoke(ITypeInfo *iface, PVOID ist, MEMBERID id, WORD flags, DISPPARAMS *params,
	VARIANT *res, EXCEPINFO *ei, UINT *err)
{
	(void)iface;
	(void)ist;
	(void)id;
	(void)flags;
	(void)params;
	(void)res;
	(void)ei;
	(void)err;
	return E_NOTIMPL;
}
static HRESULT WINAPI tipo_doc(ITypeInfo *iface, MEMBERID id, BSTR *nome, BSTR *doc, DWORD *ctx, BSTR *file)
{
	TipoPezzo *t = (TipoPezzo *)iface;
	if (nome)
		*nome = NULL;
	if (doc)
		*doc = NULL;
	if (ctx)
		*ctx = 0;
	if (file)
		*file = NULL;
	if (id != MEMBERID_NIL)
		return E_NOTIMPL;
	if (nome && t->nome && t->nome[0]) {
		*nome = p_SysAllocString(t->nome);
		if (!*nome)
			return E_OUTOFMEMORY;
	}
	return S_OK;
}
static HRESULT WINAPI tipo_dll_entry(ITypeInfo *iface, MEMBERID id, INVOKEKIND k, BSTR *dll, BSTR *nome, WORD *ord)
{
	(void)iface;
	(void)id;
	(void)k;
	(void)dll;
	(void)nome;
	(void)ord;
	return E_NOTIMPL;
}
static HRESULT WINAPI tipo_ref_info(ITypeInfo *iface, HREFTYPE r, ITypeInfo **pp)
{
	(void)iface;
	(void)r;
	if (pp)
		*pp = NULL;
	return E_NOTIMPL;
}
static HRESULT WINAPI tipo_indirizzo(ITypeInfo *iface, MEMBERID id, INVOKEKIND k, PVOID *pp)
{
	(void)iface;
	(void)id;
	(void)k;
	if (pp)
		*pp = NULL;
	return E_NOTIMPL;
}
static HRESULT WINAPI tipo_crea_istanza(ITypeInfo *iface, IUnknown *outer, REFIID riid, PVOID *pp)
{
	(void)iface;
	(void)outer;
	(void)riid;
	if (pp)
		*pp = NULL;
	return E_NOTIMPL;
}
static HRESULT WINAPI tipo_mops(ITypeInfo *iface, MEMBERID id, BSTR *mops)
{
	(void)iface;
	(void)id;
	if (mops)
		*mops = NULL;
	return E_NOTIMPL;
}
static HRESULT WINAPI tipo_typelib(ITypeInfo *iface, ITypeLib **pp, UINT *idx)
{
	(void)iface;
	if (pp)
		*pp = NULL;
	if (idx)
		*idx = 0;
	return E_NOTIMPL;
}
static void WINAPI tipo_rilascia_attr(ITypeInfo *iface, TYPEATTR *a) { (void)iface; (void)a; }
static void WINAPI tipo_rilascia_func(ITypeInfo *iface, FUNCDESC *f) { (void)iface; (void)f; }
static void WINAPI tipo_rilascia_var(ITypeInfo *iface, VARDESC *v) { (void)iface; (void)v; }

static ITypeInfoVtbl g_tipo_vtbl = {
	tipo_qi,
	tipo_addref,
	tipo_release,
	tipo_get_type_attr,
	tipo_get_type_comp,
	tipo_get_func_desc,
	tipo_get_var_desc,
	tipo_get_names,
	tipo_get_ref_type_of_impl,
	tipo_get_impl_flags,
	tipo_ids,
	tipo_invoke,
	tipo_doc,
	tipo_dll_entry,
	tipo_ref_info,
	tipo_indirizzo,
	tipo_crea_istanza,
	tipo_mops,
	tipo_typelib,
	tipo_rilascia_attr,
	tipo_rilascia_func,
	tipo_rilascia_var
};

static HRESULT WINAPI pezzo_conta_tipi(IDispatch *iface, UINT *pctinfo)
{
	Pezzo *p = (Pezzo *)iface;
	if (!pctinfo)
		return E_POINTER;
	*pctinfo = (p->classe && p->classe[0]) ? 1 : 0;
	return S_OK;
}
static HRESULT WINAPI pezzo_tipo(IDispatch *iface, UINT i, LCID lcid, ITypeInfo **ppti)
{
	Pezzo *p = (Pezzo *)iface;
	(void)lcid;
	if (!ppti)
		return E_POINTER;
	*ppti = NULL;
	if (i != 0 || !p->classe || !p->classe[0])
		return E_NOTIMPL;
	TipoPezzo *t = (TipoPezzo *)calloc(1, sizeof(TipoPezzo));
	if (!t)
		return E_OUTOFMEMORY;
	size_t n = 0;
	while (p->classe[n])
		n++;
	WCHAR *copia = (WCHAR *)malloc((n + 1) * sizeof(WCHAR));
	if (!copia) {
		free(t);
		return E_OUTOFMEMORY;
	}
	memcpy(copia, p->classe, (n + 1) * sizeof(WCHAR));
	t->lpVtbl = &g_tipo_vtbl;
	t->rif = 1;
	t->nome = copia;
	*ppti = (ITypeInfo *)t;
	return S_OK;
}

static HRESULT WINAPI pezzo_ids(IDispatch *iface, REFIID riid, LPOLESTR *names, UINT count, LCID lcid, DISPID *ids)
{
	Pezzo *p = (Pezzo *)iface;
	(void)riid;
	(void)lcid;
	for (UINT i = 0; i < count; i++) {
		char *n = utf8_minuscolo(names[i]);
		if (!n)
			return E_OUTOFMEMORY;
		if (p->globale && strcmp(n, "_newenum") != 0) {
			// Global object: unknown identifiers (e.g. undeclared variables) must not be captured.
			// Known members already confirmed by the host skip the existence check.
			int idx = trova_membro(p->motore, n);
			if (!esiste_confermato(p, idx)) {
				// Ask the host with modo 3 (existence check, no call).
				sv_valore ris;
				ris.tipo = 0;
				ris.numero = 0.0;
				ris.testo = NULL;
				if (!p->motore || !p->motore->chiamata_fn ||
					!p->motore->chiamata_fn(p->motore->chiamata_utente, p->parte, n, 3, 0, NULL, &ris)) {
					free(n);
					return DISP_E_UNKNOWNNAME;
				}
				if (idx >= 0)
					segna_esiste(p, idx);
			}
		}
		DISPID id;
		if (strcmp(n, "_newenum") == 0)
			id = DISPID_NEWENUM;
		else
			id = dispid_membro(p->motore, n);
		free(n);
		if (id == DISPID_UNKNOWN)
			return DISP_E_UNKNOWNNAME;
		if (p->globale && id >= DISPID_BASE)
			segna_esiste(p, (int)id - DISPID_BASE);
		ids[i] = id;
	}
	return S_OK;
}

static HRESULT WINAPI pezzo_invoke(IDispatch *iface, DISPID id, REFIID riid, LCID lcid, WORD flags, DISPPARAMS *params,
	VARIANT *result, EXCEPINFO *ei, UINT *err)
{
	Pezzo *p = (Pezzo *)iface;
	Motore *m = p->motore;
	(void)riid;
	(void)lcid;
	(void)ei;
	if (err)
		*err = 0;
	if (result)
		p_VariantInit(result);
	if (!m || !m->chiamata_fn)
		return DISP_E_MEMBERNOTFOUND;
	if (id == DISPID_NEWENUM)
		return nuovo_enumeratore(m, p->parte, result);
	const char *membro;
	if (id == DISPID_VALUE) {
		// Default member (e.g. Coll(3) or x = Piece).
		membro = "_valore";
	} else {
		if (id < DISPID_BASE)
			return DISP_E_MEMBERNOTFOUND;
		int idx = (int)id - DISPID_BASE;
		if (idx < 0 || idx >= m->n_membri)
			return DISP_E_MEMBERNOTFOUND;
		membro = m->membri[idx];
	}

	int nargs = params ? (int)params->cArgs : 0;
	int modo;
	if ((flags & DISPATCH_PROPERTYGET) && nargs == 0)
		modo = 0;
	else if (flags & (DISPATCH_PROPERTYPUT | DISPATCH_PROPERTYPUTREF))
		modo = 1;
	else
		modo = 2;

	sv_valore *args = NULL;
	if (nargs > 0) {
		args = (sv_valore *)calloc((size_t)nargs, sizeof(sv_valore));
		if (!args)
			return E_OUTOFMEMORY;
		// DISPPARAMS carries arguments in reverse order: pass them in script order.
		for (int i = 0; i < nargs; i++)
			variante_a_valore(m, &params->rgvarg[nargs - 1 - i], &args[i]);
	}
	sv_valore ris;
	ris.tipo = 0;
	ris.numero = 0.0;
	ris.testo = NULL;
	int esiste = m->chiamata_fn(m->chiamata_utente, p->parte, membro, modo, nargs, args, &ris);
	for (int i = 0; i < nargs; i++) {
		if (args[i].tipo == 3 || args[i].tipo == 7)
			free((void *)args[i].testo);
	}
	free(args);
	// ris.testo is owned by the host callback: never free it here.
	if (!esiste)
		return DISP_E_MEMBERNOTFOUND;
	if (result)
		valore_a_variante(m, &ris, result);
	return S_OK;
}

static IDispatchVtbl g_pezzo_vtbl = {
	pezzo_qi,
	pezzo_addref,
	pezzo_release,
	pezzo_conta_tipi,
	pezzo_tipo,
	pezzo_ids,
	pezzo_invoke
};

static void aggiungi_riga(Motore *m, const char *testo)
{
	if (m->n_righe == m->cap_righe) {
		int cap = m->cap_righe ? m->cap_righe * 2 : 8;
		char **r = (char **)realloc(m->righe, (size_t)cap * sizeof(char *));
		if (!r)
			return;
		m->righe = r;
		m->cap_righe = cap;
	}
	size_t len = strlen(testo);
	char *copia = (char *)malloc(len + 1);
	if (!copia)
		return;
	memcpy(copia, testo, len + 1);
	m->righe[m->n_righe++] = copia;
}

// Appends s to *dst (malloc'ed buffer, *len = current length).
static void accoda(char **dst, size_t *len, const char *s)
{
	size_t n = strlen(s);
	char *r = (char *)realloc(*dst, *len + n + 1);
	if (!r)
		return;
	memcpy(r + *len, s, n + 1);
	*len += n;
	*dst = r;
}

// ---- IDispatch object "Debug" with method Print ----
#define DISPID_PRINT 1

static HRESULT WINAPI debug_qi(IDispatch *iface, REFIID riid, void **ppv)
{
	if (IsEqualGUID(riid, &IID_IUnknown) || IsEqualGUID(riid, &IID_IDispatch)) {
		*ppv = iface;
		return S_OK;
	}
	*ppv = NULL;
	return E_NOINTERFACE;
}

static ULONG WINAPI debug_addref(IDispatch *iface)
{
	(void)iface;
	return 2;
}
static ULONG WINAPI debug_release(IDispatch *iface)
{
	(void)iface;
	return 1;
}
static HRESULT WINAPI debug_conta_tipi(IDispatch *iface, UINT *pctinfo)
{
	(void)iface;
	*pctinfo = 0;
	return S_OK;
}
static HRESULT WINAPI debug_tipo(IDispatch *iface, UINT i, LCID lcid, ITypeInfo **ppti)
{
	(void)iface;
	(void)i;
	(void)lcid;
	*ppti = NULL;
	return E_NOTIMPL;
}

static HRESULT WINAPI debug_ids(IDispatch *iface, REFIID riid, LPOLESTR *names, UINT count, LCID lcid, DISPID *ids)
{
	(void)iface;
	(void)riid;
	(void)lcid;
	for (UINT i = 0; i < count; i++) {
		if (uguale_nocase(names[i], L"Print"))
			ids[i] = DISPID_PRINT;
		else
			return DISP_E_UNKNOWNNAME;
	}
	return S_OK;
}

static HRESULT WINAPI debug_invoke(IDispatch *iface, DISPID id, REFIID riid, LCID lcid, WORD flags,
	DISPPARAMS *params, VARIANT *result, EXCEPINFO *ei, UINT *err)
{
	(void)riid;
	(void)lcid;
	(void)flags;
	(void)ei;
	(void)err;
	if (result)
		p_VariantInit(result);
	if (id != DISPID_PRINT)
		return DISP_E_MEMBERNOTFOUND;
	Motore *m = da_debug(iface);
	// DISPPARAMS carries the arguments in reverse order: go from the last to the first, space separated.
	UINT n = params ? params->cArgs : 0;
	char *testo = NULL;
	size_t len = 0;
	for (UINT k = 0; k < n; k++) {
		VARIANT *v = &params->rgvarg[n - 1 - k];
		VARIANT str;
		p_VariantInit(&str);
		if (SUCCEEDED(p_VariantChangeType(&str, v, 0, VT_BSTR)) && str.vt == VT_BSTR && str.bstrVal) {
			char *u = wide_a_utf8(str.bstrVal);
			if (u) {
				if (len > 0)
					accoda(&testo, &len, " ");
				accoda(&testo, &len, u);
				free(u);
			}
		}
		p_VariantClear(&str);
	}
	aggiungi_riga(m, testo ? testo : "");
	free(testo);
	return S_OK;
}

static IDispatchVtbl g_debug_vtbl = {
	debug_qi,
	debug_addref,
	debug_release,
	debug_conta_tipi,
	debug_tipo,
	debug_ids,
	debug_invoke
};

// ---- IActiveScriptSite ----
static HRESULT WINAPI sito_qi(IActiveScriptSite *iface, REFIID riid, void **ppv)
{
	if (IsEqualGUID(riid, &IID_IUnknown) || IsEqualGUID(riid, &IID_IActiveScriptSite)) {
		*ppv = iface;
		return S_OK;
	}
	*ppv = NULL;
	return E_NOINTERFACE;
}

static ULONG WINAPI sito_addref(IActiveScriptSite *iface)
{
	(void)iface;
	return 2;
}
static ULONG WINAPI sito_release(IActiveScriptSite *iface)
{
	(void)iface;
	return 1;
}
static HRESULT WINAPI sito_lcid(IActiveScriptSite *iface, LCID *plcid)
{
	(void)iface;
	*plcid = 0;
	return S_OK;
}

static HRESULT WINAPI sito_info(IActiveScriptSite *iface, LPCOLESTR name, DWORD mask, IUnknown **ppunk, ITypeInfo **ppti)
{
	(void)mask;
	if (ppti)
		*ppti = NULL;
	if (ppunk)
		*ppunk = NULL;
	if (ppunk) {
		Motore *m = da_sito(iface);
		if (uguale_nocase(name, L"Debug")) {
			*ppunk = (IUnknown *)&m->debug;
			return S_OK;
		}
		for (int i = 0; i < m->n_pezzi; i++) {
			if (m->pezzi[i]->nome && uguale_nocase(name, m->pezzi[i]->nome)) {
				*ppunk = (IUnknown *)m->pezzi[i];
				return S_OK;
			}
		}
	}
	return TYPE_E_ELEMENTNOTFOUND;
}

static HRESULT WINAPI sito_versione(IActiveScriptSite *iface, BSTR *pbstr)
{
	(void)iface;
	*pbstr = p_SysAllocString(L"1.0");
	return S_OK;
}
static HRESULT WINAPI sito_fine(IActiveScriptSite *iface, const VARIANT *pvr, const EXCEPINFO *pei)
{
	(void)iface;
	(void)pvr;
	(void)pei;
	return S_OK;
}
static HRESULT WINAPI sito_stato(IActiveScriptSite *iface, SCRIPTSTATE state)
{
	(void)iface;
	(void)state;
	return S_OK;
}

static HRESULT WINAPI sito_errore(IActiveScriptSite *iface, IActiveScriptError *err)
{
	Motore *m = da_sito(iface);
	EXCEPINFO ei;
	memset(&ei, 0, sizeof(ei));
	DWORD ctx = 0;
	ULONG riga = 0;
	LONG col = 0;
	IActiveScriptError_GetExceptionInfo(err, &ei);
	IActiveScriptError_GetSourcePosition(err, &ctx, &riga, &col);
	char *desc = (ei.bstrDescription && ei.bstrDescription[0]) ? wide_a_utf8(ei.bstrDescription) : NULL;
	snprintf(m->errore, sizeof(m->errore), "riga %lu col %ld: %s", (unsigned long)riga + 1, (long)col + 1,
		desc ? desc : "errore dello script");
	free(desc);
	if (ei.bstrDescription)
		p_SysFreeString(ei.bstrDescription);
	if (ei.bstrSource)
		p_SysFreeString(ei.bstrSource);
	if (ei.bstrHelpFile)
		p_SysFreeString(ei.bstrHelpFile);
	return S_OK;
}

static HRESULT WINAPI sito_entra(IActiveScriptSite *iface)
{
	(void)iface;
	return S_OK;
}
static HRESULT WINAPI sito_esce(IActiveScriptSite *iface)
{
	(void)iface;
	return S_OK;
}

static IActiveScriptSiteVtbl g_sito_vtbl = {
	sito_qi,
	sito_addref,
	sito_release,
	sito_lcid,
	sito_info,
	sito_versione,
	sito_fine,
	sito_stato,
	sito_errore,
	sito_entra,
	sito_esce
};

// ---- API ----
// TPS (E14b): sets the clock the script engine reads for VBScript's Randomize (ms of GAME time; <0 = PC clock).
// 1 if the library has it, 0 if not loaded or not exported.
int sv_orologio_gioco(double ms)
{
	if (!g_caricata || !p_set_clock_ms)
		return 0;
	p_set_clock_ms(ms);
	return 1;
}

int sv_carica(const char *percorso_so)
{
	if (g_caricata)
		return 1;
#if defined(__EMSCRIPTEN__)
	(void)percorso_so; // built into our binary: no dynamic library to look for
	p_init = libwinevbs_init;
	p_CoCreateInstance = CoCreateInstance;
	p_SysAllocString = SysAllocString;
	p_SysFreeString = SysFreeString;
	p_VariantInit = VariantInit;
	p_VariantClear = VariantClear;
	p_VariantChangeType = VariantChangeType;
	p_set_clock_ms = winevbs_set_clock_ms;
	g_lib = NULL;
#else
	if (!percorso_so || !percorso_so[0])
		return 0;
	void *h = dlopen(percorso_so, RTLD_NOW | RTLD_LOCAL);
	if (!h)
		return 0;
	p_init = (t_libwinevbs_init)dlsym(h, "libwinevbs_init");
	p_CoCreateInstance = (t_CoCreateInstance)dlsym(h, "CoCreateInstance");
	p_SysAllocString = (t_SysAllocString)dlsym(h, "SysAllocString");
	p_SysFreeString = (t_SysFreeString)dlsym(h, "SysFreeString");
	p_VariantInit = (t_VariantInit)dlsym(h, "VariantInit");
	p_VariantClear = (t_VariantClear)dlsym(h, "VariantClear");
	p_VariantChangeType = (t_VariantChangeType)dlsym(h, "VariantChangeType");
	p_set_clock_ms = (t_set_clock_ms)dlsym(h, "winevbs_set_clock_ms");
	if (!p_init || !p_CoCreateInstance || !p_SysAllocString || !p_SysFreeString || !p_VariantInit ||
		!p_VariantClear || !p_VariantChangeType) {
		dlclose(h);
		p_init = NULL;
		p_CoCreateInstance = NULL;
		p_SysAllocString = NULL;
		p_SysFreeString = NULL;
		p_VariantInit = NULL;
		p_VariantClear = NULL;
		p_VariantChangeType = NULL;
		return 0;
	}
	g_lib = h;
#endif
	libwinevbs_callbacks_t cb;
	memset(&cb, 0, sizeof(cb));
	p_init(&cb);
	g_caricata = 1;
	return 1;
}

static void libera_motore(Motore *m)
{
	if (!m)
		return;
	// Release foreign objects while the script engine is still alive.
	for (int i = 0; i < m->n_estranei; i++)
		m->estranei[i]->lpVtbl->Release(m->estranei[i]);
	free(m->estranei);
	m->estranei = NULL;
	m->n_estranei = 0;
	m->cap_estranei = 0;
	if (m->engine) {
		IActiveScript_Close(m->engine);
		IActiveScript_Release(m->engine);
	}
	if (m->parser) {
		m->parser->lpVtbl->Release(m->parser);
	}
	sv_uscita_svuota(m);
	for (int i = 0; i < m->n_pezzi; i++) {
		free(m->pezzi[i]->nome);
		free(m->pezzi[i]->classe);
		free(m->pezzi[i]->esiste);
		free(m->pezzi[i]);
	}
	free(m->pezzi);
	free(m->per_parte);
	for (int i = 0; i < m->n_membri; i++)
		free(m->membri[i]);
	free(m->membri);
	free(m->hash_membri);
	free(m);
}

void *sv_modulo(void)
{
	return g_lib;
}

void *sv_crea(void)
{
	if (!g_caricata)
		return NULL;
	Motore *m = (Motore *)calloc(1, sizeof(Motore));
	if (!m)
		return NULL;
	m->debug.lpVtbl = &g_debug_vtbl;
	m->sito.lpVtbl = &g_sito_vtbl;
	HRESULT hr = p_CoCreateInstance(&CLSID_VBScript, NULL, CLSCTX_INPROC_SERVER, &IID_IActiveScriptParse,
		(void **)&m->parser);
	if (FAILED(hr) || !m->parser) {
		free(m);
		return NULL;
	}
	hr = m->parser->lpVtbl->QueryInterface(m->parser, &IID_IActiveScript, (void **)&m->engine);
	if (FAILED(hr) || !m->engine) {
		m->parser->lpVtbl->Release(m->parser);
		free(m);
		return NULL;
	}
	IActiveScript_SetScriptSite(m->engine, (IActiveScriptSite *)&m->sito);
	m->parser->lpVtbl->InitNew(m->parser);
	IActiveScript_AddNamedItem(m->engine, L"Debug", SCRIPTITEM_ISVISIBLE);
	hr = IActiveScript_SetScriptState(m->engine, SCRIPTSTATE_STARTED);
	if (FAILED(hr)) {
		libera_motore(m);
		return NULL;
	}
	return m;
}

void sv_distruggi(void *handle)
{
	libera_motore((Motore *)handle);
}

static void libera_ei(EXCEPINFO *ei)
{
	if (ei->bstrDescription)
		p_SysFreeString(ei->bstrDescription);
	if (ei->bstrSource)
		p_SysFreeString(ei->bstrSource);
	if (ei->bstrHelpFile)
		p_SysFreeString(ei->bstrHelpFile);
	memset(ei, 0, sizeof(*ei));
}

// If the error text is still empty and EXCEPINFO carries a description, use it.
static void errore_da_ei(Motore *m, EXCEPINFO *ei)
{
	if (!m->errore[0] && ei->bstrDescription && ei->bstrDescription[0]) {
		char *d = wide_a_utf8(ei->bstrDescription);
		if (d) {
			snprintf(m->errore, sizeof(m->errore), "%s", d);
			free(d);
		}
	}
}

int sv_esegui(void *handle, const char *testo)
{
	Motore *m = (Motore *)handle;
	if (!m || !testo)
		return 0;
	m->errore[0] = 0;
	WCHAR *w = utf8_a_wide(testo);
	if (!w) {
		snprintf(m->errore, sizeof(m->errore), "memoria esaurita");
		return 0;
	}
	EXCEPINFO ei;
	memset(&ei, 0, sizeof(ei));
	HRESULT hr = m->parser->lpVtbl->ParseScriptText(m->parser, w, NULL, NULL, NULL, 0, 0, 0, NULL, &ei);
	free(w);
	if (FAILED(hr) || m->errore[0])
		errore_da_ei(m, &ei);
	libera_ei(&ei);
	if (FAILED(hr) || m->errore[0]) {
		if (!m->errore[0])
			snprintf(m->errore, sizeof(m->errore), "errore 0x%08X", (unsigned int)hr);
		return 0;
	}
	return 1;
}

int sv_valuta(void *handle, const char *espressione, char *uscita, int max)
{
	Motore *m = (Motore *)handle;
	if (uscita && max > 0)
		uscita[0] = 0;
	if (!m || !espressione)
		return 0;
	m->errore[0] = 0;
	WCHAR *w = utf8_a_wide(espressione);
	if (!w) {
		snprintf(m->errore, sizeof(m->errore), "memoria esaurita");
		return 0;
	}
	VARIANT res;
	p_VariantInit(&res);
	EXCEPINFO ei;
	memset(&ei, 0, sizeof(ei));
	HRESULT hr = m->parser->lpVtbl->ParseScriptText(m->parser, w, NULL, NULL, NULL, 0, 0,
		SCRIPTTEXT_ISEXPRESSION, &res, &ei);
	free(w);
	if (FAILED(hr) || m->errore[0]) {
		errore_da_ei(m, &ei);
		libera_ei(&ei);
		p_VariantClear(&res);
		if (!m->errore[0])
			snprintf(m->errore, sizeof(m->errore), "errore 0x%08X", (unsigned int)hr);
		return 0;
	}
	libera_ei(&ei);
	VARIANT str;
	p_VariantInit(&str);
	hr = p_VariantChangeType(&str, &res, 0, VT_BSTR);
	int ok = 0;
	if (SUCCEEDED(hr) && str.vt == VT_BSTR && str.bstrVal) {
		char *u = wide_a_utf8(str.bstrVal);
		if (u) {
			if (uscita && max > 0)
				snprintf(uscita, (size_t)max, "%s", u);
			free(u);
			ok = 1;
		}
	}
	p_VariantClear(&str);
	p_VariantClear(&res);
	return ok;
}

int sv_chiama_args(void *handle, const char *nome_sub, int nargs, const sv_valore *args)
{
	Motore *m = (Motore *)handle;
	if (!m || !nome_sub)
		return 0;
	m->errore[0] = 0;
	IDispatch *disp = NULL;
	HRESULT hr = IActiveScript_GetScriptDispatch(m->engine, NULL, &disp);
	if (FAILED(hr) || !disp) {
		snprintf(m->errore, sizeof(m->errore), "script non pronto");
		return 0;
	}
	WCHAR *nome = utf8_a_wide(nome_sub);
	if (!nome) {
		disp->lpVtbl->Release(disp);
		return 0;
	}
	static const GUID iid_null = { 0 };
	DISPID id = 0;
	hr = disp->lpVtbl->GetIDsOfNames(disp, &iid_null, &nome, 1, 0, &id);
	free(nome);
	if (FAILED(hr)) {
		// A missing Sub is not an error (an event without a handler is normal).
		disp->lpVtbl->Release(disp);
		return 0;
	}
	if (nargs < 0)
		nargs = 0;
	VARIANT *vg = NULL;
	if (nargs > 0) {
		vg = (VARIANT *)calloc((size_t)nargs, sizeof(VARIANT));
		if (!vg) {
			disp->lpVtbl->Release(disp);
			return 0;
		}
		for (int i = 0; i < nargs; i++) {
			p_VariantInit(&vg[i]);
			if (!args || !valore_a_variante(m, &args[i], &vg[i])) {
				for (int k = 0; k < nargs; k++)
					p_VariantClear(&vg[k]);
				free(vg);
				disp->lpVtbl->Release(disp);
				return 0;
			}
		}
	}
	DISPPARAMS params;
	memset(&params, 0, sizeof(params));
	params.cArgs = (UINT)nargs;
	if (nargs > 0) {
		// DISPPARAMS wants arguments in reverse order.
		VARIANT *rev = (VARIANT *)calloc((size_t)nargs, sizeof(VARIANT));
		if (!rev) {
			for (int k = 0; k < nargs; k++)
				p_VariantClear(&vg[k]);
			free(vg);
			disp->lpVtbl->Release(disp);
			return 0;
		}
		for (int i = 0; i < nargs; i++)
			rev[nargs - 1 - i] = vg[i];
		free(vg);
		vg = rev;
		params.rgvarg = vg;
	}
	EXCEPINFO ei;
	memset(&ei, 0, sizeof(ei));
	UINT err_arg = 0;
	hr = disp->lpVtbl->Invoke(disp, id, &iid_null, 0, DISPATCH_METHOD, &params, NULL, &ei, &err_arg);
	if (vg) {
		// The engine copies what it needs; clear our temporaries either way.
		for (int k = 0; k < nargs; k++)
			p_VariantClear(&vg[k]);
		free(vg);
	}
	disp->lpVtbl->Release(disp);
	if (FAILED(hr) || m->errore[0])
		errore_da_ei(m, &ei);
	libera_ei(&ei);
	if (FAILED(hr) || m->errore[0]) {
		if (!m->errore[0])
			snprintf(m->errore, sizeof(m->errore), "errore 0x%08X", (unsigned int)hr);
		return 0;
	}
	return 1;
}

int sv_chiama(void *handle, const char *nome_sub)
{
	return sv_chiama_args(handle, nome_sub, 0, NULL);
}

static int aggiungi_pezzo_comune(Motore *m, const char *nome, int parte, DWORD flags)
{
	if (!m || !nome || !nome[0])
		return 0;
	WCHAR *wn = utf8_a_wide(nome);
	if (!wn)
		return 0;
	Pezzo *p = crea_pezzo_anonimo(m, parte);
	if (!p) {
		free(wn);
		return 0;
	}
	p->nome = wn;
	p->globale = (flags & SCRIPTITEM_GLOBALMEMBERS) != 0;
	// AddNamedItem(GLOBALMEMBERS) asks GetItemInfo right away: the piece must already be listed.
	HRESULT hr = IActiveScript_AddNamedItem(m->engine, wn, flags);
	if (FAILED(hr)) {
		deindicizza_pezzo(m, p);
		m->n_pezzi--;
		free(wn);
		free(p->esiste);
		free(p);
		return 0;
	}
	return 1;
}

int sv_aggiungi_pezzo(void *handle, const char *nome, int parte)
{
	return aggiungi_pezzo_comune((Motore *)handle, nome, parte, SCRIPTITEM_ISVISIBLE);
}

int sv_aggiungi_globale(void *handle, const char *nome, int parte)
{
	return aggiungi_pezzo_comune((Motore *)handle, nome, parte, SCRIPTITEM_ISVISIBLE | SCRIPTITEM_GLOBALMEMBERS);
}

int sv_imposta_classe(void *handle, int parte, const char *classe)
{
	Motore *m = (Motore *)handle;
	if (!m)
		return 0;
	Pezzo *p = pezzo_per_parte(m, parte);
	if (!p)
		p = crea_pezzo_anonimo(m, parte);
	if (!p)
		return 0;
	WCHAR *w = (classe && classe[0]) ? utf8_a_wide(classe) : NULL;
	if (classe && classe[0] && !w)
		return 0;
	free(p->classe);
	p->classe = w;
	return 1;
}

void sv_imposta_chiamata(void *handle, sv_chiamata_t f, void *utente)
{
	Motore *m = (Motore *)handle;
	if (!m)
		return;
	m->chiamata_fn = f;
	m->chiamata_utente = utente;
	// Forget the member existence answers confirmed by the previous host callback.
	for (int i = 0; i < m->n_pezzi; i++) {
		if (m->pezzi[i]->esiste && m->pezzi[i]->cap_esiste > 0)
			memset(m->pezzi[i]->esiste, 0, (size_t)m->pezzi[i]->cap_esiste);
	}
}

int sv_uscita_conta(void *handle)
{
	Motore *m = (Motore *)handle;
	return m ? m->n_righe : 0;
}

const char *sv_uscita(void *handle, int i)
{
	Motore *m = (Motore *)handle;
	if (!m || i < 0 || i >= m->n_righe)
		return "";
	return m->righe[i];
}

void sv_uscita_svuota(void *handle)
{
	Motore *m = (Motore *)handle;
	if (!m)
		return;
	for (int i = 0; i < m->n_righe; i++)
		free(m->righe[i]);
	free(m->righe);
	m->righe = NULL;
	m->n_righe = 0;
	m->cap_righe = 0;
}

const char *sv_errore(void *handle)
{
	Motore *m = (Motore *)handle;
	return m ? m->errore : "";
}
