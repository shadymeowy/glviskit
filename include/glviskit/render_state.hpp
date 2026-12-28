#pragma once

#include <cstddef>
#include <stdexcept>

#include "cursor.hpp"
#include "gl/gl.hpp"
#include "gl/instance.hpp"
#include "primitive/circle.hpp"
#include "primitive/line.hpp"
#include "primitive/mesh.hpp"
#include "primitive/point.hpp"
#include "primitive/symbol.hpp"

namespace glviskit {

// index that draws nothing, see GL primitive restart
inline constexpr GLuint restart_index = 0xFFFFFFFF;

// holds the private rendering state
class RenderState {
   public:
    RenderState()
        : line_buffer_{vbo_inst},
          point_buffer_{vbo_inst},
          circle_buffer_{vbo_inst},
          mesh_buffer_{vbo_inst},
          symbol_buffer_{vbo_inst} {}

   private:
    // instance transform buffer
    InstanceBuffer vbo_inst;

    // buffers to render
    line::Buffer line_buffer_;
    point::Buffer point_buffer_;
    circle::Buffer circle_buffer_;
    mesh::Buffer mesh_buffer_;
    symbol::Buffer symbol_buffer_;

    // allow skipping rendering
    bool enabled_ = true;

    // current replace scope, zero if not replacing
    size_t scope_ = 0;
    size_t scope_count_ = 0;

    // call f with each primitive buffer and its position in a cursor
    template <typename F>
    void ForEachBuffer(F f) {
        f(line_buffer_, &Cursor::line);
        f(point_buffer_, &Cursor::point);
        f(circle_buffer_, &Cursor::circle);
        f(mesh_buffer_, &Cursor::mesh);
        f(symbol_buffer_, &Cursor::symbol);
    }

    auto GetCursor() -> Cursor {
        Cursor cursor;
        ForEachBuffer([&](auto &buffer, auto position) {
            cursor.*position = {.vertex = buffer.VBO().Head(),
                                .index = buffer.EBO().Head()};
        });
        return cursor;
    }

    void BeginReplace(const Cursor &begin, const Cursor &end) {
        CheckNotReplacing();

        // check everything first, so a bad range does not open the scope
        ForEachBuffer([&](auto &buffer, auto position) {
            CheckRange(buffer, begin.*position, end.*position);
        });

        ForEachBuffer([&](auto &buffer, auto position) {
            buffer.VBO().BeginReplace((begin.*position).vertex,
                                      (end.*position).vertex);
            buffer.EBO().BeginReplace((begin.*position).index,
                                      (end.*position).index);
        });
        scope_ = ++scope_count_;
    }

    void EndReplace() {
        if (scope_ == 0) {
            throw std::logic_error("Not replacing");
        }

        ForEachBuffer([](auto &buffer, auto) {
            // draw nothing for the unused part of the range
            buffer.EBO().FillReplace(restart_index);
            buffer.EBO().EndReplace();
            buffer.VBO().EndReplace();
        });
        scope_ = 0;
    }

    void CheckNotReplacing() const {
        if (scope_ != 0) {
            throw std::logic_error("Not allowed while replacing");
        }
    }

    // paths and meshes refer to vertices they added before, so they can only
    // draw in the scope they were created in
    void CheckScope(size_t scope) const {
        if (scope != scope_) {
            throw std::logic_error(
                "Paths and meshes cannot cross a replace scope");
        }
    }

    template <typename Buffer>
    static void CheckRange(Buffer &buffer, const Cursor::Position &begin,
                           const Cursor::Position &end) {
        auto &vbo = buffer.VBO();
        auto &ebo = buffer.EBO();

        if (begin.vertex > end.vertex || begin.index > end.index ||
            end.vertex > vbo.Size() || end.index > ebo.Size()) {
            throw std::out_of_range("Cursors are not a valid range");
        }

        // otherwise restoring could keep indices but drop their vertices
        const bool saved =
            end.vertex <= vbo.RestorePoint() && end.index <= ebo.RestorePoint();
        const bool unsaved = begin.vertex >= vbo.RestorePoint() &&
                             begin.index >= ebo.RestorePoint();
        if (!saved && !unsaved) {
            throw std::out_of_range("Cursors cross the save point");
        }
    }

    // upload the shared instance buffer, must be called before rendering
    void SyncInstances() {
        if (vbo_inst.Sync()) {
            // VAOs of every primitive refer to the old buffer object
            ForEachBuffer([](auto &buffer, auto) { buffer.InvalidateVAOs(); });
        }
    }

    void Save() {
        CheckNotReplacing();
        ForEachBuffer([](auto &buffer, auto) { buffer.Save(); });
    }

    void Restore() {
        CheckNotReplacing();
        ForEachBuffer([](auto &buffer, auto) { buffer.Restore(); });
    }

    void Clear() {
        CheckNotReplacing();
        ForEachBuffer([](auto &buffer, auto) { buffer.Clear(); });
    }

    void SaveInstances() { vbo_inst.Save(); }
    void RestoreInstances() { vbo_inst.Restore(); }
    void ClearInstances() { vbo_inst.Clear(); }

    friend class WindowRenderer;
    friend class RenderList;
    friend class Path;
    friend class Mesh;
};

}  // namespace glviskit