// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - C bridge to libwinevbs (the VBScript engine of VUPIICS, loaded at runtime with dlopen).
// Plain C types only, no Wine types, so the Godot code and the Wine headers never meet. All strings are UTF-8.
// Our own code, GPL-3.0-or-later.
#ifndef SCRIPT_VBS_H
#define SCRIPT_VBS_H

#ifdef __cplusplus
extern "C" {
#endif

// Loads the shared library once (dlopen + dlsym + libwinevbs_init). Returns 1 on success; 0 if missing/invalid.
int sv_carica(const char *percorso_so);
// One engine (parser + script engine + site), state STARTED. NULL if the library is not loaded.
void *sv_crea(void);
void sv_distruggi(void *m);
// Runs a block of VBScript. Returns 1 on success, 0 on a script error (see sv_errore).
int sv_esegui(void *m, const char *testo);
// Evaluates one expression and writes its text result into uscita (max bytes, NUL terminated). 1 = ok.
int sv_valuta(void *m, const char *espressione, char *uscita, int max);
// Calls a Sub of the script without arguments. 0 if the Sub does not exist or fails.
int sv_chiama(void *m, const char *nome_sub);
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
