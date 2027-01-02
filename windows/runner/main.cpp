#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <ole2.h>
#include <windows.h>

#include <string>

#include "flutter_window.h"
#include "utils.h"

namespace {

// Trial only: previews and exports are written to the temporary folder by
// document name, so the trial keeps its own and never replaces a document the
// original program has open.
void UseOwnTempFolder() {
  wchar_t base[MAX_PATH + 1] = {};
  const DWORD length = ::GetTempPathW(MAX_PATH + 1, base);
  if (length == 0 || length > MAX_PATH) {
    return;
  }
  const std::wstring own = std::wstring(base) + L"AlsayehTrial";
  if (!::CreateDirectoryW(own.c_str(), nullptr) &&
      ::GetLastError() != ERROR_ALREADY_EXISTS) {
    return;
  }
  ::SetEnvironmentVariableW(L"TMP", own.c_str());
  ::SetEnvironmentVariableW(L"TEMP", own.c_str());
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  UseOwnTempFolder();

  // Initialize COM (apartment threaded), so that it is available for use in the
  // library and/or plugins, and OLE for files dropped on the window.
  ::OleInitialize(nullptr);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1366, 768);
  if (!window.Create(L"\u0627\u0644\u0633\u0627\u064A\u062D \u062A\u062C\u0631\u064A\u0628\u064A\u0629", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::OleUninitialize();
  return EXIT_SUCCESS;
}
