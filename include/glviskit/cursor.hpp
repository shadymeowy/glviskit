#pragma once

#include <cstddef>

namespace glviskit {

// marks a position in a RenderList, two of them delimit a replaceable range
// plain value, not tied to the list it was taken from
struct Cursor {
    struct Position {
        size_t vertex = 0;
        size_t index = 0;

        auto operator==(const Position &) const -> bool = default;
    };

    Position line;
    Position point;
    Position circle;
    Position mesh;
    Position symbol;

    auto operator==(const Cursor &) const -> bool = default;
};

}  // namespace glviskit
