FROM rust:1.100.0-bookworm@sha256:75d26c23c24cc6ea1cdabf0714a6bff8fd7bf3248716043fd7ae86dac7f41b94 AS source

RUN apt-get update && apt-get install -y --no-install-recommends \
    clang mold git pkg-config cmake libicu-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build

# Keep this source revision and the runtime image below on the same upstream release.
RUN git init . \
    && git remote add origin https://github.com/Osso/wow-ui-sim.git \
    && git fetch --depth=1 origin 3b19d7fe71fe4da0a4b93786d3fcf4e4daca40e1 \
    && git checkout --detach FETCH_HEAD \
    && rm -rf .git

RUN cargo fetch --locked

# v0.1.42 re-anchors StartMoving frames to the reserved screen root, which rect
# queries reject as an unknown widget; GetLeft/GetTop then return nil until reload.
COPY moving-geometry.patch /build/
RUN git apply /build/moving-geometry.patch

# The upstream native CPU flags can emit AMD-only SSE4a instructions on CI.
ENV RUSTFLAGS="-C target-cpu=x86-64 -C link-arg=-fuse-ld=mold -C link-arg=-Wl,--thread-count=4"

FROM source AS test-builder
RUN cargo build --release --bin wow-sim --no-default-features --features client-retail --locked \
    && strip /build/target/release/wow-sim

# Preserve the published Blizzard UI, fonts, entrypoint, and runtime libraries.
FROM ghcr.io/osso/wow-ui-sim:0.1.42@sha256:36a597806d418a663efbe0e8b88c981eeea0e5dc04b59ff125363ce8d02a4f6e AS runtime-assets

FROM runtime-assets AS test
COPY --from=test-builder /build/target/release/wow-sim /app/wow-sim
LABEL local.wow-ui-sim.target-cpu="x86-64"

FROM source AS preview-builder
RUN apt-get update && apt-get install -y --no-install-recommends libudev-dev \
    && rm -rf /var/lib/apt/lists/*
ENV CARGO_BUILD_JOBS=2
RUN cargo build --release --bin wow-sim --no-default-features --features gui,client-retail --locked \
    && strip /build/target/release/wow-sim

# Reuse the compiled dependencies when adjusting the preview-only renderer.
FROM preview-builder AS preview-color-builder
COPY preview-color.patch preview-text-alignment.patch /build/
RUN git apply /build/preview-color.patch /build/preview-text-alignment.patch \
    && cargo test --release --lib preview_text_top_inset --no-default-features --features gui,client-retail --locked \
    && cargo build --release --bin wow-sim --no-default-features --features gui,client-retail --locked \
    && strip /build/target/release/wow-sim

FROM debian:bookworm-slim@sha256:3783cc01769c7b2b1b83a5c5ad96c815348e28ed7da68e2e3687004faa906251 AS preview
RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates fonts-dejavu-core libicu72 libvulkan1 mesa-vulkan-drivers libudev1 \
    libxkbcommon0 libx11-6 libx11-xcb1 libxcb1 libwayland-client0 libwayland-cursor0 libwayland-egl1 \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY --from=preview-color-builder /build/target/release/wow-sim /app/wow-sim
COPY --from=source /build/data/ /app/data/
COPY --from=runtime-assets /app/Interface/ /app/Interface/
COPY --from=runtime-assets /root/.cache/wow-ui-sim/blizzard-ui/ /opt/wow-ui-sim/blizzard-ui/
COPY --chmod=755 preview_entrypoint.sh /app/preview-entrypoint.sh
ENV WOW_SIM_NO_SAVED_VARS=1 \
    WOW_SIM_SOFTWARE_RENDER=1 \
    VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.x86_64.json \
    XDG_CACHE_HOME=/tmp/wow-ui-sim-cache \
    XDG_RUNTIME_DIR=/tmp/wow-ui-sim-runtime \
    HOME=/tmp
LABEL local.wow-ui-sim.target-cpu="x86-64" \
    local.wow-ui-sim.preview-color="srgb-runtime-visibility-boost" \
    local.wow-ui-sim.preview-text="top-fontstring-inset-2"
ENTRYPOINT ["/app/preview-entrypoint.sh"]
CMD ["--help"]
