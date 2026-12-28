cmake_minimum_required(VERSION 3.16)
project(xembedsniproxy VERSION ${WORKSPACE_VERSION})
set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(ECM REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH})
include(KDEInstallDirs)
include(KDECMakeSettings)
include(KDECompilerSettings NO_POLICY_SCOPE)
include(FeatureSummary)
include(ECMQtDeclareLoggingCategory)
include(ECMConfiguredInstall)

find_package(Qt6 REQUIRED COMPONENTS Core Gui DBus)
find_package(KF6 REQUIRED COMPONENTS CoreAddons Crash DBusAddons WindowSystem)
find_package(X11 REQUIRED COMPONENTS Xext Xi Xtst)
find_package(XCB REQUIRED COMPONENTS SHAPE)

configure_file(config-workspace.h.cmake config-workspace.h)
include_directories(${CMAKE_CURRENT_BINARY_DIR})

# Home Manager owns startup. Skip Plasma's autostart file and systemd unit.
add_subdirectory(xembed-sni-proxy EXCLUDE_FROM_ALL)
target_link_libraries(xembedsniproxy XCB::SHAPE)
set_property(TARGET xembedsniproxy PROPERTY EXCLUDE_FROM_ALL FALSE)
install(TARGETS xembedsniproxy RUNTIME DESTINATION bin)
