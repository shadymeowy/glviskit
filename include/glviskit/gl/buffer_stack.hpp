#pragma once

#include <algorithm>
#include <cstddef>
#include <initializer_list>
#include <iterator>
#include <map>
#include <stdexcept>
#include <utility>
#include <vector>

#include "../gl/gl.hpp"
#include "buffer_object.hpp"

namespace glviskit {

template <typename T, GLenum TYPE = GL_ARRAY_BUFFER>
class BufferStack {
   public:
    explicit BufferStack(size_t capacity = 4) : buffer{capacity} {}

    // add an element at the head, which is the end unless replacing
    void Append(const T &element) {
        if (!replacing) {
            elements.push_back(element);
            return;
        }

        if (head == replace_end) {
            throw std::length_error("Replacement does not fit in the range");
        }
        elements[head++] = element;
    }

    // add several elements at once, all or none, much cheaper than one by one
    void Append(std::initializer_list<T> batch) {
        if (!replacing) {
            elements.insert(elements.end(), batch);
            return;
        }

        if (batch.size() > replace_end - head) {
            throw std::length_error("Replacement does not fit in the range");
        }
        std::copy(batch.begin(), batch.end(), elements.begin() + head);
        head += batch.size();
    }

    // redirect the head to overwrite the elements in [begin, end)
    void BeginReplace(size_t begin, size_t end) {
        replacing = true;
        head = begin;
        replace_begin = begin;
        replace_end = end;
    }

    // overwrite the rest of the range being replaced
    void FillReplace(const T &element) {
        std::fill(elements.begin() + head, elements.begin() + replace_end,
                  element);
        head = replace_end;
    }

    void EndReplace() {
        replacing = false;
        MarkDirty(replace_begin, head);
    }

    auto Sync() -> bool {
        // check is there anything to sync
        if (size == elements.size() && dirty.empty()) {
            return false;
        }

        // check if we need to reallocate
        bool reallocated = false;
        if (elements.size() > buffer.Size()) {
            // double the capacity until it fits
            size_t new_capacity = buffer.Size();
            while (elements.size() > new_capacity) {
                new_capacity *= 2;
            }

            // create new buffer object with new capacity
            // and get old buffer object for data copy
            auto old_buffer =
                std::exchange(buffer, BufferObject<T, TYPE>(new_capacity));

            // copy old data
            glBindBuffer(GL_COPY_READ_BUFFER, old_buffer.Get());
            glBindBuffer(GL_COPY_WRITE_BUFFER, buffer.Get());
            glCopyBufferSubData(GL_COPY_READ_BUFFER, GL_COPY_WRITE_BUFFER, 0, 0,
                                size * sizeof(T));
            glBindBuffer(GL_COPY_READ_BUFFER, 0);
            glBindBuffer(GL_COPY_WRITE_BUFFER, 0);

            reallocated = true;
        }

        buffer.Bind();

        // upload replaced elements, the ones past size are uploaded below
        for (const auto &[begin, end] : dirty) {
            Upload(begin, (std::min)(end, size));
        }
        dirty.clear();

        // upload new elements
        Upload(size, elements.size());

        buffer.Unbind();

        size = elements.size();
        return reallocated;
    }

    void Save() { restore_point = elements.size(); }

    void Restore() {
        elements.resize(restore_point);

        size = (std::min)(size, restore_point);
    }

    void Clear() {
        elements.clear();
        dirty.clear();
        size = 0;
        // the saved elements are gone too
        restore_point = 0;
    }

    [[nodiscard]] auto Get() const -> GLuint { return buffer.Get(); }
    void Bind() { buffer.Bind(); }
    void Unbind() { buffer.Unbind(); }

    [[nodiscard]] auto Capacity() const -> size_t { return buffer.Size(); }
    [[nodiscard]] auto Size() const -> size_t { return elements.size(); }
    [[nodiscard]] auto RestorePoint() const -> size_t { return restore_point; }

    // position of the next appended element
    [[nodiscard]] auto Head() const -> size_t {
        return replacing ? head : elements.size();
    }

   private:
    size_t size{};
    size_t restore_point{};
    std::vector<T> elements;

    // range being replaced
    bool replacing = false;
    size_t head{};
    size_t replace_begin{};
    size_t replace_end{};

    // replaced but not yet uploaded ranges, disjoint and keyed by their begin
    std::map<size_t, size_t> dirty;

    BufferObject<T, TYPE> buffer;

    void MarkDirty(size_t begin, size_t end) {
        if (begin == end) {
            return;
        }

        // merge with all ranges it overlaps or touches
        auto it = dirty.upper_bound(begin);
        if (it != dirty.begin() && std::prev(it)->second >= begin) {
            --it;
        }
        while (it != dirty.end() && it->first <= end) {
            begin = (std::min)(begin, it->first);
            end = (std::max)(end, it->second);
            it = dirty.erase(it);
        }
        dirty.emplace(begin, end);
    }

    // copy elements in [begin, end) to the bound buffer
    void Upload(size_t begin, size_t end) {
        if (begin >= end) {
            return;
        }

#if defined(__EMSCRIPTEN__)
        // slower emscripten compatible but slower
        // orphan the buffer if we are writing the whole buffer
        if (size == 0) {
            glBufferData(TYPE, buffer.Size() * sizeof(T), nullptr,
                         GL_STREAM_DRAW);
        }

        glBufferSubData(TYPE, begin * sizeof(T), (end - begin) * sizeof(T),
                        elements.data() + begin);

#else
        // fast but not emscripten compatible
        GLbitfield flags = GL_MAP_WRITE_BIT;
        // invalidate if we are writing the whole buffer
        if (size == 0) {
            flags |= GL_MAP_INVALIDATE_BUFFER_BIT;
        } else {
            flags |= GL_MAP_INVALIDATE_RANGE_BIT;
        }
        void *ptr = glMapBufferRange(TYPE, begin * sizeof(T),
                                     (end - begin) * sizeof(T), flags);
        std::copy(elements.data() + begin, elements.data() + end,
                  static_cast<T *>(ptr));
        glUnmapBuffer(TYPE);
#endif
    }
};

}  // namespace glviskit