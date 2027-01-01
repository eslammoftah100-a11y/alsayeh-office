#ifndef RUNNER_DROP_TARGET_H_
#define RUNNER_DROP_TARGET_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <ole2.h>
#include <windows.h>

#include <memory>

// Receives files dragged from Explorer onto the Flutter view and reports them
// to Dart on the "alsayeh/drop" channel (lib/services/file_drop.dart).
class FileDropTarget : public IDropTarget {
 public:
  FileDropTarget(HWND view, flutter::BinaryMessenger* messenger);

  // Must be called before the Flutter engine is destroyed.
  void Detach();

  // IUnknown:
  HRESULT STDMETHODCALLTYPE QueryInterface(REFIID riid, void** out) override;
  ULONG STDMETHODCALLTYPE AddRef() override;
  ULONG STDMETHODCALLTYPE Release() override;

  // IDropTarget:
  HRESULT STDMETHODCALLTYPE DragEnter(IDataObject* data, DWORD keys, POINTL pt,
                                      DWORD* effect) override;
  HRESULT STDMETHODCALLTYPE DragOver(DWORD keys, POINTL pt,
                                     DWORD* effect) override;
  HRESULT STDMETHODCALLTYPE DragLeave() override;
  HRESULT STDMETHODCALLTYPE Drop(IDataObject* data, DWORD keys, POINTL pt,
                                 DWORD* effect) override;

 private:
  virtual ~FileDropTarget() = default;

  void Send(const char* method, POINTL pt,
            flutter::EncodableList files = flutter::EncodableList());
  DWORD Effect() const;

  LONG refs_ = 1;
  HWND view_;
  bool registered_ = false;
  bool has_files_ = false;
  // Dart answers each move: is there a place under the cursor that takes files?
  bool accept_ = false;
  POINTL last_ = {-1, -1};
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_DROP_TARGET_H_
