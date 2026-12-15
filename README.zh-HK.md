# voca-server

極快嘅英文文字轉語音（Text to Speech），由 [sultson/voca](https://github.com/sultson/voca) 驅動（即 [n4ze3m/tiny-voca](https://github.com/n4ze3m/tiny-voca) 嘅 Rust 重寫版）。佢講嘅係 OpenAI 語音 API，所以任何本來接 OpenAI 嘅工具，改個位就接得。

[![Docker Pulls](https://img.shields.io/docker/pulls/wereling1992/voca-server)](https://hub.docker.com/r/wereling1992/voca-server)
[![License](https://img.shields.io/github/license/Wereling1992/voca-server.svg)](LICENSE)

- **資料來源：** 模型喺呢個 image 入面本機運行，冇雲端服務、冇對外連線
- **運行方式：** 獨立 Docker container，只用 CPU，唔使 GPU，亦冇下載模型步驟

English documentation: [README.md](README.md).

## 功能

- **OpenAI 相容 API：** `POST /v1/audio/speech`，現有 OpenAI 客戶端唔使改都用得。
- **純 CPU：** 唔使 GPU。
- **極快：** Rust 加細模型。
- **唔使準備資料：** 模型已經打包入 image（約 19 MB），唔使掛載 volume。
- **兩把聲音：** `F2`（女聲）同 `M2`（男聲），另有 OpenAI 風格別名（`alloy`、`nova`、`echo`、`onyx` 等）。
- **可調語調：** 語速、音高偏移同音高變化幅度，決定聲音有幾快、有幾有起伏。
- **完全離線：** image pull 咗返嚟之後就喺你本機網絡運行。
- **可選 API key：** 設一個共用密鑰就要求認證。
- **CORS 全開：** 瀏覽器端客戶端可以直接呼叫。

## 安裝

### Docker（推薦）

1. 確認已經裝好 Docker 並正在運行。
2. 啟動 container：

   ```bash
   docker run -d \
     --name voca-server \
     -p 3420:3420 \
     -e API_KEY=MySuperSafeKey \
     -e REQUIRE_API_KEY=1 \
     --restart unless-stopped \
     wereling1992/voca-server:latest
   ```

3. 確認有反應：`curl http://localhost:3420/health`
4. 將任何 OpenAI 相容客戶端指向 `http://<你的主機>:3420/v1/audio/speech`。
5. 如果有設 API key，用 `Authorization: Bearer <key>` 或 `x-api-key: <key>` 傳。
6. 想停用或移除：`docker stop voca-server && docker rm voca-server`。

模型已經打包入 image（約 19 MB），所以冇 volume 要掛載。

### Docker Compose

repo 入面嘅 `docker-compose.yml` 係即用範例：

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

用 `docker compose up -d` 跑起佢。

## 設定

所有設定都係環境變數。

| 變數              | 預設值          | 說明                                                              |
|-------------------|-----------------|------------------------------------------------------------------|
| `HOST`            | `0.0.0.0`       | 監聽地址                                                          |
| `PORT`            | `3420`          | 監聽埠                                                            |
| `API_KEY`         | （空）           | 共用密鑰。空值或 `changeme` 都當作冇設。                        |
| `REQUIRE_API_KEY` | 跟隨 API_KEY    | 設 `1` 強制認證。預設只有設咗 key 先至開啟。                     |
| `DEFAULT_VOICE`   | `F2`            | 請求冇帶 `voice` 時用嘅聲音                                      |
| `VOCA_HOME`       | `/models`       | 存放模型檔案嘅資料夾（image 已設）                              |
| `MODELS_DIR`      | `/models`       | `VOCA_HOME` 嘅後備                                                |
| `RUST_LOG`        | `voca_server=info,tower_http=info` | 日誌過濾條件                                     |

如果 `VOCA_HOME` 同 `MODELS_DIR` 都冇設，伺服器會先試 `/models`，再試 `~/.local/share/voca`，搵唔到模型就結束。

## API

### `POST /v1/audio/speech`

| 欄位              | 預設值  | 說明                                                |
|-------------------|---------|------------------------------------------------------|
| `input`           | –       | 要讀嘅文字（必要，唔可以空白）                        |
| `voice`           | `F2`    | `F2`（女聲）或 `M2`（男聲），另有 OpenAI 別名          |
| `speed`           | `1.0`   | 語速，會夾到 0.25 – 4.0                               |
| `pitch`           | `0`     | 音高偏移（半音），會夾到 ±12（此為擴充欄位）           |
| `pitch_range`     | `1.0`   | 音高變化倍數，會夾到 0 – 3                            |
| `seed`            | `0`     | 雜訊種子，可令輸出可重現                              |
| `response_format` | `wav`   | `wav` 或 `pcm`（亦接受 `pcm_s16le`）                   |

認證（當 `REQUIRE_API_KEY=1`）：傳 `Authorization: Bearer <key>` 或 `x-api-key: <key>`。

### 聲音同別名

| 聲音          | 接受嘅別名                                             |
|---------------|--------------------------------------------------------|
| `F2`（女聲）  | `FEMALE`、`ALLOY`、`NOVA`、`SHIMMER`                    |
| `M2`（男聲）  | `MALE`、`ECHO`、`ONYX`、`FABLE`                         |

聲音名唔分大小寫。未知嘅名會傳去模型，由模型拒絕。

### 其他端點

| 端點             | 說明                                                      |
|------------------|------------------------------------------------------------|
| `GET /health`    | 健康檢查；回傳狀態、模型、聲音、取樣率                     |
| `GET /v1/models` | 列出唯一嘅模型（`tiny-voca`）                              |

### 請求範例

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

## 自動化範例

每日早上用 Home Assistant TTS 播早晨訊息（別名係示例；entity 同文字請按你嘅設定改）：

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
      message: "早晨，而家係八點鐘。"
```

## 故障排除

- **`/health` 冇反應：** 確認埠對映（`-p 3420:3420`）同 container 有冇運行，用 `docker logs voca-server` 睇。
- **`401 Invalid or missing API key`：** 你設咗 `REQUIRE_API_KEY=1`；用 `Authorization: Bearer <key>` 或 `x-api-key: <key>` 傳 key。
- **`400 input is empty`：** `input` 去空白後必須係非空字串。
- **`400 response_format must be wav or pcm`：** 只接受 `wav`、`pcm` 同 `pcm_s16le`。
- **`400 pitch must be a finite number`：** `pitch` 唔可以係 `NaN` 或無限大；有限值會夾到 ±12 半音。
- **聲音唔啱：** 未知嘅聲音名會傳去模型由模型拒絕；請用已知聲音或別名。
- **啟動話搵唔到模型：** image 已經內含模型；若果你係自己跑 binary，請將 `VOCA_HOME` 指向放有 `tiny-voca.safetensors` 同 `phonemizer/` 嘅資料夾。

## 由原始碼建置

本機建置需要將上游 `tiny-voca` crate clone 喺呢個資料夾隔籬，因為佢係 path 依賴：

```bash
git clone --depth 1 https://github.com/sultson/voca.git ../voca
cargo build --release
cargo test
```

Dockerfile 會用 `VOCA_GIT_SHA` build arg 鎖定上游版本，編譯出靜態 musl binary：

```bash
docker build -t voca-server .
docker build -t voca-server --build-arg VOCA_GIT_SHA=<sha> .
```

## 授權

Apache-2.0。見 [LICENSE](LICENSE) 同 [NOTICE](NOTICE)。

## 鳴謝

- [sultson/voca](https://github.com/sultson/voca) – Rust 重寫
- [n4ze3m/tiny-voca](https://github.com/n4ze3m/tiny-voca) – 原版
