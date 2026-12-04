FROM ubuntu:26.04 AS build
ENV DEBIAN_FRONTEND=noninteractive
RUN sed -i 's/^Types: deb$/Types: deb deb-src/' /etc/apt/sources.list.d/ubuntu.sources && \
    apt-get update && apt-get -y --no-install-recommends build-dep kate && \
    apt-get install -y --no-install-recommends ninja-build ca-certificates curl patchelf
WORKDIR /src
RUN curl -fsSL https://codeload.github.com/KDE/kate/tar.gz/refs/tags/v25.12.3 -o /tmp/kate.tar.gz && \
    echo 'b7bff62d64e9a9e18e9c8d805a778c5a1860d921ad07c23c97cbeccdc89a5046  /tmp/kate.tar.gz' | sha256sum -c - && \
    tar -xzf /tmp/kate.tar.gz --strip-components=1
COPY kate-nested-git.patch kate-preview-tabs.patch kate-git-preview.patch /tmp/
RUN patch -p1 < /tmp/kate-nested-git.patch && patch -p1 < /tmp/kate-preview-tabs.patch && patch -p1 < /tmp/kate-git-preview.patch && \
    cmake -S . -B /tmp/build -G Ninja -DBUILD_TESTING=OFF -DENABLE_PCH=ON -DCMAKE_BUILD_TYPE=Release && \
    cmake --build /tmp/build --target kateprojectplugin -j4 && \
    cp /tmp/build/bin/kf6/ktexteditor/kateprojectplugin.so /tmp/kateprojectplugin.so && \
    patchelf --remove-rpath /tmp/kateprojectplugin.so
FROM scratch
COPY --from=build /tmp/kateprojectplugin.so /kateprojectplugin.so
