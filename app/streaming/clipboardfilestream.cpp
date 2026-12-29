#include "clipboardfilestream.h"
#include <algorithm>
#include <chrono>
#include <limits>
#include <stdexcept>

ClipboardFileStream::ClipboardFileStream(quint64 size, LoaderFactory factory, Canceled canceled)
    : m_Size(size), m_Canceled(std::move(canceled)),
      m_Worker([this, factory] { run(factory); })
{
}

ClipboardFileStream::~ClipboardFileStream()
{
    {
        std::lock_guard<std::mutex> lock(m_Mutex);
        m_Stop = true;
    }
    m_Changed.notify_all();
    m_Worker.join();
}

bool ClipboardFileStream::canceledLocked(quint64 ticket) const
{
    return m_Stop || m_Ticket != ticket || (m_Canceled && m_Canceled());
}

void ClipboardFileStream::reset()
{
    std::lock_guard<std::mutex> reader(m_ReadMutex);
    std::lock_guard<std::mutex> lock(m_Mutex);
    ++m_Ticket;
    m_Started = false;
    m_Pending = false;
    m_Buffers.clear();
    m_Buffered = 0;
    m_FrontOffset = 0;
    m_Error = nullptr;
    m_Changed.notify_all();
}

void ClipboardFileStream::run(LoaderFactory factory)
{
    try {
        // Construct and destroy QNetworkAccessManager on this worker only.
        Loader loader = factory();
        std::unique_lock<std::mutex> lock(m_Mutex);
        while (!m_Stop) {
            m_Changed.wait(lock, [this] { return m_Stop || m_Pending; });
            if (m_Stop) { break; }
            const quint64 ticket = m_Ticket;
            const quint64 offset = m_Offset;
            m_Pending = false;
            lock.unlock();
            std::exception_ptr error;
            try {
                const auto canceled = [this, ticket] {
                    std::lock_guard<std::mutex> guard(m_Mutex);
                    return canceledLocked(ticket);
                };
                quint64 received = offset;
                loader(offset, [this, ticket, &received](const QByteArray& bytes) {
                    if (bytes.isEmpty()) { return; }
                    if (static_cast<size_t>(bytes.size()) > BufferLimit ||
                            static_cast<quint64>(bytes.size()) > m_Size - received) {
                        throw std::runtime_error("Oversized file response");
                    }
                    std::unique_lock<std::mutex> guard(m_Mutex);
                    while (m_Buffered + static_cast<size_t>(bytes.size()) > BufferLimit && !canceledLocked(ticket)) {
                        m_Changed.wait_for(guard, std::chrono::milliseconds(100));
                    }
                    if (canceledLocked(ticket)) { throw std::runtime_error("File transfer canceled"); }
                    m_Buffers.push_back(bytes);
                    m_Buffered += static_cast<size_t>(bytes.size());
                    received += static_cast<quint64>(bytes.size());
                    m_Changed.notify_all();
                }, canceled);
                if (received != m_Size) { throw std::runtime_error("Truncated file response"); }
            } catch (...) { error = std::current_exception(); }
            lock.lock();
            if (ticket == m_Ticket) {
                m_Error = error;
                m_Finished = true;
                m_Changed.notify_all();
            }
        }
    } catch (...) {
        std::lock_guard<std::mutex> lock(m_Mutex);
        m_Error = std::current_exception();
        m_Stop = true;
        m_Changed.notify_all();
    }
}

QByteArray ClipboardFileStream::read(quint64 offset, quint32 length)
{
    std::lock_guard<std::mutex> reader(m_ReadMutex);
    if (offset > m_Size || length > m_Size - offset || length > static_cast<quint32>((std::numeric_limits<int>::max)())) {
        throw std::invalid_argument("Invalid file read range");
    }
    std::unique_lock<std::mutex> lock(m_Mutex);
    if (!m_Started || offset != m_Position) {
        m_Started = true;
        m_Pending = true;
        m_Finished = false;
        m_Offset = m_Position = offset;
        ++m_Ticket;
        m_Buffers.clear();
        m_Buffered = 0;
        m_FrontOffset = 0;
        m_Error = nullptr;
        m_Changed.notify_all();
    }
    QByteArray result;
    result.reserve(static_cast<int>(length));
    while (static_cast<quint32>(result.size()) < length || (m_Position == m_Size && !m_Finished)) {
        if (m_Error) { std::rethrow_exception(m_Error); }
        if (canceledLocked(m_Ticket)) { throw std::runtime_error("File transfer canceled"); }
        if (m_Buffers.empty()) {
            if (m_Finished) { throw std::runtime_error("Truncated file response"); }
            m_Changed.wait_for(lock, std::chrono::milliseconds(100));
            continue;
        }
        const auto &front = m_Buffers.front();
        const int count = std::min(static_cast<int>(length) - static_cast<int>(result.size()), static_cast<int>(front.size()) - m_FrontOffset);
        result.append(front.constData() + m_FrontOffset, count);
        m_Position += static_cast<quint64>(count);
        m_FrontOffset += count;
        m_Buffered -= static_cast<size_t>(count);
        if (m_FrontOffset == front.size()) { m_Buffers.pop_front(); m_FrontOffset = 0; }
        m_Changed.notify_all();
    }
    if (m_Error) { std::rethrow_exception(m_Error); }
    if (canceledLocked(m_Ticket)) { throw std::runtime_error("File transfer canceled"); }
    return result;
}
