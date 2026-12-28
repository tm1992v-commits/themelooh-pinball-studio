// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - C bridge to libwinevbs (the VBScript engine of VUPIICS, loaded at runtime with dlopen).
// Plain C types only, no Wine types, so the Godot code and the Wine headers never meet. All strings are UTF-8.
// Our own code, GPL-3.0-or-later.
#ifndef SCRIPT_VBS_H
#define SCRIPT_VBS_H

#ifdef __cplusplus
extern "C" {
#endif

// Simple value shared between the bridge and the host.
// tipo: 0 empty, 1 number (numero), 2 boolean (numero 0/1), 3 UTF-8 text (testo),
// 4 table piece object (numero = parte), 5 foreign object (numero = index in the engine table),
// 6 single-precision number (numero) -> VT_R4 (S3b: float members of the VUPIICS IDL, as VPX returns them),
// 7 number list (testo = numbers separated by comma, decimal point) -> SAFEARRAY of Variant,
// 8 no object (Nothing) -> VT_DISPATCH with NULL.
typedef struct {
	int tipo;
	double numero;
	const char *testo;
} sv_valore;

// Host callback for a member of a table piece.
// modo: 0 property read, 1 property write (value in args[0]), 2 method call,
// 3 member existence check for the global object (no call: 1 = the member exists).
// Returns 1 if the member exists, 0 if not (the script then gets DISP_E_MEMBERNOTFOUND / DISP_E_UNKNOWNNAME).
typedef int (*sv_chiamata_t)(void *utente, int parte, const char *membro, int modo, int nargs, const sv_valore *args,
	sv_valore *risultato);

// Loads the shared library once (dlopen + dlsym + libwinevbs_init). Returns 1 on success; 0 if missing/invalid.
int sv_carica(const char *percorso_so);
// TPS (E14b, 20/12/2026): clock of the script engine for VBScript's Randomize (VBScript seeds Rnd with GetTickCount):
// the GAME time in ms, so the random sequence is the same at every run; <0 gives the engine back its PC clock.
// 1 = done, 0 = library not loaded or without the function (then the script engine keeps the PC clock).
int sv_orologio_gioco(double ms);
// dlopen handle of libwinevbs (NULL if not loaded): used by src/plugin_oleauto.cpp to resolve the OLEAUT32
// functions DynamicScript.cpp calls (SysAllocString, Variant*, SafeArray*), exported by libwinevbs.
void *sv_modulo(void);
// Registers a foreign IDispatch created by the C++ side (the plugin host's DynamicDispatch) as a foreign
// object (tipo 5); returns its index in the engine table (the table keeps its own AddRef) or -1.
int sv_estraneo_aggiungi(void *handle, void *disp);
// One engine (parser + script engine + site), state STARTED. NULL if the library is not loaded.
void *sv_crea(void);
void sv_distruggi(void *m);
// Runs a block of VBScript. Returns 1 on success, 0 on a script error (see sv_errore).
int sv_esegui(void *m, const char *testo);
// Evaluates one expression and writes its text result into uscita (max bytes, NUL terminated). 1 = ok.
int sv_valuta(void *m, const char *espressione, char *uscita, int max);
// Adds a table piece visible to the script (before running the table script). 1 = ok.
int sv_aggiungi_pezzo(void *m, const char *nome, int parte);
// Adds the global object (SCRIPTITEM_GLOBALMEMBERS): its members are called without prefix. 1 = ok.
int sv_aggiungi_globale(void *m, const char *nome, int parte);
// Sets the class name (coclass of the VUPIICS IDL, e.g. "Flasher") of a piece: VBScript TypeName() returns it
// (Global_TypeName asks IDispatch::GetTypeInfo -> ITypeInfo::GetDocumentation(MEMBERID_NIL)). 1 = ok.
int sv_imposta_classe(void *m, int parte, const char *classe);
// Sets the host callback for every piece member. NULL removes it.
void sv_imposta_chiamata(void *m, sv_chiamata_t f, void *utente);
// Calls a Sub of the script without arguments. 0 if the Sub does not exist or fails.
int sv_chiama(void *m, const char *nome_sub);
// Calls a Sub of the script with arguments. 0 without error if the Sub does not exist.
int sv_chiama_args(void *m, const char *nome_sub, int nargs, const sv_valore *args);
// Lines written by Debug.Print.
int sv_uscita_conta(void *m);
const char *sv_uscita(void *m, int i);
void sv_uscita_svuota(void *m);
// Last error text, empty if none.
const char *sv_errore(void *m);

#ifdef __cplusplus
}
#endif

#endif
