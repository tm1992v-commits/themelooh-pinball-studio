// SPDX-License-Identifier: GPL-3.0-or-later
// Pinball Editor 2D - the minimum of VUPIICS src/core/stdafx.h that VUPIICS core/DynamicScript.cpp needs to
// compile UNCHANGED (it does #include "core/stdafx.h"). Used only by the plugin host environment (core_env in
// SConstruct); this is NOT vpx_originale/collegamenti/ (the replacement headers of the original physics).
// Our own code, GPL-3.0-or-later.
#pragma once

#ifndef NOMINMAX
#define NOMINMAX
#endif
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#include <oleauto.h>
#include <cassert>
#include <cstdint>
#include <cstring>
#include <iostream>
#include <string>

using namespace std::string_literals;
using namespace std::string_view_literals;
using std::string;
using std::wstring;

// DynamicScript.cpp only logs errors (VUPIICS uses plog).
#define PLOGE (std::cerr << "[vpx] ")

// Same contract as VUPIICS src/core/def.h: names are case insensitive, ASCII only.
inline string lowerCase(string input)
{
   for (char& c : input)
      if (c >= 'A' && c <= 'Z')
         c = (char)(c + 32);
   return input;
}

// VUPIICS src/core/def.cpp helpers used by DynamicScript.cpp (implemented in src/plugin_oleauto.cpp).
void ShowError(const char* sz);
BSTR MakeWideBSTR(const char* sz, size_t length);
BSTR MakeWideBSTR(const std::string& sz);
std::string MakeString(const WCHAR* wz);
char* MakeCharArray(const WCHAR* wz, int length);
