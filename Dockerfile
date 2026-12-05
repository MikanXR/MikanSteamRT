# A Linux release build host: Valve's steamrt4 SDK image, the build environment of Steam
# Linux Runtime 4.0, plus what the consuming project's provision.sh adds over it. A release
# binary links against this image's C library and C++ runtime, which are the floor a Steam
# title runs on. run.sh builds this file for a workstation and a release workflow builds
# the same file through run.sh, so the two cannot drift. The steamrt_build argument is the
# one place the SDK's build is pinned, for every project that builds through this folder.
ARG steamrt_build=4.0.20260805.254769
FROM registry.gitlab.steamos.cloud/steamrt/steamrt4/sdk:${steamrt_build}

COPY provision.sh /tmp/steamrt-provision.sh
RUN sh /tmp/steamrt-provision.sh && rm /tmp/steamrt-provision.sh
