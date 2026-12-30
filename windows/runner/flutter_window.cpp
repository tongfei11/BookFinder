#include "flutter_window.h"

#include <dpapi.h>
#include <flutter/standard_method_codec.h>
#include <shlobj.h>
#include <windows.h>

#include <cstdio>
#include <optional>
#include <string>
#include <vector>

#include "flutter/generated_plugin_registrant.h"

namespace {

std::wstring SanitizeKeyForFileName(const std::string& key) {
  std::wstring out;
  out.reserve(key.size() * 2);
  for (unsigned char c : key) {
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
        (c >= '0' && c <= '9') || c == '_' || c == '-') {
      out.push_back(static_cast<wchar_t>(c));
    } else {
      wchar_t buf[5];
      swprintf_s(buf, L"_%02x", c);
      out.append(buf);
    }
  }
  return out;
}

bool EnsureDirectoryExists(const std::wstring& path) {
  if (CreateDirectoryW(path.c_str(), nullptr)) {
    return true;
  }
  return GetLastError() == ERROR_ALREADY_EXISTS;
}

bool ResolveSecureFilePath(const std::string& key, std::wstring* out_path) {
  PWSTR app_data = nullptr;
  if (FAILED(SHGetKnownFolderPath(FOLDERID_RoamingAppData, 0, nullptr,
                                  &app_data)) ||
      app_data == nullptr) {
    return false;
  }
  std::wstring base(app_data);
  CoTaskMemFree(app_data);

  std::wstring dir1 = base + L"\\com.tongfei11";
  std::wstring dir2 = dir1 + L"\\BookFinder";
  std::wstring dir3 = dir2 + L"\\secure";
  if (!EnsureDirectoryExists(dir1) || !EnsureDirectoryExists(dir2) ||
      !EnsureDirectoryExists(dir3)) {
    return false;
  }
  *out_path = dir3 + L"\\" + SanitizeKeyForFileName(key) + L".dpapi";
  return true;
}

bool WriteBytesAtomic(const std::wstring& path, const BYTE* data, DWORD size) {
  std::wstring tmp_path = path + L".tmp";
  HANDLE hFile = CreateFileW(tmp_path.c_str(), GENERIC_WRITE, 0, nullptr,
                             CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (hFile == INVALID_HANDLE_VALUE) {
    return false;
  }
  DWORD written = 0;
  BOOL ok = WriteFile(hFile, data, size, &written, nullptr);
  FlushFileBuffers(hFile);
  CloseHandle(hFile);
  if (!ok || written != size) {
    DeleteFileW(tmp_path.c_str());
    return false;
  }
  if (!MoveFileExW(tmp_path.c_str(), path.c_str(),
                   MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH)) {
    DeleteFileW(tmp_path.c_str());
    return false;
  }
  return true;
}

enum class ReadFileStatus { kOk, kNotFound, kError };

ReadFileStatus ReadAllBytes(const std::wstring& path,
                            std::vector<BYTE>* out_bytes) {
  HANDLE hFile = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ,
                             nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL,
                             nullptr);
  if (hFile == INVALID_HANDLE_VALUE) {
    const DWORD err = GetLastError();
    return (err == ERROR_FILE_NOT_FOUND || err == ERROR_PATH_NOT_FOUND)
               ? ReadFileStatus::kNotFound
               : ReadFileStatus::kError;
  }
  LARGE_INTEGER file_size{};
  if (!GetFileSizeEx(hFile, &file_size) || file_size.QuadPart < 0 ||
      file_size.QuadPart > 1024 * 1024) {
    CloseHandle(hFile);
    return ReadFileStatus::kError;
  }
  out_bytes->resize(static_cast<size_t>(file_size.QuadPart));
  DWORD total_read = 0;
  while (total_read < static_cast<DWORD>(out_bytes->size())) {
    DWORD chunk = 0;
    if (!ReadFile(hFile, out_bytes->data() + total_read,
                  static_cast<DWORD>(out_bytes->size()) - total_read, &chunk,
                  nullptr) ||
        chunk == 0) {
      CloseHandle(hFile);
      return ReadFileStatus::kError;
    }
    total_read += chunk;
  }
  CloseHandle(hFile);
  return ReadFileStatus::kOk;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

void FlutterWindow::RegisterSecureStorageChannel() {
  secure_storage_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "bookfinder/secure_storage",
          &flutter::StandardMethodCodec::GetInstance());

  secure_storage_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        const auto* args =
            std::get_if<flutter::EncodableMap>(call.arguments());
        if (!args) {
          result->Error("invalid_args", "Missing arguments");
          return;
        }
        auto key_it = args->find(flutter::EncodableValue("key"));
        if (key_it == args->end()) {
          result->Error("invalid_args", "Missing key");
          return;
        }
        const auto* key = std::get_if<std::string>(&key_it->second);
        if (!key || key->empty()) {
          result->Error("invalid_args", "Empty key");
          return;
        }

        std::wstring file_path;
        if (!ResolveSecureFilePath(*key, &file_path)) {
          result->Error("storage_path_failed",
                        "Could not resolve AppData secure directory");
          return;
        }

        const std::string& method = call.method_name();
        if (method == "read") {
          std::vector<BYTE> encrypted;
          const ReadFileStatus status = ReadAllBytes(file_path, &encrypted);
          if (status == ReadFileStatus::kNotFound) {
            result->Success(flutter::EncodableValue());
            return;
          }
          if (status != ReadFileStatus::kOk || encrypted.empty()) {
            result->Error("dpapi_read_failed", "Failed to read encrypted blob");
            return;
          }
          DATA_BLOB in_blob{};
          in_blob.pbData = encrypted.data();
          in_blob.cbData = static_cast<DWORD>(encrypted.size());
          DATA_BLOB out_blob{};
          if (!CryptUnprotectData(&in_blob, nullptr, nullptr, nullptr, nullptr,
                                  CRYPTPROTECT_UI_FORBIDDEN, &out_blob)) {
            result->Error("dpapi_decrypt_failed",
                          "CryptUnprotectData failed");
            return;
          }
          std::string plain(reinterpret_cast<const char*>(out_blob.pbData),
                            out_blob.cbData);
          SecureZeroMemory(out_blob.pbData, out_blob.cbData);
          LocalFree(out_blob.pbData);
          result->Success(flutter::EncodableValue(plain));
        } else if (method == "write") {
          auto val_it = args->find(flutter::EncodableValue("value"));
          if (val_it == args->end()) {
            result->Error("invalid_args", "Missing value");
            return;
          }
          const auto* value = std::get_if<std::string>(&val_it->second);
          if (!value) {
            result->Error("invalid_args", "Invalid value");
            return;
          }
          DATA_BLOB in_blob{};
          in_blob.pbData = reinterpret_cast<BYTE*>(
              const_cast<char*>(value->data()));
          in_blob.cbData = static_cast<DWORD>(value->size());
          DATA_BLOB out_blob{};
          if (!CryptProtectData(&in_blob, L"BookFinderCredential", nullptr,
                                nullptr, nullptr, CRYPTPROTECT_UI_FORBIDDEN,
                                &out_blob)) {
            result->Error("dpapi_encrypt_failed", "CryptProtectData failed");
            return;
          }
          const bool ok =
              WriteBytesAtomic(file_path, out_blob.pbData, out_blob.cbData);
          LocalFree(out_blob.pbData);
          if (ok) {
            result->Success(flutter::EncodableValue(true));
          } else {
            result->Error("dpapi_write_failed",
                          "Failed to write encrypted blob");
          }
        } else if (method == "delete") {
          if (DeleteFileW(file_path.c_str()) ||
              GetLastError() == ERROR_FILE_NOT_FOUND) {
            result->Success(flutter::EncodableValue(true));
          } else {
            result->Error("dpapi_delete_failed",
                          "Failed to delete encrypted blob");
          }
        } else {
          result->NotImplemented();
        }
      });
}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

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
  RegisterSecureStorageChannel();
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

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
  secure_storage_channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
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
