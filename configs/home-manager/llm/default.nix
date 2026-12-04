{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  cfg = config.localLlm;

  # llama.cpp 0.7.0+ tolerates unanchored JSON Schema `pattern` values that AI
  # clients (opencode, Zed) put in their tool definitions. Pull it from a newer
  # nixpkgs so the rest of the system stays on the pinned one.
  # CUDA 版は unfree (CUDA EULA) を要求するので、この nixpkgs インスタンス
  # だけ allowUnfree を有効にする (システム側の設定は触らない)。
  llamaPkgs = import inputs.nixpkgs-llama {
    system = pkgs.stdenv.hostPlatform.system;
    config.allowUnfree = true;
  };

  # cuda: eGPU (NVIDIA). vulkan: Intel/AMD iGPU or dGPU. cpu: last resort.
  isCuda = cfg.backend == "cuda";

  llama = llamaPkgs.llama-cpp.override (
    if isCuda then
      { cudaSupport = true; }
    else if cfg.backend == "vulkan" then
      { vulkanSupport = true; }
    else
      { }
  );

  # eGPU の NVIDIA が使えるホストでは NVIDIA の Vulkan ICD だけを見せ、
  # Intel iGPU とのレイヤー分割を防ぐ。未接続のホスト/状態では何もしない
  # (従来どおり iGPU → CPU のフォールバック)。
  llamaServer = pkgs.writeShellApplication {
    name = "llama-server-gpu";
    runtimeInputs = [ llama ];
    text = ''
      if [ -e /run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json ] && [ -e /dev/nvidia0 ]; then
        export VK_ICD_FILENAMES=/run/opengl-driver/share/vulkan/icd.d/nvidia_icd.json
      fi
      exec llama-server "$@"
    '';
  };

  # サービス用ラッパー。CUDA は eGPU の抜き差しに追従し、Vulkan/CPU は
  # そのまま起動する。llm-serve (手動起動) は llama-server-gpu を直接使う。
  llamaService = pkgs.writeShellApplication {
    name = "llama-server-service";
    runtimeInputs = [
      llamaServer
      pkgs.coreutils
    ];
    text =
      if isCuda then
        ''
          # eGPU の抜き差しに追従する。挿さっていない間はモデルをロードしない。
          while :; do
            if [ ! -e /dev/nvidia0 ]; then
              echo "eGPU not attached; waiting for /dev/nvidia0" >&2
              sleep 5
              continue
            fi
            llama-server-gpu "$@" || echo "llama-server exited ($?); restarting in 10s" >&2
            sleep 10
          done
        ''
      else
        ''
          # Vulkan/CPU は eGPU を待たずにそのまま起動する (再起動は systemd 任せ)。
          exec llama-server-gpu "$@"
        '';
  };

  modelDir = "${config.home.homeDirectory}/models/gguf";
  # 8GB VRAM (RTX 3070 Ti) では 8B Q4 が上限。iGPU ホストは 4B に落とす。
  modelFile = if isCuda then "Qwen3-8B-Q4_K_M.gguf" else "Qwen3-4B-Instruct-2507-Q4_K_M.gguf";
  defaultModel = "${modelDir}/${modelFile}";
  defaultRepo = if isCuda then "Qwen/Qwen3-8B-GGUF" else "unsloth/Qwen3-4B-Instruct-2507-GGUF";

  # クライアント (opencode / Zed / gptel) から見える名前は固定しておく。
  alias = "local";

  # Qwen3-8B は既定で思考モード。エージェント用途では無効化する
  # (`--chat-template-kwargs enable_thinking` は 0.7.0 で非推奨)。

  # KV キャッシュの量子化は CUDA のみ。iGPU (Vulkan/i915) では不安定なので付けない。
  # 8GB VRAM で 32k ctx を収めるため manaslu は q4_0 を使う。
  kvFlags = lib.optionals (isCuda && cfg.kvCacheType != null) [
    "--cache-type-k"
    cfg.kvCacheType
    "--cache-type-v"
    cfg.kvCacheType
  ];

  # CUDA 時のみ使う追加フラグ。
  cudaFlags =
    kvFlags
    ++ lib.optionals isCuda [
      "--reasoning"
      "off"
    ];

  # opencode の compaction は既定が keep 15k / buffer 16k 以上で、8k の窓では
  # 即発動してしまう。窓の大きさに比例した値にしてテンプレートへ埋め込む。
  keepTokens = if cfg.contextSize >= 16384 then 6000 else cfg.contextSize / 4;
  bufferTokens = cfg.contextSize / 5;
  outputTokens = if cfg.contextSize >= 16384 then 4096 else cfg.contextSize / 4;

  # Shared with the systemd unit and the llm-serve wrapper.
  serverArgs = [
    "--host"
    "127.0.0.1"
    "--port"
    "8080"
    "--n-gpu-layers"
    "99"
    "--flash-attn"
    "on"
    "--batch-size"
    "512"
    # iGPU (i915) は ubatch 512 + flash-attn で GPU ハングするため 128 に落とす。
    "--ubatch-size"
    (if isCuda then "512" else "128")
    "--ctx-size"
    (toString cfg.contextSize)
    "--threads"
    "4"
    # One slot keeps the KV cache at 1x ctx instead of 4x (~2GB saved).
    "--parallel"
    "1"
    "--jinja"
    "--alias"
    alias
  ]
  ++ cudaFlags;

  llm-pull = pkgs.writeShellApplication {
    name = "llm-pull";
    runtimeInputs = [ pkgs.curl ];
    text = ''
      repo="''${1:-${defaultRepo}}"
      file="''${2:-${modelFile}}"
      dest="${modelDir}/$file"

      mkdir -p "${modelDir}"
      if [ -f "$dest" ]; then
        echo "already exists: $dest"
        exit 0
      fi

      echo "downloading $repo/$file -> $dest"
      # 大きいファイルは回線が切れることがあるので .part に落としてレジュームする
      curl -fL --retry 5 --retry-all-errors -C - -o "$dest.part" \
        "https://huggingface.co/$repo/resolve/main/$file?download=true"
      mv "$dest.part" "$dest"
    '';
  };

  llm-serve = pkgs.writeShellApplication {
    name = "llm-serve";
    runtimeInputs = [ llamaServer ];
    text = ''
      model="''${1:-${defaultModel}}"
      if [ ! -f "$model" ]; then
        echo "model not found: $model" >&2
        echo "run 'llm-pull' first" >&2
        exit 1
      fi

      extraArgs=()
      ${lib.concatMapStringsSep "\n" (arg: "extraArgs+=(${lib.escapeShellArg arg})") cudaFlags}

      exec llama-server-gpu -m "$model" \
        --host "''${LLM_HOST:-127.0.0.1}" \
        --port "''${LLM_PORT:-8080}" \
        --n-gpu-layers "''${LLM_GPU_LAYERS:-99}" \
        --flash-attn "''${LLM_FLASH_ATTN:-on}" \
        --batch-size "''${LLM_BATCH:-512}" \
        --ubatch-size "''${LLM_UBATCH:-${if isCuda then "512" else "128"}}" \
        --ctx-size "''${LLM_CTX:-${toString cfg.contextSize}}" \
        --threads "''${LLM_THREADS:-4}" \
        --parallel "''${LLM_PARALLEL:-1}" \
        --jinja \
        "''${extraArgs[@]}" \
        --alias "''${LLM_ALIAS:-${alias}}"
    '';
  };

  llm-status = pkgs.writeShellApplication {
    name = "llm-status";
    runtimeInputs = [
      pkgs.curl
      pkgs.jq
    ];
    text = ''
      if ! curl -sf http://127.0.0.1:8080/health >/dev/null; then
        echo "llama-server is not responding on 127.0.0.1:8080"
        echo "start it with: systemctl --user start llama-server"
        exit 1
      fi

      echo "served models:"
      curl -s http://127.0.0.1:8080/v1/models | jq -r '.data[].id' | sed 's/^/  /'

      echo "benchmark:"
      curl -s http://127.0.0.1:8080/v1/chat/completions \
        -H 'Content-Type: application/json' \
        -d '{
          "messages": [{ "role": "user", "content": "Reply with one short sentence." }],
          "max_tokens": 32,
          "stream": false
        }' |
        jq -r 'if .timings then "  \(.timings.predicted_per_second | floor) tok/s (\(.timings.predicted_n) tokens)" else "  no timings in response" end'
    '';
  };
in
{
  options.localLlm.backend = lib.mkOption {
    type = lib.types.enum [
      "cuda"
      "vulkan"
      "cpu"
    ];
    default = "vulkan";
    description = ''
      llama.cpp backend. "cuda" is for hosts with an NVIDIA GPU (eGPU),
      "vulkan" for Intel/AMD GPUs, "cpu" for a pure CPU fallback.
    '';
  };

  options.localLlm.contextSize = lib.mkOption {
    type = lib.types.ints.positive;
    default = 8192;
    description = ''
      llama.cpp context size in tokens. opencode / Zed の context limit も
      この値に合わせて生成される。
    '';
  };

  options.localLlm.kvCacheType = lib.mkOption {
    type = lib.types.nullOr (
      lib.types.enum [
        "q8_0"
        "q4_0"
      ]
    );
    default = null;
    description = ''
      KV cache quantization (CUDA only). 8GB VRAM で 32k ctx を使うなら q4_0。
    '';
  };

  config = {
    home.packages = [
      llama
      llamaServer
      pkgs.vulkan-tools
      llm-pull
      llm-serve
      llm-status
    ];

    home.sessionVariables = {
      # Keep GGUF files outside the nix store (not GC managed on purpose).
      LLAMA_CACHE = modelDir;
      # Zed reads an API key even for OpenAI-compatible endpoints that ignore it.
      LLAMA_CPP_API_KEY = "sk-local";
    };

    # CUDA は eGPU が挿さっている間だけ動かす。Vulkan/CPU は常時起動。
    systemd.user.services.llama-server = {
      Unit = {
        Description = "llama.cpp server (${cfg.backend}${lib.optionalString isCuda ", eGPU only"})";
        After = [ "network.target" ];
        StartLimitBurst = 3;
        StartLimitIntervalSec = 60;
      };
      Service = {
        ExecStart = lib.escapeShellArgs (
          [ "${llamaService}/bin/llama-server-service" ]
          ++ [
            "-m"
            defaultModel
          ]
          ++ serverArgs
        );
        Environment = [ "LLAMA_CACHE=${modelDir}" ];
        Restart = "on-failure";
        RestartSec = 10;
      };
      Install.WantedBy = [ "default.target" ];
    };

    # opencode: custom OpenAI-compatible provider (v2 `providers` key).
    # context 長はサーバ側と一致させる必要があるので、テンプレートの
    # @CONTEXT@ / @KEEP@ / @BUFFER@ / @OUTPUT@ を実値に置換する。
    home.file.".config/opencode/opencode.jsonc".text =
      lib.replaceStrings
        [
          "@CONTEXT@"
          "@KEEP@"
          "@BUFFER@"
          "@OUTPUT@"
        ]
        (map toString [
          cfg.contextSize
          keepTokens
          bufferTokens
          outputTokens
        ])
        (builtins.readFile ./opencode.jsonc);

    # Zed rewrites settings.json from its UI, so point at the repo working copy
    # instead of a read-only nix store path. Edits show up as git diffs.
    home.file.".config/zed/settings.json" = {
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/ghq/github.com/Shun2439/nix-dotfiles/configs/home-manager/llm/zed-settings.json";
      force = true;
    };
  };
}
