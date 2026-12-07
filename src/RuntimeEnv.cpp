#include "RuntimeEnv.h"

#include <cstdlib>
#include <filesystem>
#include <string>

#ifdef _WIN32
  #define NOMINMAX
  #include <windows.h>
  #include <shlobj.h>
#endif

using namespace std;

#ifdef _WIN32
namespace {

// Wide → UTF-8 helper (FIXED: no overflow)
static string utf8_from_wide(const wchar_t* w) {
  if (!w) return {};
  int n = WideCharToMultiByte(CP_UTF8, 0, w, -1, nullptr, 0, nullptr, nullptr);
  if (n <= 0) return {};
  string s;
  s.resize(n); // includes NUL
  WideCharToMultiByte(CP_UTF8, 0, w, -1, s.data(), n, nullptr, nullptr);
  s.resize(n - 1); // drop NUL
  return s;
}

} // namespace
#endif

string RuntimeEnv::toForwardSlashes(string s) {
  for (char& c : s) if (c == '\\') c = '/';
  return s;
}

void RuntimeEnv::ensureDir(const string& path) {
  std::error_code ec;
  std::filesystem::create_directories(std::filesystem::path(path), ec);
}

void RuntimeEnv::setEnv(const char* key, const string& val) {
#ifdef _WIN32
  _putenv_s(key, val.c_str());
  SetEnvironmentVariableA(key, val.c_str());
#else
  setenv(key, val.c_str(), 1);
#endif
}

void RuntimeEnv::unsetEnv(const char* key) {
#ifdef _WIN32
  // Clear for BOTH CRT and WinAPI.
  _putenv_s(key, "");
  SetEnvironmentVariableA(key, nullptr);
#else
  unsetenv(key);
#endif
}

string RuntimeEnv::exeDir() {
#ifdef _WIN32
  wchar_t buf[MAX_PATH];
  DWORD n = GetModuleFileNameW(nullptr, buf, MAX_PATH);
  if (n == 0 || n >= MAX_PATH) return ".";
  std::filesystem::path p = utf8_from_wide(buf);
  return toForwardSlashes(p.parent_path().string());
#else
  return ".";
#endif
}

#ifdef _WIN32
string RuntimeEnv::localAppDataDir() {
  PWSTR wpath = nullptr;

  // KF_FLAG_CREATE makes sure the folder exists
  HRESULT hr = SHGetKnownFolderPath(FOLDERID_LocalAppData, KF_FLAG_CREATE, nullptr, &wpath);
  if (FAILED(hr) || !wpath) {
    // Fallback to env var if shell call fails for any reason
    if (const char* la = getenv("LOCALAPPDATA")) return toForwardSlashes(la);
    return exeDir();
  }

  string out = toForwardSlashes(utf8_from_wide(wpath));
  CoTaskMemFree(wpath);
  return out;
}
#endif


void RuntimeEnv::setup() {
#ifdef _WIN32
  const string root = exeDir();

  // Prefer bundled DLLs/tools
  if (const char* oldPath = getenv("PATH"))
    setEnv("PATH", root + ";" + oldPath);
  else
    setEnv("PATH", root);

  // Writable per-user base
  const string appBase   = localAppDataDir() + "/desk-topper";
  const string cacheHome = appBase + "/cache";

  ensureDir(cacheHome);
  ensureDir(cacheHome + "/fontconfig");

  setEnv("HOME", appBase);
  setEnv("XDG_CACHE_HOME", cacheHome);

  // Some configs still probe these legacy locations (safe to create)
  ensureDir(appBase + "/.cache/fontconfig");
  ensureDir(appBase + "/.fontconfig");

  // Many Windows fontconfig builds respect this (even if not always documented).
  // If ignored, harmless; if respected, it hard-pins the cache dir.
  setEnv("FC_CACHEDIR", cacheHome + "/fontconfig");

  // Fontconfig: read-only config, writable cache
  setEnv("FONTCONFIG_PATH", root + "/etc/fonts");
  setEnv("FONTCONFIG_FILE", root + "/etc/fonts/fonts.conf");

  setEnv("PANGOCAIRO_BACKEND", "fc");

  // App resources
  setEnv("DESK_TOPPER_FONT_DIR", root + "/share/desk-topper/fonts");
  setEnv("GSETTINGS_SCHEMA_DIR", root + "/share/glib-2.0/schemas");
  setEnv("GDK_PIXBUF_MODULEDIR", root + "/lib/gdk-pixbuf-2.0/2.10.0/loaders");
  setEnv("GDK_PIXBUF_MODULE_FILE", root + "/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache");
#endif
}

#ifdef _WIN32
#if defined(__GNUC__)
__attribute__((constructor(101)))
static void desk_topper_runtimeenv_premain() {
  RuntimeEnv::setup();
}
#endif
#endif