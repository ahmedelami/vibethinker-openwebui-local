# VibeThinker Open WebUI Local

Run the exact local setup:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/ahmedelami/vibethinker-openwebui-local/main/run.sh)
```

This starts `mlx-community/VibeThinker-3B-8bit` through `mlx-lm==0.31.3` on `127.0.0.1:8081` and `open-webui==0.9.6` on `127.0.0.1:3000`.

The default reasoning-oriented model settings are:

- `MAX_TOKENS=8192`
- `TEMPERATURE=0.1`
- `TOP_P=0.95`

These defaults were chosen after hard reasoning checks, including generated Python solutions for LeetCode-style hard problems. `TEMPERATURE=0.1` / `TOP_P=0.95` scored best in that coding pass, while `MAX_TOKENS=8192` prevents longer reasoning prompts from truncating before the final answer. The previous deterministic `TEMPERATURE=0.0` / `TOP_P=1.0` setup was still strong for exact-answer prompts, but was less reliable on the harder code-generation set.

The first run downloads everything needed:

- `uv`, if it is not already installed
- the pinned `mlx-lm` and `open-webui` Python packages
- the VibeThinker MLX model weights from Hugging Face
- Open WebUI's local embedding/RAG assets

After that, the same command reuses the local caches and running services when possible.
