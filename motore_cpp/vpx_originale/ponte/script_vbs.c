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
#ifndef INITGUID
#define INITGUID
#endif

#include "libwinevbs.h"
#include "script_vbs.h"

#include <dlfcn.h>
#include <oleauto.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef __linux__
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

static void *g_lib = NULL;
static int g_caricata = 0;
static t_libwinevbs_init p_init = NULL;
static t_CoCreateInstance p_CoCreateInstance = NULL;
static t_SysAllocString p_SysAllocString = NULL;
static t_SysFreeString p_SysFreeString = NULL;
static t_VariantInit p_VariantInit = NULL;
static t_VariantClear p_VariantClear = NULL;
static t_VariantChangeType p_VariantChangeType = NULL;

typedef struct OggettoDebug {
	IDispatchVtbl *lpVtbl;
} OggettoDebug;

typedef struct Sito {
	IActiveScriptSiteVtbl *lpVtbl;
} Sito;

typedef struct Motore {
	IActiveScriptParse *parser;
	IActiveScript *engine;
	OggettoDebug debug;
	Sito sito;
	char **righe;
	int n_righe;
	int cap_righe;
	char errore[1024];
} Motore;

static Motore *da_debug(IDispatch *iface) { return (Motore *)((char *)iface - offsetof(Motore, debug)); }
static Motore *da_sito(IActiveScriptSite *iface) { return (Motore *)((char *)iface - offsetof(Motore, sito)); }

// UTF-8 <-> WCHAR (WCHAR is wchar_t, 4 bytes, with WINE_UNICODE_NATIVE). No locale calls: Godot keeps its own.
#if defined(__linux__)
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
	if (ppunk && uguale_nocase(name, L"Debug")) {
		Motore *m = da_sito(iface);
		*ppunk = (IUnknown *)&m->debug;
		return S_OK;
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
int sv_carica(const char *percorso_so)
{
	if (g_caricata)
		return 1;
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
	if (m->engine) {
		IActiveScript_Close(m->engine);
		IActiveScript_Release(m->engine);
	}
	if (m->parser) {
		m->parser->lpVtbl->Release(m->parser);
	}
	sv_uscita_svuota(m);
	free(m);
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

int sv_chiama(void *handle, const char *nome_sub)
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
		disp->lpVtbl->Release(disp);
		return 0;
	}
	DISPPARAMS params;
	memset(&params, 0, sizeof(params));
	EXCEPINFO ei;
	memset(&ei, 0, sizeof(ei));
	UINT err_arg = 0;
	hr = disp->lpVtbl->Invoke(disp, id, &iid_null, 0, DISPATCH_METHOD, &params, NULL, &ei, &err_arg);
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
