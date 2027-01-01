#include "drop_target.h"

#include <flutter/standard_method_codec.h>
#include <shellapi.h>

#include <string>
#include <utility>

#include "utils.h"

namespace {

FORMATETC HDropFormat() {
  return FORMATETC{CF_HDROP, nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
}

}  // namespace

FileDropTarget::FileDropTarget(HWND view, flutter::BinaryMessenger* messenger)
    : view_(view) {
  channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          messenger, "alsayeh/drop",
          &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "accept") {
          const auto* value =
              call.arguments() ? std::get_if<bool>(call.arguments()) : nullptr;
          accept_ = value != nullptr && *value;
          result->Success();
        } else {
          result->NotImplemented();
        }
      });
  registered_ = SUCCEEDED(::RegisterDragDrop(view_, this));
}

void FileDropTarget::Detach() {
  if (registered_) {
    ::RevokeDragDrop(view_);
    registered_ = false;
  }
  if (channel_) {
    channel_->SetMethodCallHandler(nullptr);
    channel_ = nullptr;
  }
}

HRESULT FileDropTarget::QueryInterface(REFIID riid, void** out) {
  if (out == nullptr) {
    return E_POINTER;
  }
  if (riid == IID_IUnknown || riid == IID_IDropTarget) {
    *out = static_cast<IDropTarget*>(this);
    AddRef();
    return S_OK;
  }
  *out = nullptr;
  return E_NOINTERFACE;
}

ULONG FileDropTarget::AddRef() { return ::InterlockedIncrement(&refs_); }

ULONG FileDropTarget::Release() {
  const LONG left = ::InterlockedDecrement(&refs_);
  if (left == 0) {
    delete this;
  }
  return left;
}

DWORD FileDropTarget::Effect() const {
  return has_files_ && accept_ ? DROPEFFECT_COPY : DROPEFFECT_NONE;
}

void FileDropTarget::Send(const char* method, POINTL pt,
                          flutter::EncodableList files) {
  if (!channel_) {
    return;
  }
  POINT p = {pt.x, pt.y};
  ::ScreenToClient(view_, &p);
  flutter::EncodableMap args;
  args[flutter::EncodableValue("x")] =
      flutter::EncodableValue(static_cast<int32_t>(p.x));
  args[flutter::EncodableValue("y")] =
      flutter::EncodableValue(static_cast<int32_t>(p.y));
  args[flutter::EncodableValue("files")] =
      flutter::EncodableValue(std::move(files));
  channel_->InvokeMethod(
      method, std::make_unique<flutter::EncodableValue>(std::move(args)));
}

HRESULT FileDropTarget::DragEnter(IDataObject* data, DWORD keys, POINTL pt,
                                  DWORD* effect) {
  FORMATETC format = HDropFormat();
  has_files_ = data != nullptr && data->QueryGetData(&format) == S_OK;
  accept_ = false;
  last_ = pt;
  if (has_files_) {
    Send("over", pt);
  }
  *effect = Effect();
  return S_OK;
}

HRESULT FileDropTarget::DragOver(DWORD keys, POINTL pt, DWORD* effect) {
  if (has_files_ && (pt.x != last_.x || pt.y != last_.y)) {
    last_ = pt;
    Send("over", pt);
  }
  *effect = Effect();
  return S_OK;
}

HRESULT FileDropTarget::DragLeave() {
  if (has_files_) {
    Send("leave", last_);
  }
  has_files_ = false;
  accept_ = false;
  return S_OK;
}

HRESULT FileDropTarget::Drop(IDataObject* data, DWORD keys, POINTL pt,
                             DWORD* effect) {
  *effect = DROPEFFECT_NONE;
  if (!has_files_ || data == nullptr) {
    return S_OK;
  }
  flutter::EncodableList files;
  FORMATETC format = HDropFormat();
  STGMEDIUM medium = {};
  if (SUCCEEDED(data->GetData(&format, &medium))) {
    if (HDROP drop = static_cast<HDROP>(::GlobalLock(medium.hGlobal))) {
      const UINT count = ::DragQueryFileW(drop, 0xFFFFFFFF, nullptr, 0);
      for (UINT i = 0; i < count; ++i) {
        const UINT length = ::DragQueryFileW(drop, i, nullptr, 0);
        std::wstring path(length + 1, L'\0');
        ::DragQueryFileW(drop, i, path.data(), length + 1);
        files.push_back(
            flutter::EncodableValue(Utf8FromUtf16(path.c_str())));
      }
      ::GlobalUnlock(medium.hGlobal);
    }
    ::ReleaseStgMedium(&medium);
  }
  *effect = Effect();
  Send("drop", pt, std::move(files));
  has_files_ = false;
  accept_ = false;
  return S_OK;
}
