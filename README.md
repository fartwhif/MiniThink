# MiniThink

A self-hosted llama.cpp inference server for a single quantized model, deployed as one container with a WireGuard tunnel to the VPS.

Serves `Qwen3.8-27B-UD-Q3_K_XL.gguf` (CUDA, all GPUs) on port 52342 behind an nginx reverse proxy with Let's Encrypt.

## Layout

| Path | Purpose |
|------|---------|
| `Dockerfile` | llama.cpp CUDA image + the model server |
| `models/` | The GGUF model (mounted read-only) |
| `wireguard/wg0.conf.template` | WG tunnel config to the VPS |
| `entrypoint.sh` | `wg-quick up wg0`, then exec the server |
| `docker-compose.yml` | GPU reservation, ports, volumes |

## License

MIT — see [LICENSE](LICENSE).