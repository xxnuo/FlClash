cmake_minimum_required(VERSION 3.22.1)
project(lzc_bridge_jni LANGUAGES C)

add_library(lzc_bridge_jni SHARED lzc_bridge_jni.c)
target_link_libraries(lzc_bridge_jni PRIVATE dl log)
target_link_options(lzc_bridge_jni PRIVATE "-Wl,-z,max-page-size=16384")
