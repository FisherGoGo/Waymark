#include "flutter_window.h"

#include <optional>
#include <commctrl.h>
#include <windowsx.h>
#include <flutter/standard_method_codec.h>

#include "flutter/generated_plugin_registrant.h"

namespace {
// The Flutter child covers the top sizing border. Pass just that strip to
// the host so Windows retains native cursor and corner-resize behavior.
LRESULT TopResizeHit(HWND host, LPARAM position) {
  if (IsZoomed(host)) return HTCLIENT;
  RECT bounds;
  GetWindowRect(host, &bounds);
  const UINT dpi = GetDpiForWindow(host);
  const int grip = MulDiv(5, dpi, 96);
  if (GET_Y_LPARAM(position) >= bounds.top + grip) return HTCLIENT;
  const int x = GET_X_LPARAM(position);
  if (x < bounds.left + grip * 3) return HTTOPLEFT;
  if (x >= bounds.right - grip * 3) return HTTOPRIGHT;
  return HTTOP;
}

LRESULT CALLBACK ViewProc(HWND view, UINT msg, WPARAM wp, LPARAM lp,
                          UINT_PTR id, DWORD_PTR) {
  if (msg == WM_NCHITTEST && TopResizeHit(GetParent(view), lp) != HTCLIENT) {
    return HTTRANSPARENT;
  }
  if (msg == WM_NCDESTROY) RemoveWindowSubclass(view, ViewProc, id);
  return DefSubclassProc(view, msg, wp, lp);
}
}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  // Force a fresh non-client layout before sizing the Flutter surface.
  SetWindowPos(GetHandle(), nullptr, 0, 0, 0, 0,
               SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE |
                   SWP_FRAMECHANGED);
  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  HWND view = flutter_controller_->view()->GetNativeWindow();
  SetChildContent(view);
  SetWindowSubclass(view, ViewProc, 1, 0);
  window_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "waymark/window",
      &flutter::StandardMethodCodec::GetInstance());
  window_channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    const auto& action = call.method_name();
    HWND host = GetHandle();
    if (action == "isMaximized") {
      result->Success(flutter::EncodableValue(IsZoomed(host) != FALSE));
      return;
    }
    if (action == "drag" || action == "menu") {
      POINT point;
      GetCursorPos(&point);
      ReleaseCapture();
      PostMessage(host, action == "drag" ? WM_NCLBUTTONDOWN : WM_NCRBUTTONUP,
                  HTCAPTION, MAKELPARAM(point.x, point.y));
    } else if (action == "toggle") {
      PostMessage(host, WM_SYSCOMMAND,
                  IsZoomed(host) ? SC_RESTORE : SC_MAXIMIZE, 0);
    } else if (action == "minimize") {
      PostMessage(host, WM_SYSCOMMAND, SC_MINIMIZE, 0);
    } else if (action == "close") {
      PostMessage(host, WM_CLOSE, 0, 0);
    } else {
      result->NotImplemented();
      return;
    }
    result->Success();
  });

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  window_channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == WM_NCCALCSIZE) {
    // Keep the native side and bottom frame and only reclaim the caption.
    auto& client = wparam ? reinterpret_cast<NCCALCSIZE_PARAMS*>(lparam)->rgrc[0]
                          : *reinterpret_cast<RECT*>(lparam);
    const LONG top = client.top;
    DefWindowProc(hwnd, message, wparam, lparam);
    client.top = top;
    if (IsZoomed(hwnd)) {
      const UINT dpi = GetDpiForWindow(hwnd);
      client.top += GetSystemMetricsForDpi(SM_CYSIZEFRAME, dpi) +
                    GetSystemMetricsForDpi(SM_CXPADDEDBORDER, dpi);
    }
    return 0;
  }
  if (message == WM_NCHITTEST) {
    const auto hit = TopResizeHit(hwnd, lparam);
    if (hit != HTCLIENT) return hit;
  }
  if (message == WM_SIZE && window_channel_ && wparam != SIZE_MINIMIZED) {
    const bool maximized = IsZoomed(hwnd) != FALSE;
    if (maximized != maximized_) {
      maximized_ = maximized;
      window_channel_->InvokeMethod("maximized",
          std::make_unique<flutter::EncodableValue>(maximized));
    }
  }
  if (message == WM_GETMINMAXINFO) {
    auto* sizes = reinterpret_cast<MINMAXINFO*>(lparam);
    const UINT dpi = GetDpiForWindow(hwnd);
    sizes->ptMinTrackSize = {MulDiv(380, dpi, 96), MulDiv(450, dpi, 96)};
    return 0;
  }
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
