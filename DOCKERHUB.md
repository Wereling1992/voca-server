# voca-server

Extremely fast English text to speech, powered by [sultson/voca](https://github.com/sultson/voca) (a Rust rewrite of [n4ze3m/tiny-voca](https://github.com/n4ze3m/tiny-voca)). It speaks the OpenAI speech API, so any tool that already talks to OpenAI can point here instead.

- **Data source:** the model runs locally from inside this image; no cloud service, no external calls
- **Runs as:** a standalone Docker container on CPU only, no GPU or model download step

Source, issues, and documentation: [github.com/Wereling1992/voca-server](https://github.com/Wereling1992/voca-server)

## Features

- **OpenAI-compatible API:** `POST /v1/audio/speech`, so existing OpenAI clients work unchanged.
- **CPU only:** no GPU required.
- **Extremely fast:** Rust with a tiny model.
- **No setup data:** the model is baked into the image (about 19 MB), so no volume is needed.
- **Two voices:** `F2` (female) and `M2` (male), with OpenAI-style aliases (`alloy`, `nova`, `echo`, `onyx`, …).
- **Tunable delivery:** speaking speed, pitch shift, and pitch range set how fast and how expressive the voice sounds.
- **Fully offline:** after the image is pulled it runs on your local network.
- **Optional API key:** set a shared secret to require authentication.
- **Open CORS:** browser-based clients can call it directly.

## Installation

1. Make sure Docker is installed and running.
2. Start the container:

   ```bash
   docker run -d \
     --name voca-server \
     -p 3420:3420 \
     -e API_KEY=MySuperSafeKey \
     -e REQUIRE_API_KEY=1 \
     --restart unless-stopped \
     wereling1992/voca-server:latest
   ```

3. Confirm it is alive: `curl http://localhost:3420/health`
4. Point any OpenAI-compatible client at `http://<your-host>:3420/v1/audio/speech`.
5. If you set an API key, send it as `Authorization: Bearer <key>` or `x-api-key: <key>`.
6. To stop or remove it: `docker stop voca-server && docker rm voca-server`.

The model is baked into the image (~19 MB), so there is no volume to mount.

### Docker Compose

`docker-compose.yml` in the repository is a ready-to-use example:

```yaml
services:
  voca-server:
    image: wereling1992/voca-server:latest
    container_name: voca-server
    ports:
      - "3420:3420"
    environment:
      - HOST=0.0.0.0
      - PORT=3420
      - API_KEY=MySuperSafeKey
      - REQUIRE_API_KEY=1
      - DEFAULT_VOICE=F2
      - RUST_LOG=voca_server=info
    restart: unless-stopped
```

Run it with `docker compose up -d`.

## Configuration

All settings are environment variables.

| Variable          | Default         | Description                                                        |
|-------------------|-----------------|--------------------------------------------------------------------|
| `HOST`            | `0.0.0.0`       | Listen address                                                     |
| `PORT`            | `3420`          | Listen port                                                        |
| `API_KEY`         | (empty)         | Shared secret. Empty or `changeme` counts as unset.               |
| `REQUIRE_API_KEY` | follows API_KEY | Set `1` to enforce auth. Defaults to on only when a key is set.   |
| `DEFAULT_VOICE`   | `F2`            | Voice used when a request omits `voice`                            |
| `VOCA_HOME`       | `/models`       | Folder holding the model files (image sets this)                  |
| `MODELS_DIR`      | `/models`       | Fallback for `VOCA_HOME`                                           |
| `RUST_LOG`        | `voca_server=info,tower_http=info` | Log filter                                        |

If neither `VOCA_HOME` nor `MODELS_DIR` is set, the server falls back to `/models`, then to `~/.local/share/voca`, and exits if the model cannot be found.

## API

### `POST /v1/audio/speech`

| Field             | Default | Description                                              |
|-------------------|---------|----------------------------------------------------------|
| `input`           | –       | Text to speak (required, non-empty)                      |
| `voice`           | `F2`    | `F2` (female) or `M2` (male), plus OpenAI aliases         |
| `speed`           | `1.0`   | Speaking rate, clamped to 0.25 – 4.0                     |
| `pitch`           | `0`     | Pitch shift in semitones, clamped to ±12 (an extension)  |
| `pitch_range`     | `1.0`   | Pitch variance multiplier, clamped to 0 – 3              |
| `seed`            | `0`     | Noise seed for repeatable output                         |
| `response_format` | `wav`   | `wav` or `pcm` (`pcm_s16le` also accepted)               |

Auth (when `REQUIRE_API_KEY=1`): send `Authorization: Bearer <key>` or `x-api-key: <key>`.

### Voices and Aliases

| Voice             | Aliases accepted                                       |
|-------------------|--------------------------------------------------------|
| `F2` (female)     | `FEMALE`, `ALLOY`, `NOVA`, `SHIMMER`                   |
| `M2` (male)       | `MALE`, `ECHO`, `ONYX`, `FABLE`                        |

Voice names are case-insensitive. An unknown name is passed to the model, which rejects it.

### Other Endpoints

| Endpoint         | Description                                              |
|------------------|----------------------------------------------------------|
| `GET /health`    | Health check; returns status, model, voices, sample rate |
| `GET /v1/models` | Lists the single model (`tiny-voca`)                     |

### Example Request

```bash
curl -X POST http://localhost:3420/v1/audio/speech \
  -H "Content-Type: application/json" \
  -H "x-api-key: MySuperSafeKey" \
  -d '{
    "input": "Hello! This is voca running in Rust.",
    "voice": "F2",
    "speed": 1.0,
    "response_format": "wav"
  }' \
  --output out.wav
```

## Automation Example

Daily morning announcement over Home Assistant's TTS (example alias; adjust the entity and text to your setup):

```yaml
alias: Morning announcement (voca-server)
trigger:
  - platform: time
    at: "08:00:00"
action:
  - service: tts.speak
    target:
      entity_id: tts.voca_server
    data:
      message: "Good morning, it is now eight o'clock."
```

## Tags

Images are published on Docker Hub:

| Tag      | Notes                                        |
|----------|----------------------------------------------|
| `latest` | Most recent release                          |
| `0.1.2`  | Current release                              |
| `0.1.1`  | Previous release                             |

## Troubleshooting

- **Nothing on `/health`:** confirm the port mapping (`-p 3420:3420`) and that the container is running with `docker logs voca-server`.
- **`401 Invalid or missing API key`:** you set `REQUIRE_API_KEY=1`; send the key via `Authorization: Bearer <key>` or `x-api-key: <key>`.
- **`400 input is empty`:** `input` must be a non-empty string after trimming.
- **`400 response_format must be wav or pcm`:** only `wav`, `pcm`, and `pcm_s16le` are accepted.
- **`400 pitch must be a finite number`:** `pitch` may not be `NaN` or infinite; finite values are clamped to ±12 semitones.
- **Wrong voice:** unknown voice names are passed to the model, which rejects them; use a known voice or alias.
- **Model not found on startup:** the image bakes the model in; if you run the binary yourself, point `VOCA_HOME` at the folder holding `tiny-voca.safetensors` and `phonemizer/`.

## Building from Source

Local builds need the upstream `tiny-voca` crate cloned next to this folder, because it is a path dependency:

```bash
git clone --depth 1 https://github.com/sultson/voca.git ../voca
cargo build --release
cargo test
```

The Dockerfile builds a static musl binary with the upstream pinned via the `VOCA_GIT_SHA` build arg:

```bash
docker build -t voca-server .
docker build -t voca-server --build-arg VOCA_GIT_SHA=<sha> .
```

## License

Apache-2.0. See [LICENSE](https://github.com/Wereling1992/voca-server/blob/main/LICENSE) and [NOTICE](https://github.com/Wereling1992/voca-server/blob/main/NOTICE).

## Credits

- [sultson/voca](https://github.com/sultson/voca) – Rust rewrite
- [n4ze3m/tiny-voca](https://github.com/n4ze3m/tiny-voca) – original

Full documentation: [github.com/Wereling1992/voca-server](https://github.com/Wereling1992/voca-server)
