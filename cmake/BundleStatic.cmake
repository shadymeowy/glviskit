# Merge static archives into one: cmake -DMODE=AR|LIBTOOL|MSVC -DAR=<ar> -DOUT=<out> -P BundleStatic.cmake -- <archives>
cmake_minimum_required(VERSION 3.15)

set(BUNDLE_LIBS "")
set(BUNDLE_COLLECT FALSE)
math(EXPR BUNDLE_LAST_ARG "${CMAKE_ARGC} - 1")
foreach(i RANGE ${BUNDLE_LAST_ARG})
    if(BUNDLE_COLLECT)
        list(APPEND BUNDLE_LIBS "${CMAKE_ARGV${i}}")
    elseif(CMAKE_ARGV${i} STREQUAL "--")
        set(BUNDLE_COLLECT TRUE)
    endif()
endforeach()

if(NOT BUNDLE_LIBS)
    message(FATAL_ERROR "BundleStatic: no input archives given")
endif()

file(REMOVE "${OUT}")

if(MODE STREQUAL "MSVC")
    execute_process(COMMAND "${AR}" /NOLOGO "/OUT:${OUT}" ${BUNDLE_LIBS}
        RESULT_VARIABLE BUNDLE_RESULT)
elseif(MODE STREQUAL "LIBTOOL")
    execute_process(COMMAND libtool -static -no_warning_for_no_symbols -o "${OUT}" ${BUNDLE_LIBS}
        RESULT_VARIABLE BUNDLE_RESULT)
else()
    # GNU ar and llvm-ar merge archives through an MRI script
    set(BUNDLE_SCRIPT "create ${OUT}\n")
    foreach(lib IN LISTS BUNDLE_LIBS)
        string(APPEND BUNDLE_SCRIPT "addlib ${lib}\n")
    endforeach()
    string(APPEND BUNDLE_SCRIPT "save\nend\n")
    file(WRITE "${OUT}.mri" "${BUNDLE_SCRIPT}")
    execute_process(COMMAND "${AR}" -M INPUT_FILE "${OUT}.mri"
        RESULT_VARIABLE BUNDLE_RESULT)
    file(REMOVE "${OUT}.mri")
endif()

if(NOT BUNDLE_RESULT EQUAL 0 OR NOT EXISTS "${OUT}")
    message(FATAL_ERROR "BundleStatic: failed to produce ${OUT} (${BUNDLE_RESULT})")
endif()
