# VibeThinker Open WebUI Local

Run the exact local setup:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/ahmedelami/vibethinker-openwebui-local/main/run.sh)
```

This starts `mlx-community/VibeThinker-3B-8bit` through `mlx-lm==0.31.3` on `127.0.0.1:8081` and `open-webui==0.9.6` on `127.0.0.1:3000`.

The first run downloads everything needed:

- `uv`, if it is not already installed
- the pinned `mlx-lm` and `open-webui` Python packages
- the VibeThinker MLX model weights from Hugging Face
- Open WebUI's local embedding/RAG assets

After that, the same command reuses the local caches and running services when possible.
