#pragma once

#include <QByteArray>
#include <condition_variable>
#include <deque>
#include <exception>
#include <functional>
#include <mutex>
#include <thread>

// Adapts a continuous network response to arbitrary IStream reads. Every stream,
// including Clone(), owns its cursor and a bounded producer/consumer buffer.
class ClipboardFileStream final {
public:
    using Canceled = std::function<bool()>;
    using Sink = std::function<void(const QByteArray&)>;
    using Loader = std::function<void(quint64, const Sink&, const Canceled&)>;
    using LoaderFactory = std::function<Loader()>;

    ClipboardFileStream(quint64 size, LoaderFactory factory, Canceled canceled);
    ~ClipboardFileStream();
    QByteArray read(quint64 offset, quint32 length);
    void reset();

private:
    void run(LoaderFactory factory);
    bool canceledLocked(quint64 ticket) const;
    static constexpr size_t BufferLimit = 2 * 1024 * 1024;
    const quint64 m_Size;
    Canceled m_Canceled;
    std::mutex m_ReadMutex;
    std::mutex m_Mutex;
    std::condition_variable m_Changed;
    bool m_Stop = false;
    bool m_Started = false;
    bool m_Pending = false;
    bool m_Finished = false;
    quint64 m_Ticket = 0;
    quint64 m_Offset = 0;
    quint64 m_Position = 0;
    std::deque<QByteArray> m_Buffers;
    size_t m_Buffered = 0;
    int m_FrontOffset = 0;
    std::exception_ptr m_Error;
    std::thread m_Worker;
};
