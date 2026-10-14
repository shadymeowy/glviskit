cmake_minimum_required(VERSION 3.15)

set(BUNDLE_LIBS "")
set(BUNDLE_COLLECT FALSE)
math(EXPR BUNDLE_LAST_ARG "${CMAKE_ARGC} - 1")
foreach(i RANGE ${BUNDLE_LAST_ARG})
    set(arg "${CMAKE_ARGV${i}}")
    if(BUNDLE_COLLECT)
        list(APPEND BUNDLE_LIBS "${arg}")
    elseif(arg STREQUAL "--")
        set(BUNDLE_COLLECT TRUE)
    endif()
endforeach()

if(NOT BUNDLE_LIBS)
    message(FATAL_ERROR "BundleStatic: no input archives given")
endif()

foreach(lib IN LISTS BUNDLE_LIBS)
    if(NOT EXISTS "${lib}")
        message(FATAL_ERROR "BundleStatic: missing input archive ${lib}")
    endif()
endforeach()

get_filename_component(BUNDLE_OUT_DIR "${OUT}" DIRECTORY)
file(MAKE_DIRECTORY "${BUNDLE_OUT_DIR}")
file(REMOVE "${OUT}")

function(bundle_with_mri)
    set(BUNDLE_SCRIPT "${OUT}.mri")
    set(BUNDLE_SCRIPT_TEXT "create ${OUT}\n")
    foreach(lib IN LISTS BUNDLE_LIBS)
        string(APPEND BUNDLE_SCRIPT_TEXT "addlib ${lib}\n")
    endforeach()
    string(APPEND BUNDLE_SCRIPT_TEXT "save\nend\n")
    file(WRITE "${BUNDLE_SCRIPT}" "${BUNDLE_SCRIPT_TEXT}")
    execute_process(
        COMMAND "${AR}" -M
        INPUT_FILE "${BUNDLE_SCRIPT}"
        RESULT_VARIABLE result
        ERROR_VARIABLE error
    )
    file(REMOVE "${BUNDLE_SCRIPT}")
    set(BUNDLE_RESULT "${result}" PARENT_SCOPE)
    set(BUNDLE_ERROR "${error}" PARENT_SCOPE)
endfunction()

if(MODE STREQUAL "MSVC")
    execute_process(
        COMMAND "${AR}" /NOLOGO "/OUT:${OUT}" ${BUNDLE_LIBS}
        RESULT_VARIABLE BUNDLE_RESULT
    )
else()
    # GNU ar, llvm-ar and zig ar take MRI scripts; Apple's ar does not
    bundle_with_mri()

    if(NOT BUNDLE_RESULT EQUAL 0)
        if(NOT LIBTOOL OR LIBTOOL STREQUAL "LIBTOOL-NOTFOUND")
            message(FATAL_ERROR
                "BundleStatic: ${AR} could not merge the archives and no libtool "
                "was found.\n${BUNDLE_ERROR}")
        endif()
        file(REMOVE "${OUT}")
        execute_process(
            COMMAND "${LIBTOOL}" -static -o "${OUT}" ${BUNDLE_LIBS}
            RESULT_VARIABLE BUNDLE_RESULT
        )
    endif()
endif()

if(NOT BUNDLE_RESULT EQUAL 0)
    message(FATAL_ERROR "BundleStatic: archiver failed with ${BUNDLE_RESULT}")
endif()

if(NOT EXISTS "${OUT}")
    message(FATAL_ERROR "BundleStatic: ${OUT} was not produced")
endif()
