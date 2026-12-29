#include "clipboardvirtualfiles_win.h"
#include "clipboardfilemanifest.h"
#include <Limelight.h>
#include <QDebug>
#include <atomic>
#include <limits>
#include <stdexcept>
#include <windows.h>
#include <shlobj.h>

namespace {
void check(bool condition, const char* message) {
    if (!condition) throw std::runtime_error(message);
}
template<typename T> struct ComRelease {
    void operator()(T* value) const { if (value) value->Release(); }
};
template<typename T> using ComPtr = std::unique_ptr<T, ComRelease<T>>;
struct Medium {
    STGMEDIUM value {};
    ~Medium() { if (value.tymed) ReleaseStgMedium(&value); }
};
}

void testVirtualFiles() {
    constexpr quint64 size = 8 * 1024 * 1024 + 19;
    QByteArray manifest;
    const QVector<ClipboardFileEntry> entries {
        {LI_CLIPBOARD_FILE_TYPE_DIRECTORY, QStringLiteral("中文目录"), QString(), 0, 0},
        {LI_CLIPBOARD_FILE_TYPE_REGULAR, QStringLiteral("中文目录/file.bin"), QString(), size, 0},
        {LI_CLIPBOARD_FILE_TYPE_REGULAR, QStringLiteral("empty.txt"), QString(), 0, 0}
    };
    check(ClipboardFileManifest::encode(entries, manifest), "Cannot encode COM test manifest");
    std::atomic<int> manifests {0}, requests {0}, streams {0};
    std::atomic<bool> canceled {false};
    auto streamFactory = [&](quint32 index, quint64 length) {
        check(index == 1 || index == 2, "Directory exposed as file stream");
        ++streams;
        return std::make_shared<ClipboardFileStream>(length,
            [&, length]() -> ClipboardFileStream::Loader {
                return [&, length](quint64 offset, const ClipboardFileStream::Sink& sink, const ClipboardFileStream::Canceled& stopped) {
                    ++requests;
                    while (offset < length && !stopped()) {
                        const int count = static_cast<int>(std::min<quint64>(65536, length - offset));
                        QByteArray bytes(count, Qt::Uninitialized);
                        for (int i = 0; i < count; ++i) bytes[i] = static_cast<char>((offset + i) % 251);
                        sink(bytes);
                        offset += count;
                    }
                };
            }, [&] { return canceled.load(); });
    };
    ComPtr<IDataObject> object(ClipboardVirtualFiles::createRemoteDataObject(
        "Moonlight.Regression.PrivateMarker", "test", [&] { ++manifests; return manifest; }, streamFactory));
    check(object != nullptr && manifests == 0 && streams == 0, "COM object must be lazy");
    FORMATETC descriptor {static_cast<CLIPFORMAT>(RegisterClipboardFormatW(CFSTR_FILEDESCRIPTORW)), nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
    Medium descriptors;
    check(object->GetData(&descriptor, &descriptors.value) == S_OK, "File descriptors unavailable");
    const auto* group = static_cast<FILEGROUPDESCRIPTORW*>(GlobalLock(descriptors.value.hGlobal));
    check(group && group->cItems == 3, "Descriptor count mismatch");
    check(std::wstring(group->fgd[1].cFileName) == L"中文目录\\file.bin", "Unicode descriptor path mismatch");
    check(group->fgd[1].nFileSizeLow == size, "Descriptor size mismatch");
    GlobalUnlock(descriptors.value.hGlobal);
    check(manifests == 1 && streams == 0, "Metadata lookup fetched file bytes");
    FORMATETC format {static_cast<CLIPFORMAT>(RegisterClipboardFormatW(CFSTR_FILECONTENTS)), nullptr, DVASPECT_CONTENT, 1, TYMED_ISTREAM};
    Medium content;
    check(object->GetData(&format, &content.value) == S_OK, "IStream unavailable");
    IStream* stream = content.value.pstm;
    check(streams == 0, "File stream opened before Read");
    STATSTG stat {};
    check(stream->Stat(&stat, STATFLAG_NONAME) == S_OK && stat.cbSize.QuadPart == size, "IStream Stat mismatch");
    char bytes[65536];
    ULONG read = 0;
    for (quint64 offset = 0; offset < size;) {
        const ULONG wanted = static_cast<ULONG>(std::min<quint64>(sizeof(bytes), size - offset));
        check(stream->Read(bytes, wanted, &read) == S_OK && read == wanted, "Small Explorer read failed");
        for (ULONG i = 0; i < read; ++i) check(static_cast<unsigned char>(bytes[i]) == (offset + i) % 251, "IStream data mismatch");
        offset += read;
    }
    check(requests == 1 && streams == 1, "Small COM reads restarted the network request");
    check(stream->Read(bytes, 1, &read) == S_FALSE && read == 0, "COM EOF semantics wrong");
    LARGE_INTEGER position {}; position.QuadPart = 17;
    check(stream->Seek(position, STREAM_SEEK_SET, nullptr) == S_OK, "Backward COM seek failed");
    IStream* cloneRaw = nullptr;
    check(stream->Clone(&cloneRaw) == S_OK, "COM clone failed");
    ComPtr<IStream> clone(cloneRaw);
    check(clone->Read(bytes, 1, &read) == S_OK && static_cast<unsigned char>(bytes[0]) == 17, "Clone cursor mismatch");
    check(stream->Read(bytes, 1, &read) == S_OK && static_cast<unsigned char>(bytes[0]) == 17, "Clone disturbed original cursor");
    position.QuadPart = (std::numeric_limits<LONGLONG>::min)();
    check(stream->Seek(position, STREAM_SEEK_CUR, nullptr) == STG_E_INVALIDFUNCTION, "Invalid seek was accepted");
    position.QuadPart = 0;
    check(stream->Seek(position, STREAM_SEEK_SET, nullptr) == S_OK, "Rewind failed");
    IStream* destinationRaw = nullptr;
    check(CreateStreamOnHGlobal(nullptr, TRUE, &destinationRaw) == S_OK, "Cannot create CopyTo target");
    ComPtr<IStream> destination(destinationRaw);
    ULARGE_INTEGER count {}, copied {}, written {}; count.QuadPart = size + 1;
    check(stream->CopyTo(destination.get(), count, &copied, &written) == S_FALSE && copied.QuadPart == size && written.QuadPart == size, "CopyTo accepted a short copy");
    format.lindex = 0;
    Medium directory;
    check(object->GetData(&format, &directory.value) == DV_E_LINDEX, "Directory accepted as stream");
    format.lindex = 2;
    Medium empty;
    check(object->GetData(&format, &empty.value) == S_OK && empty.value.pstm->Read(bytes, 1, &read) == S_FALSE && read == 0, "Empty virtual file failed");
    canceled = true;
    position.QuadPart = 0;
    check(stream->Seek(position, STREAM_SEEK_SET, nullptr) == S_OK, "Cancel rewind failed");
    check(FAILED(stream->Read(bytes, 1, &read)) && read == 0, "Canceled COM stream returned bytes");
    qInfo() << "COM virtual files passed: lazy metadata, Unicode, small reads, EOF, seek, Clone, CopyTo, empty file, cancellation";
}
