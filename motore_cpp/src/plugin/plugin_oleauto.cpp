// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - the OLEAUT32 functions VUPIICS core/DynamicScript.cpp calls (BSTR, VARIANT, SAFEARRAY) are
// taken at runtime with dlsym from libwinevbs (the VBScript library the bridge loads; it exports them, see
// terze_parti/libwinevbs/winevbs64.def), so libpinball_vpx does not link against it. Here also the string helpers
// that DynamicScript.cpp expects from VUPIICS src/core/def.cpp (same contract: UTF-8 narrow strings).
// Our own code, GPL-3.0-or-later.
#include "core/stdafx.h"

#include <cstdio>
#include <dlfcn.h>
#include <string>

extern "C" void *sv_modulo(void); // script_vbs.c: dlopen handle of libwinevbs (NULL if not loaded)

static void *cerca(const char *nome)
{
   void *m = sv_modulo();
   if (!m)
      return nullptr;
   return dlsym(m, nome);
}

extern "C" {

BSTR WINAPI SysAllocString(const OLECHAR *psz)
{
   static decltype(&SysAllocString) f = nullptr;
   if (!f)
      f = (decltype(&SysAllocString))cerca("SysAllocString");
   return f ? f(psz) : nullptr;
}

BSTR WINAPI SysAllocStringLen(const OLECHAR *psz, UINT len)
{
   static decltype(&SysAllocStringLen) f = nullptr;
   if (!f)
      f = (decltype(&SysAllocStringLen))cerca("SysAllocStringLen");
   return f ? f(psz, len) : nullptr;
}

void WINAPI SysFreeString(BSTR bstr)
{
   static decltype(&SysFreeString) f = nullptr;
   if (!f)
      f = (decltype(&SysFreeString))cerca("SysFreeString");
   if (f)
      f(bstr);
}

UINT WINAPI SysStringLen(BSTR bstr)
{
   static decltype(&SysStringLen) f = nullptr;
   if (!f)
      f = (decltype(&SysStringLen))cerca("SysStringLen");
   return f ? f(bstr) : 0;
}

void WINAPI VariantInit(VARIANT *v)
{
   static decltype(&VariantInit) f = nullptr;
   if (!f)
      f = (decltype(&VariantInit))cerca("VariantInit");
   if (f)
      f(v);
   else if (v)
      memset(v, 0, sizeof(*v));
}

HRESULT WINAPI VariantClear(VARIANT *v)
{
   static decltype(&VariantClear) f = nullptr;
   if (!f)
      f = (decltype(&VariantClear))cerca("VariantClear");
   return f ? f(v) : (HRESULT)0;
}

HRESULT WINAPI VariantChangeType(VARIANTARG *dst, const VARIANTARG *src, USHORT flags, VARTYPE vt)
{
   static decltype(&VariantChangeType) f = nullptr;
   if (!f)
      f = (decltype(&VariantChangeType))cerca("VariantChangeType");
   return f ? f(dst, src, flags, vt) : (HRESULT)0x80020005; // DISP_E_TYPEMISMATCH
}

SAFEARRAY *WINAPI SafeArrayCreate(VARTYPE vt, UINT dims, SAFEARRAYBOUND *bounds)
{
   static decltype(&SafeArrayCreate) f = nullptr;
   if (!f)
      f = (decltype(&SafeArrayCreate))cerca("SafeArrayCreate");
   return f ? f(vt, dims, bounds) : nullptr;
}

SAFEARRAY *WINAPI SafeArrayCreateVector(VARTYPE vt, LONG lLbound, ULONG cElements)
{
   static decltype(&SafeArrayCreateVector) f = nullptr;
   if (!f)
      f = (decltype(&SafeArrayCreateVector))cerca("SafeArrayCreateVector");
   return f ? f(vt, lLbound, cElements) : nullptr;
}

HRESULT WINAPI SafeArrayAccessData(SAFEARRAY *psa, void **data)
{
   static decltype(&SafeArrayAccessData) f = nullptr;
   if (!f)
      f = (decltype(&SafeArrayAccessData))cerca("SafeArrayAccessData");
   return f ? f(psa, data) : (HRESULT)0x80020009; // DISP_E_EXCEPTION
}

HRESULT WINAPI SafeArrayUnaccessData(SAFEARRAY *psa)
{
   static decltype(&SafeArrayUnaccessData) f = nullptr;
   if (!f)
      f = (decltype(&SafeArrayUnaccessData))cerca("SafeArrayUnaccessData");
   return f ? f(psa) : (HRESULT)0x80020009;
}


BSTR WINAPI SysAllocStringByteLen(LPCSTR psz, UINT len)
{
   static decltype(&SysAllocStringByteLen) f = nullptr;
   if (!f)
      f = (decltype(&SysAllocStringByteLen))cerca("SysAllocStringByteLen");
   return f ? f(psz, len) : nullptr;
}

HRESULT WINAPI VariantCopy(VARIANTARG *dst, const VARIANTARG *src)
{
   static decltype(&VariantCopy) f = nullptr;
   if (!f)
      f = (decltype(&VariantCopy))cerca("VariantCopy");
   return f ? f(dst, src) : (HRESULT)0x80020009;
}

HRESULT WINAPI VariantCopyInd(VARIANT *dst, const VARIANTARG *src)
{
   static decltype(&VariantCopyInd) f = nullptr;
   if (!f)
      f = (decltype(&VariantCopyInd))cerca("VariantCopyInd");
   return f ? f(dst, src) : (HRESULT)0x80020009;
}

HRESULT WINAPI VariantChangeTypeEx(VARIANTARG *dst, const VARIANTARG *src, LCID lcid, USHORT flags, VARTYPE vt)
{
   static decltype(&VariantChangeTypeEx) f = nullptr;
   if (!f)
      f = (decltype(&VariantChangeTypeEx))cerca("VariantChangeTypeEx");
   return f ? f(dst, src, lcid, flags, vt) : (HRESULT)0x80020005;
}

HRESULT WINAPI SafeArrayDestroy(SAFEARRAY *psa)
{
   static decltype(&SafeArrayDestroy) f = nullptr;
   if (!f)
      f = (decltype(&SafeArrayDestroy))cerca("SafeArrayDestroy");
   return f ? f(psa) : (HRESULT)0x80020009;
}

HRESULT WINAPI SafeArrayGetLBound(SAFEARRAY *psa, UINT dim, LONG *bound)
{
   static decltype(&SafeArrayGetLBound) f = nullptr;
   if (!f)
      f = (decltype(&SafeArrayGetLBound))cerca("SafeArrayGetLBound");
   return f ? f(psa, dim, bound) : (HRESULT)0x80020009;
}

HRESULT WINAPI SafeArrayGetUBound(SAFEARRAY *psa, UINT dim, LONG *bound)
{
   static decltype(&SafeArrayGetUBound) f = nullptr;
   if (!f)
      f = (decltype(&SafeArrayGetUBound))cerca("SafeArrayGetUBound");
   return f ? f(psa, dim, bound) : (HRESULT)0x80020009;
}

UINT WINAPI SafeArrayGetDim(SAFEARRAY *psa)
{
   static decltype(&SafeArrayGetDim) f = nullptr;
   if (!f)
      f = (decltype(&SafeArrayGetDim))cerca("SafeArrayGetDim");
   return f ? f(psa) : 0;
}

HRESULT WINAPI SafeArrayGetElement(SAFEARRAY *psa, LONG *index, void *out)
{
   static decltype(&SafeArrayGetElement) f = nullptr;
   if (!f)
      f = (decltype(&SafeArrayGetElement))cerca("SafeArrayGetElement");
   return f ? f(psa, index, out) : (HRESULT)0x80020009;
}

HRESULT WINAPI SafeArrayPutElement(SAFEARRAY *psa, LONG *index, void *in)
{
   static decltype(&SafeArrayPutElement) f = nullptr;
   if (!f)
      f = (decltype(&SafeArrayPutElement))cerca("SafeArrayPutElement");
   return f ? f(psa, index, in) : (HRESULT)0x80020009;
}

HRESULT WINAPI SafeArrayLock(SAFEARRAY *psa)
{
   static decltype(&SafeArrayLock) f = nullptr;
   if (!f)
      f = (decltype(&SafeArrayLock))cerca("SafeArrayLock");
   return f ? f(psa) : (HRESULT)0x80020009;
}

HRESULT WINAPI SafeArrayUnlock(SAFEARRAY *psa)
{
   static decltype(&SafeArrayUnlock) f = nullptr;
   if (!f)
      f = (decltype(&SafeArrayUnlock))cerca("SafeArrayUnlock");
   return f ? f(psa) : (HRESULT)0x80020009;
}

} // extern "C"

// --- helpers expected by DynamicScript.cpp (VUPIICS src/core/def.cpp contract) ---

void ShowError(const char* sz) { fprintf(stderr, "[vpx] ERRORE: %s\n", sz ? sz : ""); }

// WCHAR is 4 bytes on Linux (WINE_UNICODE_NATIVE): a WCHAR is a Unicode code point.
static std::wstring utf8_a_w(const char* s, size_t n)
{
   std::wstring w;
   if (!s)
      return w;
   size_t i = 0;
   while (i < n)
   {
      unsigned char c = (unsigned char)s[i];
      unsigned int cp = 0xFFFD;
      if (c < 0x80) { cp = c; i += 1; }
      else if ((c & 0xE0) == 0xC0 && i + 1 < n) { cp = ((c & 0x1F) << 6) | ((unsigned char)s[i + 1] & 0x3F); i += 2; }
      else if ((c & 0xF0) == 0xE0 && i + 2 < n)
      {
         cp = ((c & 0x0F) << 12) | (((unsigned char)s[i + 1] & 0x3F) << 6) | ((unsigned char)s[i + 2] & 0x3F);
         i += 3;
      }
      else if ((c & 0xF8) == 0xF0 && i + 3 < n)
      {
         cp = ((c & 0x07) << 18) | (((unsigned char)s[i + 1] & 0x3F) << 12) | (((unsigned char)s[i + 2] & 0x3F) << 6)
            | ((unsigned char)s[i + 3] & 0x3F);
         i += 4;
      }
      else
         i += 1;
      w.push_back((wchar_t)cp);
   }
   return w;
}

static std::string w_a_utf8(const WCHAR* wz, size_t n)
{
   std::string out;
   if (!wz)
      return out;
   for (size_t i = 0; i < n; i++)
   {
      unsigned int cp = (unsigned int)wz[i];
      if (cp < 0x80)
         out.push_back((char)cp);
      else if (cp < 0x800)
      {
         out.push_back((char)(0xC0 | (cp >> 6)));
         out.push_back((char)(0x80 | (cp & 0x3F)));
      }
      else if (cp < 0x10000)
      {
         out.push_back((char)(0xE0 | (cp >> 12)));
         out.push_back((char)(0x80 | ((cp >> 6) & 0x3F)));
         out.push_back((char)(0x80 | (cp & 0x3F)));
      }
      else
      {
         out.push_back((char)(0xF0 | (cp >> 18)));
         out.push_back((char)(0x80 | ((cp >> 12) & 0x3F)));
         out.push_back((char)(0x80 | ((cp >> 6) & 0x3F)));
         out.push_back((char)(0x80 | (cp & 0x3F)));
      }
   }
   return out;
}

BSTR MakeWideBSTR(const char* sz, size_t length)
{
   const std::wstring w = utf8_a_w(sz, length);
   BSTR b = SysAllocStringLen(nullptr, (UINT)w.size());
   if (b && !w.empty())
      memcpy(b, w.data(), w.size() * sizeof(WCHAR));
   return b;
}

BSTR MakeWideBSTR(const std::string& sz) { return MakeWideBSTR(sz.c_str(), sz.length()); }

std::string MakeString(const WCHAR* wz)
{
   if (!wz)
      return std::string();
   size_t n = 0;
   while (wz[n] != 0)
      n++;
   return w_a_utf8(wz, n);
}

char* MakeCharArray(const WCHAR* wz, int length)
{
   const std::string s = w_a_utf8(wz, (size_t)(length > 0 ? length : 0));
   char* p = new char[s.size() + 1];
   memcpy(p, s.c_str(), s.size() + 1);
   return p;
}
