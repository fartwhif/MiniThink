FROM nvidia/cuda:13.3.0-devel-ubuntu24.04 AS build

RUN apt-get update && apt-get install -y git cmake build-essential libcurl4-openssl-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /src
RUN git clone https://github.com/spiritbuun/buun-llama-cpp.git . \
    && git checkout c7f114d34d23b4dbca3281378089ab94bd33f053

# Register CUDA stubs so the linker can resolve libcuda.so.1 at build time.
# (The runtime container has the real driver library; these are just build stubs.)
RUN echo "/usr/local/cuda/lib64/stubs" > /etc/ld.so.conf.d/cuda-stubs.conf && ldconfig

# CMAKE_CUDA_ARCHITECTURES=86 pins Ampere (RTX 3050, compute capability 8.6)
# explicitly rather than relying on autodetect.
RUN cmake -B build \
    -DGGML_CUDA=ON \
    -DCMAKE_CUDA_ARCHITECTURES=86 \
    -DLLAMA_BUILD_TESTS=OFF \
    -DCMAKE_BUILD_TYPE=Release \
    && cmake --build build --config Release -j$(nproc)

FROM nvidia/cuda:13.3.0-runtime-ubuntu24.04
RUN apt-get update && apt-get install -y libgomp1 wireguard iproute2 && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY --from=build /src/build/bin/ ./
COPY wireguard/wg0.conf.template /etc/wireguard/wg0.conf.template
COPY entrypoint.sh /app/entrypoint.sh
RUN chmod +x /app/entrypoint.sh

EXPOSE 52342

ENTRYPOINT ["/app/entrypoint.sh"]

# Qwen3.8-27B hybrid-attention (16/64 full-attn layers) — sized for
# 15GB RAM + 6GB RTX 3050: Q3_K_XL weights + ~2.4GB linear state,
# VBR KV cache, 24k context.
CMD [ \
    "-m",                  "/models/Qwen3.8-27B-UD-Q3_K_XL.gguf", \
    "--no-mmproj", \
    "--ctx-size",          "24576", \
    "--n-gpu-layers",      "18", \
    "--parallel",          "1", \
    "--cache-type",        "vbr", \
    "--cache-ram",         "4096", \
    "--n-gpu-layers",      "22", \
    "--cache-prompt", \
    "--batch-size",        "1024", \
    "--ubatch-size",       "512", \
    "--flash-attn",        "on", \
    "--temp",              "1.0", \
    "--top-p",             "0.95", \
    "--top-k",             "20", \
    "--min-p",             "0", \
    "--repeat-penalty",    "1.0", \
    "--reasoning-preserve", \
    "--reasoning-budget",  "8192", \
    "--reasoning-budget-message", "Time's up, time to finalize the answer based on the reasoning so far.", \
    "--chat-template-kwargs", "{\"preserve_thinking\":true,\"reasoning_effort\":\"medium\"}", \
    "--jinja", \
    "--host",              "0.0.0.0", \
    "--port",              "52342", \
    "--no-warmup" \
]
