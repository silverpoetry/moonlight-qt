#pragma once

#include <QByteArray>

#include <functional>
#include <memory>
#include "clipboardfilestream.h"

struct IDataObject;

namespace ClipboardVirtualFiles {
    using ManifestCallback = std::function<QByteArray()>;
    using StreamFactory = std::function<std::shared_ptr<ClipboardFileStream>(quint32 fileIndex, quint64 size)>;

    // Creates an owned COM reference without modifying the system clipboard.
    // The caller must Release() the returned object, or transfer it to the broker.
    IDataObject* createRemoteDataObject(const QByteArray& markerMime,
                                       const QByteArray& markerData,
                                       ManifestCallback manifestCallback,
                                       StreamFactory streamFactory);

    bool setRemoteFiles(const QByteArray& markerMime,
                        const QByteArray& markerData,
                        ManifestCallback manifestCallback,
                        StreamFactory streamFactory);

    bool hasMarker(const QByteArray& markerMime);

    bool hasRemoteFiles(const QByteArray& markerMime);
}
