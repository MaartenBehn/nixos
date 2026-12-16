{
  flake.modules.nixos.server = { pkgs, ... }:

  let
    root = "/mnt/Data/media/videos";
    buildersFile = "/run/nix/active_builders";

    # Runs on the remote builder. stdin = source video, stdout = resulting MP4.
    # EVERYTHING else (status, progress, errors) goes to stderr, which the ssh
    # tunnel carries back to the local `media-build` process line by line.
    remoteWorkerScript = #fish
    ''
      set -g SELF (status --current-filename)
      set -g TAB (printf '\t')
      set -g work ""
      set -g script_path ""
      set -g in_shell 0
      set -g mon_pid ""

      if set -q MEDIA_HOST
        set -g host $MEDIA_HOST
      else
        set -g host (uname -n)
      end
      if set -q MEDIA_T_START
        set -g t_start $MEDIA_T_START
      else
        set -g t_start (date +%s)
      end

      function now
        date +%s
      end

      function log
        echo "[$host +"(math -s0 (now) - $t_start)"s] $argv" >&2
      end

      function have
        command -v $argv[1] >/dev/null 2>&1
      end

      function stop_monitor
        if test -n "$mon_pid"
          kill "$mon_pid" 2>/dev/null
          wait "$mon_pid" 2>/dev/null
          set -g mon_pid ""
        end
      end

      function cleanup_remote
        stop_monitor
        if test -n "$work"
          rm -rf "$work" 2>/dev/null
        end
        if test "$in_shell" -eq 1; and test -n "$script_path"
          rm -f "$script_path" 2>/dev/null
        end
      end

      function monitor_growth
        set -l label $argv[1]
        set -l file $argv[2]
        set -l prev 0
        while true
          sleep 2 2>/dev/null
          set -l size (stat -c %s "$file" 2>/dev/null)
          or set size 0
          if test "$size" != "$prev"
            log "$label: "(math -s0 "$size / 1048576")" MiB ("(math -s0 "($size - $prev) / 2 / 1048576")" MiB/s)"
            set prev $size
          end
        end
      end

      function monitor_encode
        set -l prog $argv[1]
        set -l dur_ms $argv[2]
        set -l enc $argv[3]
        set -l t0 $argv[4]
        while true
          sleep 5 2>/dev/null
          if not test -s "$prog"
            continue
          end
          set -l blk (tail -n 30 "$prog" 2>/dev/null)
          set -l us (printf '%s\n' $blk | sed -n 's/^out_time_us=//p' | tail -n1)
          set -l fps (printf '%s\n' $blk | sed -n 's/^fps=//p' | tail -n1)
          set -l speed (printf '%s\n' $blk | sed -n 's/^speed=//p' | tail -n1)
          if not string match -rq '^[0-9]+$' -- "$us"
            continue
          end
          set -l t_ms (math -s0 "$us / 1000")
          if test "$dur_ms" -gt 0; and test "$t_ms" -gt 0
            set -l pct (math -s0 "$t_ms * 100 / $dur_ms")
            if test "$pct" -gt 100
              set pct 100
            end
            set -l el (math -s0 (now) - $t0)
            set -l eta (math -s0 "$el * ($dur_ms - $t_ms) / $t_ms")
            if test "$eta" -lt 0
              set eta 0
            end
            set -l fps_s "?"
            set -l speed_s "?"
            test -n "$fps"; and set fps_s (string trim -- "$fps")
            test -n "$speed"; and set speed_s (string trim -- "$speed")
            set -l eta_hms (printf '%02d:%02d' (math -s0 "$eta / 60") (math -s0 "$eta % 60"))
            log "$enc: $pct% (t="(math -s0 "$t_ms / 1000")"s/"(math -s0 "$dur_ms / 1000")"s fps=$fps_s speed=$speed_s elapsed="{$el}"s eta=$eta_hms)"
          else
            set -l fps_s "?"
            set -l speed_s "?"
            test -n "$fps"; and set fps_s (string trim -- "$fps")
            test -n "$speed"; and set speed_s (string trim -- "$speed")
            log "$enc: t="(math -s0 "$t_ms / 1000")"s fps=$fps_s speed=$speed_s"
          end
        end
      end

      function set_v
        set -l enc $argv[1]
        set -l qual $argv[2]
        set -l pre $argv[3]
        set -g V
        switch $enc
          case nvenc
            set -g V -c:v hevc_nvenc -preset p6 -tune hq -rc vbr -cq "$qual" -b:v 0 \
              -profile:v main10 -pix_fmt p010le \
              -spatial-aq 1 -rc-lookahead 32 \
              -g "$gop"
          case x265
            set -g V -c:v libx265 -crf "$qual" -preset "$pre" -pix_fmt yuv420p10le \
              -g "$gop" \
              -x265-params "log-level=error:keyint=$gop:min-keyint=24:open-gop=0"
        end
      end

      function encode_once
        set -l enc $argv[1]
        set -l qual $argv[2]
        set -l rc 0
        rm -f "$out_file" "$enc_log" "$prog_file"
        set_v "$enc" "$qual" "$preset"
        log "encoding with $enc (q=$qual, preset=$preset, 10-bit)"
        set -l t_enc (now)
        fish $SELF __monitor-encode "$prog_file" "$dur_ms" "$enc" "$t_enc" >/dev/null &
        set -g mon_pid $last_pid
        ffmpeg -nostdin -hide_banner -loglevel error -y \
          -progress "$prog_file" -stats_period 5 \
          -i "$in_file" \
          $map_args \
          $V \
          $color_args \
          -movflags +faststart \
          -f mp4 "$out_file" 2>"$enc_log"
        set rc $status
        stop_monitor
        if test $rc -eq 0
          set -l out_bytes (stat -c %s "$out_file" 2>/dev/null)
          or set out_bytes 0
          log "$enc finished in "(math -s0 (now) - $t_enc)"s, output "(math -s0 "$out_bytes / 1048576")" MiB"
          return 0
        end
        log "ffmpeg ($enc) exited with status $rc after "(math -s0 (now) - $t_enc)"s"
        if test -s "$enc_log"
          log "ffmpeg ($enc) stderr: "(tr '\n' ' ' < "$enc_log")
        end
        return 1
      end

      function send_result
        set -l out_bytes (stat -c %s "$out_file" 2>/dev/null)
        or set out_bytes 0
        log "sending result: $out_bytes bytes ("(math -s0 "$out_bytes / 1048576")" MiB, "(math -s0 "$out_bytes * 100 / $in_bytes")"% of input)"
        cat "$out_file"
        log "done, total "(math -s0 (now) - $t_start)"s"
      end

      function pick
        set -l t $argv[1]
        set -l fb $argv[2]
        printf '%s\n' $info | jq -r --arg t "$t" --arg k "$keep_langs" --argjson fb "$fb" '
          [.streams[] | select(.codec_type == $t)] as $all
          | [$all[] | select((.tags.language // "und") as $l
                             | ($k | split(" ") | index($l)) != null)] as $keep
          | (if ($keep | length) > 0 or ($fb | not) then $keep else $all end)[]
          | "\(.index) \(.codec_name) \(.channels // 2)"'
      end

      function worker_main
        set -l args $argv
        if set -q args[1]; and test "$args[1]" = "--in-shell"
          set -g in_shell 1
          set -e args[1]
        end
        if set -q args[1]
          set -g script_path $args[1]
          set -e args[1]
        end

        set -l wargs
        if set -q MEDIA_ARGS_B64; and test -n "$MEDIA_ARGS_B64"
          set -l decoded (printf '%s' "$MEDIA_ARGS_B64" | base64 -d)
          set wargs (string split $TAB -- "$decoded")
        else
          set wargs $args
        end

        if not set -q MEDIA_ARGS_B64
          set -l joined (string join $TAB $wargs)
          set -gx MEDIA_ARGS_B64 (printf '%s' "$joined" | base64 -w0)
        end

        set -g crf 23
        set -g cq 26
        set -g preset medium
        set -g allow_nvenc 1
        set -g gop 48
        set -g keep_langs "eng ger deu jpn und"
        set -g ext mkv
        if set -q wargs[1]; and test -n "$wargs[1]"
          set -g crf $wargs[1]
        end
        if set -q wargs[2]; and test -n "$wargs[2]"
          set -g cq $wargs[2]
        end
        if set -q wargs[3]; and test -n "$wargs[3]"
          set -g preset $wargs[3]
        end
        if set -q wargs[4]; and test -n "$wargs[4]"
          set -g allow_nvenc $wargs[4]
        end
        if set -q wargs[5]; and test -n "$wargs[5]"
          set -g gop $wargs[5]
        end
        if set -q wargs[6]; and test -n "$wargs[6]"
          set -g keep_langs $wargs[6]
        end
        if set -q wargs[7]; and test -n "$wargs[7]"
          set -g ext $wargs[7]
        end

        set -g workdir /tmp/large
        if set -q MEDIA_WORKDIR_B64; and test -n "$MEDIA_WORKDIR_B64"
          set -l wd (printf '%s' "$MEDIA_WORKDIR_B64" | base64 -d)
          if test -n "$wd"
            set -g workdir $wd
          end
        end
        mkdir -p "$workdir"
        or begin
          log "error: cannot create remote work directory $workdir"
          exit 1
        end
        set -g work (mktemp -d "$workdir/media-stream.XXXXXX")
        or begin
          log "error: failed to create remote work directory in $workdir"
          exit 1
        end
        set -g mon_pid ""

        set -gx PATH /run/current-system/sw/bin /nix/var/nix/profiles/default/bin $PATH
        set -gx LD_LIBRARY_PATH /run/opengl-driver/lib $LD_LIBRARY_PATH

        trap cleanup_remote EXIT
        trap 'exit 143' INT TERM HUP

        set -gx XDG_CACHE_HOME "$work/cache"
        mkdir -p "$XDG_CACHE_HOME"

        set -l missing 0
        for tool in ffmpeg ffprobe jq
          if not have $tool
            set missing 1
          end
        end
        if test $missing -ne 0
          if test $in_shell -eq 1
            log "error: ffmpeg, ffprobe, and jq still missing inside nix shell"
            exit 1
          end
          if not have nix
            log "error: missing ffmpeg/ffprobe/jq and nix on remote builder"
            exit 1
          end
          if not test -n "$script_path"
            log "error: missing worker script path for nix shell re-exec"
            exit 1
          end
          if not test -r "$script_path"
            log "error: missing worker script path for nix shell re-exec"
            exit 1
          end
          log "tools missing, entering nix shell for ffmpeg/ffprobe/jq (first run may download)"
          if test -n "$work"
            rm -rf "$work" 2>/dev/null
          end
          trap - EXIT
          trap - INT
          trap - TERM
          trap - HUP
          exec nix --extra-experimental-features "nix-command flakes" shell \
            nixpkgs#fish nixpkgs#ffmpeg nixpkgs#jq \
            -c fish "$script_path" --in-shell "$script_path"
        end

        set -g have_nvenc 0
        if test "$allow_nvenc" -ne 0; and test -e /dev/nvidiactl
          set -g have_nvenc 1
        end

        log "worker up: pid=$fish_pid cpus="(nproc)" load="(cut -d' ' -f1-3 /proc/loadavg)" in_shell=$in_shell"
        log "ffmpeg: "(ffmpeg -version 2>/dev/null | sed -n 1p)
        log "settings: crf=$crf cq=$cq preset=$preset gop=$gop ext=$ext nvenc_allowed=$allow_nvenc nvenc_present=$have_nvenc"
        if have nvidia-smi
          log "gpu: "(nvidia-smi --query-gpu=name,utilization.gpu,memory.used,memory.total --format=csv,noheader 2>/dev/null | paste -sd ';' - | string collect)
        end

        set -g in_file "$work/input.$ext"
        set -g out_file "$work/output.mp4"
        set -g enc_log "$work/ffmpeg.log"
        set -g prog_file "$work/progress"

        log "waiting for input stream..."
        set -g t_recv (now)
        set -gx MEDIA_HOST $host
        set -gx MEDIA_T_START $t_start
        fish $SELF __monitor-growth receiving "$in_file" >/dev/null &
        set -g mon_pid $last_pid
        cat > "$in_file"
        set -l cat_rc $status
        stop_monitor
        if test $cat_rc -ne 0
          log "error: failed to receive input stream"
          exit 1
        end
        if not test -s "$in_file"
          log "error: received empty input stream"
          exit 1
        end
        set -g in_bytes (stat -c %s "$in_file")
        log "received "(math -s0 "$in_bytes / 1048576")" MiB in "(math -s0 (now) - $t_recv)"s"
        echo "__MEDIA_UPLOAD_DONE__" >&2

        set -g info (ffprobe -v error \
          -show_entries format=duration:stream=index,codec_type,codec_name,width,height,channels,color_primaries,color_transfer,color_space:stream_tags=language \
          -of json "$in_file" 2>"$enc_log")
        if test $status -ne 0
          log "error: ffprobe failed on streamed input: "(cat "$enc_log")
          exit 1
        end

        set -g dur_ms (printf '%s\n' $info | jq -r '((.format.duration // "0") | tonumber * 1000 | floor)')
        or begin
          log "error: failed to parse duration"
          exit 1
        end

        set -l cinfo (printf '%s\n' $info | jq -r '
          [.streams[] | select(.codec_type=="video")][0]
          | [(.color_primaries // ""), (.color_transfer // ""), (.color_space // "")]
          | @tsv')
        set -l cp (string split $TAB -- "$cinfo")
        set -l c_prim ""
        set -l c_trc ""
        set -l c_space ""
        if set -q cp[1]
          set c_prim $cp[1]
        end
        if set -q cp[2]
          set c_trc $cp[2]
        end
        if set -q cp[3]
          set c_space (string trim -- $cp[3])
        end

        set -g color_args
        if test -n "$c_prim"; and test "$c_prim" != unknown
          set -g -a color_args -color_primaries "$c_prim"
        end
        if test -n "$c_trc"; and test "$c_trc" != unknown
          set -g -a color_args -color_trc "$c_trc"
        end
        if test -n "$c_space"; and test "$c_space" != unknown
          set -g -a color_args -colorspace "$c_space"
        end

        set -g map_args -map 0:v:0

        set -g n 0
        for line in (pick audio true)
          set -l f (string split -n ' ' -- "$line")
          set -l idx ""
          set -l codec ""
          set -l ch 2
          if set -q f[1]
            set idx $f[1]
          end
          if set -q f[2]
            set codec $f[2]
          end
          if set -q f[3]
            set ch $f[3]
          end
          test -n "$idx"; or continue
          set -g -a map_args -map "0:$idx"
          switch $codec
            case dts truehd flac 'pcm_*'
              set -l abitrate 256
              if test "$ch" -gt 2
                set abitrate (math -s0 "$ch * 96")
              end
              set -g -a map_args "-c:a:$n" aac "-b:a:$n" "$abitrate"k "-ac:a:$n" "$ch"
              log "audio #$idx: $codec ({$ch}ch) -> aac {$abitrate}k ({$ch}ch)"
            case '*'
              set -g -a map_args "-c:a:$n" copy
              log "audio #$idx: $codec -> copy"
          end
          set -g n (math -s0 "$n + 1")
        end

        set -g n 0
        for line in (pick subtitle false)
          set -l f (string split -n ' ' -- "$line")
          set -l idx ""
          set -l codec ""
          if set -q f[1]
            set idx $f[1]
          end
          if set -q f[2]
            set codec $f[2]
          end
          test -n "$idx"; or continue
          switch $codec
            case subrip srt ass ssa mov_text webvtt text
              set -g -a map_args -map "0:$idx" "-c:s:$n" mov_text
              log "subtitle #$idx: $codec -> mov_text"
              set -g n (math -s0 "$n + 1")
            case '*'
              log "subtitle #$idx: $codec dropped (unsupported in mp4)"
          end
        end

        if test "$have_nvenc" -ne 0
          if encode_once nvenc "$cq"
            send_result
            exit 0
          end
          log "nvenc failed; falling back to x265"
        end

        if not encode_once x265 "$crf"
          exit 1
        end
        send_result
      end

      switch "$argv[1]"
        case __monitor-growth
          set -e argv[1]
          monitor_growth $argv
        case __monitor-encode
          set -e argv[1]
          monitor_encode $argv
        case '*'
          worker_main $argv
      end
    '';

    workerB64 = builtins.readFile (
      pkgs.runCommand "media-worker-b64" {
        nativeBuildInputs = [ pkgs.coreutils ];
      } ''
        base64 -w0 ${pkgs.writeText "media-worker.sh" remoteWorkerScript} > "$out"
      ''
    );

    # Terminal dashboard (rich). Reads tab-separated events from a FIFO.
    mediaBuildUi = pkgs.writers.writePython3Bin "media-build-ui" {
      libraries = [ pkgs.python3Packages.rich ];
      flakeIgnore = [ "E" "W" ];
    } (builtins.readFile ./media-build-ui.py);

    mediaBuild = pkgs.writeScriptBin "media-build" #fish
    ''
      #!${pkgs.fish}/bin/fish
      set -g SELF (status --current-filename)
      set -g TAB (printf '\t')
      set -g NL (printf '\n')
      set -gx PATH (string split : "${pkgs.lib.makeBinPath [ pkgs.fish pkgs.ffmpeg pkgs.jq pkgs.coreutils pkgs.findutils pkgs.gawk pkgs.openssh pkgs.procps pkgs.util-linux mediaBuildUi ]}") $PATH

      set -g ROOT "${root}"
      set -g BUILDERS_FILE "${buildersFile}"
      set -g WORKER_B64 '${workerB64}'
      set -g UPLOAD_DONE "__MEDIA_UPLOAD_DONE__"

      set -g RE_RECV 'receiving: ([0-9]+) MiB \(([0-9]+) MiB/s\)'
      set -g RE_GOT 'received [0-9]+ MiB in'
      set -g RE_PROBE 'probe: duration='
      set -g RE_ENCSTART 'encoding with ([a-z0-9]+)'
      set -g RE_ENC '(nvenc|x265): ([0-9]+)% \(t=[0-9]+s/[0-9]+s fps=([^ ]+) speed=([^ ]+) elapsed=[0-9]+s eta=([0-9:]+)\)'
      set -g RE_SEND 'sending result: ([0-9]+) bytes'

      set -g MIN_BPS 8000000
      set -g KEEP_LANGS "eng ger deu jpn und"

      if not set -q UI
        set -g UI 0
      end
      if not set -q EVENTS_FIFO
        set -g EVENTS_FIFO ""
      end
      if not set -q ACTIVE_RUN_DIR
        set -g ACTIVE_RUN_DIR ""
      end
      if not set -q QUEUE_FILE
        set -g QUEUE_FILE ""
      end
      if not set -q LOCK_FILE
        set -g LOCK_FILE ""
      end
      if not set -q RESULTS_DIR
        set -g RESULTS_DIR ""
      end
      if not set -q TRANSFER_LOCK
        set -g TRANSFER_LOCK ""
      end

      set -g STOPPING 0
      set -g CLEANUP_DONE 0
      set -g POOL_PIDS
      set -g UI_PID ""
      set -g UI_LOG ""
      set -g POPPED_REL ""
      set -g RUN_RC 0

      function die
        finish_ui
        echo "error: "(string join ' ' $argv) >&2
        exit 1
      end

      function now
        date +%s
      end

      function emitf
        if test "$UI" -eq 1
          printf '%s\n' (string join $TAB $argv) >&9 2>/dev/null; or true
        end
      end

      function log
        if test "$UI" -eq 1
          set -l m (string join ' ' $argv)
          set m (string replace -a $TAB ' ' -- "$m")
          set m (string replace -a $NL ' ' -- "$m")
          emitf L (string sub -l 3000 -- "$m")
        else
          echo "["(date +%H:%M:%S)"] "(string join ' ' $argv) >&2
        end
      end

      function say
        if test "$UI" -eq 1
          log $argv
        else
          echo (string join ' ' $argv)
        end
      end

      function finish_ui
        if test "$UI" -eq 1
          emitf E
          set -g UI 0
          set -gx UI 0
          if test -n "$UI_PID"
            wait "$UI_PID" 2>/dev/null
            set -g UI_PID ""
          end
        end
      end

      function ev_stage
        set -l a ""
        if set -q argv[2]
          set a $argv[2]
        end
        emitf T $SLOT_ID $argv[1] $a
      end

      function ev_prog
        set -l a ""
        if set -q argv[3]
          set a $argv[3]
        end
        emitf P $SLOT_ID $argv[1] $argv[2] $a
      end

      function kill_descendants
        set -l parent $argv[1]
        set -l sig $argv[2]
        for child in (pgrep -P "$parent" 2>/dev/null)
          kill_descendants "$child" "$sig"
          kill -"$sig" "$child" 2>/dev/null; or true
        end
      end

      function stop_workers
        for p in $POOL_PIDS
          test -n "$p"; or continue
          kill_descendants "$p" TERM
          kill -TERM "$p" 2>/dev/null; or true
        end
        sleep 0.2
        for p in $POOL_PIDS
          test -n "$p"; or continue
          kill_descendants "$p" KILL
          kill -KILL "$p" 2>/dev/null; or true
          wait "$p" 2>/dev/null
        end
        set -g POOL_PIDS
      end

      function cleanup_local_files
        find "$ROOT" -name '.media-build.*' -type f -delete 2>/dev/null; or true
        if test -n "$ACTIVE_RUN_DIR"; and test -d "$ACTIVE_RUN_DIR"
          rm -rf "$ACTIVE_RUN_DIR" 2>/dev/null; or true
        end
      end

      function on_signal
        set -l sig $argv[1]
        set -l code $argv[2]
        set -g STOPPING 1
        trap - EXIT
        trap - INT
        trap - TERM
        trap - HUP
        if test "$CLEANUP_DONE" -eq 0
          set -g CLEANUP_DONE 1
          log "caught $sig - stopping workers and cleaning up..."
          stop_workers 2>/dev/null
          cleanup_local_files
          finish_ui
        end
        exit "$code"
      end

      function on_exit
        set -g STOPPING 1
        if test "$CLEANUP_DONE" -eq 0
          set -g CLEANUP_DONE 1
          stop_workers 2>/dev/null
          cleanup_local_files
          finish_ui
        end
      end

      function savings
        awk -v a="$argv[1]" -v b="$argv[2]" 'BEGIN {
          printf "%.0f MiB -> %.0f MiB (saved %.0f MiB, %.1f%%)",
            a / 1048576, b / 1048576, (a - b) / 1048576, (a > 0 ? (a - b) * 100 / a : 0)
        }'
      end

      function discover
        for p in $argv
          set -l abs (realpath -e -- "$p")
          or die "Missing: $p"
          if not string match -q -- "$ROOT" "$abs"; and not string match -q -- "$ROOT/*" "$abs"
            die "Outside media root: $p"
          end
          find "$abs" -type d '(' -name '.*' -o -name backups ')' -prune -o -type f '(' -iname '*.mkv' -o -iname '*.mp4' -o -iname '*.m4v' -o -iname '*.avi' ')' -print0
        end
      end

      function probe_video
        ffprobe -v error -select_streams v:0 \
          -show_entries stream=codec_name,pix_fmt,color_transfer,avg_frame_rate:format=bit_rate \
          -of json "$argv[1]" 2>/dev/null | jq -r '
            .streams[0] as $s | .format as $f |
            [
              ($s.codec_name // "unknown"),
              (($f.bit_rate // 0) | tonumber | floor),
              ($s.pix_fmt // ""),
              ($s.color_transfer // ""),
              ($s.avg_frame_rate // "24/1")
            ] | @tsv'
      end

      function parse_probe
        set -l raw (probe_video "$argv[1]")
        set -l p (string split $TAB -- "$raw")
        set -g P_C ""
        set -g P_BR 0
        set -g P_PIX ""
        set -g P_XFER ""
        set -g P_FPS "24/1"
        if set -q p[1]
          set -g P_C $p[1]
        end
        if set -q p[2]; and test -n "$p[2]"
          set -g P_BR $p[2]
        end
        if set -q p[3]
          set -g P_PIX $p[3]
        end
        if set -q p[4]
          set -g P_XFER $p[4]
        end
        if set -q p[5]; and test -n "$p[5]"
          set -g P_FPS $p[5]
        end
      end

      function scan
        set -l filelist (mktemp)
        discover $argv > "$filelist"
        or begin
          rm -f "$filelist"
          return 1
        end
        set -l n 0
        while read -z f
          parse_probe "$f"
          set -l rel (realpath --relative-to="$ROOT" "$f")
          set -l size (stat -c %s "$f" 2>/dev/null)
          or set size 0
          awk -v s="$size" -v c="$P_C" -v b="$P_BR" -v f="$rel" 'BEGIN {
            printf "%8.1f MiB | %-6s | %5.1f Mbps | %s\n", s / 1048576, c, b / 1e6, f
          }'
          set n (math -s0 "$n + 1")
        end < "$filelist"
        rm -f "$filelist"
        echo "Found $n files."
      end

      function load_builders
        set -l raw (cat "$BUILDERS_FILE" | string collect)
        set -l entries (string split ';' -- "$raw")
        set -l lines
        for entry in $entries
          set entry (string trim -- "$entry")
          test -n "$entry"; or continue
          set -l fields (string split -n ' ' -- (string replace -a $TAB ' ' -- "$entry"))
          set -l uri ""
          set -l key ""
          set -l n_jobs 1
          set -l n_speed 1
          set -l feats ""
          if set -q fields[1]
            set uri $fields[1]
          end
          if set -q fields[3]
            set key $fields[3]
          end
          if set -q fields[4]; and test -n "$fields[4]"
            set n_jobs $fields[4]
          end
          if set -q fields[5]; and test -n "$fields[5]"
            set n_speed $fields[5]
          end
          if set -q fields[6]
            set feats $fields[6]
          end
          test -n "$uri"; or continue
          set -l host_part (string replace -r '^ssh://' "" -- "$uri")
          set -l hp (string split -m 1 / -- "$host_part")
          set host_part $hp[1]
          set -l target $host_part
          if not string match -q '*@*' -- "$target"
            set target "remote_build@$target"
          end
          if not string match -rq '^[0-9]+$' -- "$n_jobs"; or test "$n_jobs" -lt 1
            set n_jobs 1
          end
          if not string match -rq '^[0-9]+([.][0-9]+)?$' -- "$n_speed"
            set n_speed 1
          end
          set -a lines (printf '%s\t%s\t%s\t%s\t%s' "$n_speed" "$target" "$key" "$n_jobs" "$feats")
        end
        if test (count $lines) -gt 0
          printf '%s\n' $lines | sort -t (printf '\t') -k1,1nr | cut -f2-
        end
      end

      function has_feature
        contains -- "$argv[2]" (string split , -- "$argv[1]")
      end

      function pop_next_job
        set -g POPPED_REL ""
        begin
          flock -x 200
          set -l lines (cat "$QUEUE_FILE")
          if test (count $lines) -gt 0
            set -g POPPED_REL $lines[1]
            set -e lines[1]
            if test (count $lines) -gt 0
              printf '%s\n' $lines > "$QUEUE_FILE.tmp"
            else
              true > "$QUEUE_FILE.tmp"
            end
            mv -f "$QUEUE_FILE.tmp" "$QUEUE_FILE"
          end
        end 200>"$LOCK_FILE"
      end

      function acquire_transfer_lock
        set -l target $argv[1]
        set -l slot $argv[2]
        set -l waited 0
        while test "$STOPPING" -eq 0
          if mkdir "$TRANSFER_LOCK" 2>/dev/null
            set -g HAVE_TRANSFER_LOCK 1
            return 0
          end
          if test "$waited" -eq 0
            log "[$target#$slot] waiting for another worker's upload to finish..."
            ev_stage wait
          end
          set waited (math -s0 "$waited + 1")
          sleep 1
        end
        return 1
      end

      function release_transfer_lock
        if test "$HAVE_TRANSFER_LOCK" -eq 1
          rmdir "$TRANSFER_LOCK" 2>/dev/null; or true
          set -g HAVE_TRANSFER_LOCK 0
        end
      end

      function slot_cleanup
        stop_download_monitor
        release_transfer_lock
        if test -n "$SLOT_TMP"
          rm -f "$SLOT_TMP"
        end
        if test -n "$SLOT_ERR_LOG"
          rm -f "$SLOT_ERR_LOG"
        end
        if test -n "$SLOT_OUT"
          printf '%s\n' "$slot_failed" > "$SLOT_OUT.rc"
        end
      end

      function slot_on_signal
        set -g STOPPING 1
        exit 143
      end

      function monitor_download
        set -l tmp $argv[1]
        set -l total $argv[2]
        set -l sid $argv[3]
        set -l prev 0
        while true
          sleep 1 2>/dev/null
          set -l size (stat -c %s "$tmp" 2>/dev/null)
          or set size 0
          set -l pct 0
          if test "$total" -gt 0
            set pct (math -s0 "$size * 100 / $total")
          end
          if test "$pct" -gt 99
            set pct 99
          end
          set -l rate (math -s0 "($size - $prev) / 1048576")
          emitf P "$sid" download "$pct" "$rate MiB/s"
          set prev $size
        end
      end

      function stop_download_monitor
        if test -n "$DL_MON_PID"
          kill "$DL_MON_PID" 2>/dev/null
          wait "$DL_MON_PID" 2>/dev/null
          set -g DL_MON_PID ""
        end
      end

      function start_download_monitor
        set -l tmp $argv[1]
        set -l total $argv[2]
        set -l sid $SLOT_ID
        stop_download_monitor
        fish "$SELF" __monitor-download "$tmp" "$total" "$sid" >/dev/null &
        set -g DL_MON_PID $last_pid
      end

      function parse_remote_line
        set -l line $argv[1]
        set -l orig $argv[2]
        set -l tmp $argv[3]
        set -l m (string match -r -- $RE_ENC "$line")
        if test (count $m) -gt 0
          ev_prog encode $m[3] "$m[2] $m[4]fps $m[5] eta $m[6]"
          return
        end
        set m (string match -r -- $RE_RECV "$line")
        if test (count $m) -gt 0
          set -l div "$orig"
          if test "$div" -le 0
            set div 1
          end
          set -l pct (math -s0 "$m[2] * 1048576 * 100 / $div")
          if test "$pct" -gt 99
            set pct 99
          end
          ev_prog upload "$pct" "$m[3] MiB/s"
          return
        end
        if string match -rq -- $RE_GOT "$line"
          ev_prog upload 100 ""
          return
        end
        if string match -rq -- $RE_PROBE "$line"
          ev_stage encode "probing"
          return
        end
        set m (string match -r -- $RE_ENCSTART "$line")
        if test (count $m) -gt 0
          ev_stage encode $m[2]
          ev_prog encode 0 $m[2]
          return
        end
        set m (string match -r -- $RE_SEND "$line")
        if test (count $m) -gt 0
          ev_stage download ""
          start_download_monitor "$tmp" $m[2]
        end
      end

      function backup_original
        set -l dest $argv[1]
        set -l bak $argv[2]
        mkdir -p (dirname "$bak")
        if test -e "$bak"
          return 0
        end
        set -l bak_tmp (mktemp -u (dirname "$bak")/.bak.XXXXXX)
        if not ln -- "$dest" "$bak_tmp" 2>/dev/null
          if not cp -p -- "$dest" "$bak_tmp"
            rm -f "$bak_tmp"
            return 1
          end
        end
        mv -f "$bak_tmp" "$bak"
      end

      function stream_remote_encode
        set -l src $argv[1]
        set -l tmp $argv[2]
        set -l err_log $argv[3]
        set -l remote_cmd $argv[4]
        set -l target $argv[5]
        set -l slot $argv[6]
        set -l orig_size $argv[7]
        set -l t_up (now)
        true > "$err_log"

        ssh $SSH_OPTS "$target" "$remote_cmd" < "$src" 2>&1 > "$tmp" | while read -l line
          if test "$STOPPING" -ne 0
            break
          end
          if test "$line" = "$UPLOAD_DONE"
            release_transfer_lock
            ev_prog upload 100 ""
            log "[$target#$slot] upload complete in "(math -s0 (now) - $t_up)"s, transfer slot released"
            continue
          end
          printf '%s\n' "$line" >> "$err_log"
          log "[$target#$slot] $line"
          if test "$UI" -eq 1
            parse_remote_line "$line" "$orig_size" "$tmp"
          end
        end
        set -l ssh_rc $pipestatus[1]

        release_transfer_lock
        stop_download_monitor
        if test "$ssh_rc" -eq 0
          ev_prog download 100 ""
        end
        set -l got_size (stat -c %s "$tmp" 2>/dev/null)
        or set got_size 0
        log "[$target#$slot] ssh exited rc=$ssh_rc, received $got_size bytes"
        return "$ssh_rc"
      end

      function record
        printf '%s\t%s\t%s\t%s\n' "$argv[1]" "$argv[2]" "$argv[3]" "$argv[4]" >> "$SLOT_OUT"
        emitf D "$SLOT_ID" "$argv[1]" "$argv[4]" "$argv[2]" "$argv[3]"
      end

      function discard_tmp
        if test -n "$SLOT_TMP"
          rm -f "$SLOT_TMP"
        end
        set -g SLOT_TMP ""
      end

      function process_slot
        set -l target $argv[1]
        set -l key $argv[2]
        set -l slot $argv[3]
        set -l crf $argv[4]
        set -l cq $argv[5]
        set -l preset $argv[6]
        set -l cpu_only $argv[7]
        set -g SLOT_OUT $argv[8]
        set -l remote_workdir "/tmp/large"
        if set -q argv[9]; and test -n "$argv[9]"
          set remote_workdir $argv[9]
        end
        set -g SLOT_ID "$target#$slot"
        set -g SLOT_TMP ""
        set -g SLOT_ERR_LOG ""
        set -g HAVE_TRANSFER_LOCK 0
        set -g DL_MON_PID ""
        set -g POPPED_REL ""
        set -g slot_failed 0
        set -g SSH_OPTS

        trap slot_cleanup EXIT
        trap slot_on_signal INT TERM HUP

        if test -n "$key"; and test -r "$key"
          set -g -a SSH_OPTS -i "$key"
        else if test -n "$key"
          log "[$target#$slot] warning: SSH key $key is not readable; relying on ssh-agent/config"
        end
        set -g -a SSH_OPTS -T -o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=15 -o ServerAliveCountMax=3

        set -l allow_nvenc 1
        if test "$cpu_only" -ne 0
          set allow_nvenc 0
        end

        true > "$SLOT_OUT"
        emitf W "$SLOT_ID"

        while test "$STOPPING" -eq 0
          pop_next_job
          set -l rel $POPPED_REL
          test -n "$rel"; or break

          set -l src "$ROOT/$rel"
          set -l src_size (stat -c %s "$src" 2>/dev/null)
          or set src_size 0
          emitf S "$SLOT_ID" "$rel" "$src_size"
          if not test -f "$src"
            log "[$target#$slot] missing source: $rel"
            record "$rel" 0 0 failed
            set -g slot_failed 1
            continue
          end

          parse_probe "$src"
          set -l orig_size (stat -c %s "$src" 2>/dev/null)
          or set orig_size 0

          set -l ext (string replace -r '^.*\.' "" -- "$rel")
          test -n "$ext"; or set ext mkv

          set -l gop (awk -v r="$P_FPS" 'BEGIN {
            f = (r ~ /\// && split(r, a, "/") == 2 && a[2] > 0) ? a[1] / a[2] : (r + 0 > 0 ? r + 0 : 24);
            g = int(f * 2 + 0.5);
            print (g < 12 ? 12 : g);
          }')

          set -l dest "$src"
          set -l base (string replace -r '\.[^.]*$' "" -- "$dest")
          set -l final "$base.mp4"
          set -l bak "$ROOT/backups/$rel"
          set -g SLOT_TMP (mktemp (dirname "$dest")/.media-build.XXXXXX)
          set -g SLOT_ERR_LOG (mktemp "$ACTIVE_RUN_DIR/ssh-err.XXXXXX")

          set -l worker_args $crf $cq $preset $allow_nvenc $gop $KEEP_LANGS $ext
          set -l joined (string join $TAB $worker_args)
          set -l args_b64 (printf '%s' "$joined" | base64 -w0)
          set -l workdir_b64 (printf '%s' "$remote_workdir" | base64 -w0)
          set -l fmt "sf=\$(mktemp /tmp/large/media-worker.XXXXXX.sh) && echo '%s' | base64 -d > \"\$sf\" && export MEDIA_ARGS_B64='%s' && export MEDIA_WORKDIR_B64='%s' && if command -v fish >/dev/null 2>&1; then exec fish \"\$sf\" \"\$sf\"; fi; command -v nix >/dev/null 2>&1 || { echo 'error: fish and nix missing on remote builder' >&2; exit 1; }; exec nix --extra-experimental-features 'nix-command flakes' shell nixpkgs#fish -c fish \"\$sf\" \"\$sf\""
          set -l remote_cmd (printf $fmt "$WORKER_B64" "$args_b64" "$workdir_b64")

          acquire_transfer_lock "$target" "$slot"; or break

          ev_stage upload
          log "[$target#$slot] streaming $rel ("(math -s0 "$orig_size / 1048576")" MiB, gop=$gop)"

          if not stream_remote_encode "$src" "$SLOT_TMP" "$SLOT_ERR_LOG" "$remote_cmd" "$target" "$slot" "$orig_size"
            test "$STOPPING" -ne 0; and break
            log "[$target#$slot] FAILED remote encode for $rel"
            if test -s "$SLOT_ERR_LOG"
              log "[$target#$slot] last remote output: "(tail -n 20 "$SLOT_ERR_LOG" | tr '\n' ' ')
            end
            discard_tmp
            record "$rel" "$orig_size" 0 failed
            set -g slot_failed 1
            continue
          end
          rm -f "$SLOT_ERR_LOG"
          set -g SLOT_ERR_LOG ""

          test "$STOPPING" -ne 0; and break

          ev_stage verify ffprobe
          ev_prog verify 10 ffprobe

          if not test -s "$SLOT_TMP"
            log "[$target#$slot] INVALID output for $rel (empty output file)"
            discard_tmp
            record "$rel" "$orig_size" 0 failed
            set -g slot_failed 1
            continue
          end

          set -l probe_err (ffprobe -v error "$SLOT_TMP" 2>&1)
          if test $status -ne 0
            set -l bytes (stat -c %s "$SLOT_TMP" 2>/dev/null)
            or set bytes 0
            log "[$target#$slot] INVALID output for $rel (ffprobe failed: $probe_err, bytes=$bytes)"
            discard_tmp
            record "$rel" "$orig_size" 0 failed
            set -g slot_failed 1
            continue
          end

          ev_prog verify 40 "size check"
          set -l new_size (stat -c %s "$SLOT_TMP" 2>/dev/null)
          or set new_size 0
          if test "$new_size" -ge "$orig_size"
            log "[$target#$slot] SKIP deploy (not smaller): $rel ("(savings "$orig_size" "$new_size")")"
            discard_tmp
            record "$rel" "$orig_size" "$orig_size" skipped
            continue
          end

          ev_prog verify 60 "backup"
          if not backup_original "$dest" "$bak"
            log "[$target#$slot] FAILED backup for $rel"
            discard_tmp
            record "$rel" "$orig_size" 0 failed
            set -g slot_failed 1
            continue
          end

          ev_prog verify 80 "deploy"
          chmod --reference="$dest" "$SLOT_TMP"
          chown --reference="$dest" "$SLOT_TMP" 2>/dev/null; or chgrp --reference="$dest" "$SLOT_TMP" 2>/dev/null; or true

          if not mv -f "$SLOT_TMP" "$final"
            log "[$target#$slot] FAILED deploy for $rel"
            discard_tmp
            record "$rel" "$orig_size" 0 failed
            set -g slot_failed 1
            continue
          end
          set -g SLOT_TMP ""
          if test "$final" != "$dest"
            rm -f "$dest"
          end

          log "[$target#$slot] DONE $rel: "(savings "$orig_size" "$new_size")
          record "$rel" "$orig_size" "$new_size" deployed
        end

        emitf X "$SLOT_ID"
        return "$slot_failed"
      end

      function run_pool
        set -l crf $argv[1]
        set -l cq $argv[2]
        set -l preset $argv[3]
        set -l cpu_only $argv[4]
        set -l max_slots $argv[5]
        set -g POOL_PIDS
        set -l total_slots 0
        if not test -r "$BUILDERS_FILE"
          die "Cannot read builders file: $BUILDERS_FILE"
        end
        set -l builders (load_builders)

        for line in $builders
          set -l bf (string split $TAB -- "$line")
          set -l target ""
          set -l key ""
          set -l n_jobs 1
          set -l feats ""
          set -l remote_workdir "/tmp/large"
          if set -q bf[1]
            set target $bf[1]
          end
          if set -q bf[2]
            set key $bf[2]
          end
          if set -q bf[3]; and test -n "$bf[3]"
            set n_jobs $bf[3]
          end
          if set -q bf[4]
            set feats $bf[4]
          end
          if contains -- preservation (string split , -- "$feats")
            set remote_workdir /tmp/large
          end
          test -n "$target"; or continue
          if test "$cpu_only" -eq 0; and not has_feature "$feats" nvidia-gpu
            log "skipping builder $target (missing nvidia-gpu feature; features='$feats')"
            continue
          end
          for slot in (seq 1 "$n_jobs")
            if test "$max_slots" -gt 0; and test "$total_slots" -ge "$max_slots"
              break
            end
            set -l idx (count $POOL_PIDS)
            set total_slots (math -s0 "$total_slots + 1")
            fish "$SELF" __slot "$target" "$key" "$slot" "$crf" "$cq" "$preset" "$cpu_only" "$RESULTS_DIR/$idx" "$remote_workdir" &
            set -g -a POOL_PIDS $last_pid
          end
        end

        if test (count $POOL_PIDS) -eq 0
          die "No eligible builders found in $BUILDERS_FILE"
        end
        log "launched "(count $POOL_PIDS)" worker slot(s)"

        set -l slot_count (count $POOL_PIDS)
        for p in $POOL_PIDS
          wait "$p"
        end
        set -g POOL_PIDS

        set -l rc 0
        for i in (seq 0 (math -s0 "$slot_count - 1"))
          set -l f "$RESULTS_DIR/$i.rc"
          if not test -s "$f"; or test (cat "$f") != 0
            set rc 1
          end
        end
        return $rc
      end

      function validate_inputs
        set -l crf $argv[1]
        set -l cq $argv[2]
        set -l preset $argv[3]
        set -l max_slots $argv[4]
        set -l paths_count $argv[5]
        if not string match -rq '^[0-9]+$' -- "$crf"; or test "$crf" -gt 51
          die "Invalid CRF (0-51)"
        end
        if not string match -rq '^[0-9]+$' -- "$cq"; or test "$cq" -gt 51
          die "Invalid CQ (0-51)"
        end
        if not string match -rq '^[a-z0-9_-]+$' -- "$preset"
          die "Invalid preset"
        end
        if not string match -rq '^[0-9]+$' -- "$max_slots"
          die "Invalid --slots value"
        end
        if test "$paths_count" -eq 0
          die "Specify at least one path under $ROOT"
        end
      end

      function run_command_main
        set -l crf $argv[1]
        set -l cq $argv[2]
        set -l preset $argv[3]
        set -l force $argv[4]
        set -l cpu_only $argv[5]
        set -l max_slots $argv[6]
        set -l paths $argv[7..-1]

        trap on_exit EXIT
        trap 'on_signal INT 130' INT
        trap 'on_signal TERM 143' TERM
        trap 'on_signal HUP 129' HUP

        set -l filelist "$ACTIVE_RUN_DIR/files"
        discover $paths > "$filelist"
        or die "No files found"

        set -l count 0
        while read -z f
          set -l rel (realpath --relative-to="$ROOT" "$f")
          parse_probe "$f"
          if contains -- "$P_C" hevc av1; and test "$P_BR" -lt "$MIN_BPS"; and test "$force" -eq 0
            say "SKIP:   $rel ($P_C, "(math -s0 "$P_BR / 1000")" kbps)"
            continue
          end
          echo "$rel" >> "$QUEUE_FILE"
          set -l qsize (stat -c %s "$f" 2>/dev/null)
          or set qsize 0
          emitf Q "$rel" "$qsize"
          set count (math -s0 "$count + 1")
        end < "$filelist"
        rm -f "$filelist"

        if test "$count" -eq 0
          say "Nothing to transcode."
          return 0
        end
        say "Queued $count file(s) for SSH streaming transcode."

        set -l pool_rc 0
        run_pool "$crf" "$cq" "$preset" "$cpu_only" "$max_slots"; or set pool_rc 1

        set -l ta 0
        set -l tb 0
        set -l done_n 0
        set -l fail_n 0
        set -l skip_n 0
        for res in $RESULTS_DIR/*
          test -e "$res"; or continue
          string match -q '*.rc' -- "$res"; and continue
          test -s "$res"; or continue
          for line in (cat "$res")
            set -l f (string split $TAB -- "$line")
            set -l a_sz 0
            set -l b_sz 0
            set -l result_status ""
            if set -q f[2]; and test -n "$f[2]"
              set a_sz $f[2]
            end
            if set -q f[3]; and test -n "$f[3]"
              set b_sz $f[3]
            end
            if set -q f[4]
              set result_status $f[4]
            end
            switch $result_status
              case deployed
                set ta (math -s0 "$ta + $a_sz")
                set tb (math -s0 "$tb + $b_sz")
                set done_n (math -s0 "$done_n + 1")
              case skipped
                set skip_n (math -s0 "$skip_n + 1")
              case failed
                set fail_n (math -s0 "$fail_n + 1")
            end
          end
        end

        say "Summary: deployed $done_n, skipped $skip_n, failed $fail_n. Savings: "(savings "$ta" "$tb")
        return $pool_rc
      end

      function run_command
        set -l crf 23
        set -l cq 26
        set -l preset medium
        set -l force 0
        set -l cpu_only 0
        set -l max_slots 0
        set -l ui_req 0
        set -l paths
        for a in $argv
          switch $a
            case '--crf=*'
              set crf (string replace -- '--crf=' "" "$a")
            case '--cq=*'
              set cq (string replace -- '--cq=' "" "$a")
            case '--preset=*'
              set preset (string replace -- '--preset=' "" "$a")
            case '--slots=*'
              set max_slots (string replace -- '--slots=' "" "$a")
            case '--force'
              set force 1
            case '--cpu-only'
              set cpu_only 1
            case '--ui'
              set ui_req 1
            case '-*'
              die "Unknown option: $a"
            case '*'
              set -a paths "$a"
          end
        end

        validate_inputs "$crf" "$cq" "$preset" "$max_slots" (count $paths)

        set -gx ACTIVE_RUN_DIR (mktemp -d /tmp/large/media-run.XXXXXX)
        or die "Failed to create run directory"
        set -gx QUEUE_FILE "$ACTIVE_RUN_DIR/queue"
        set -gx LOCK_FILE "$ACTIVE_RUN_DIR/lock"
        set -gx RESULTS_DIR "$ACTIVE_RUN_DIR/results"
        set -gx TRANSFER_LOCK "$ACTIVE_RUN_DIR/transfer.lock"
        mkdir -p "$RESULTS_DIR"
        or die "Failed to create results directory"
        true > "$QUEUE_FILE"

        set -g RUN_RC 0

        if test "$ui_req" -eq 1
          if test -t 1; and test -t 2
            set -g EVENTS_FIFO "$ACTIVE_RUN_DIR/events"
            mkfifo "$EVENTS_FIFO"
            or die "Failed to create events FIFO"
            set -g UI_LOG "/tmp/large/media-build-"(date +%Y%m%d-%H%M%S)".log"
            media-build-ui --fifo "$EVENTS_FIFO" --log "$UI_LOG" &
            set -g UI_PID $last_pid
            trap "" PIPE
            set -g UI 1
            set -gx UI 1
            set -gx EVENTS_FIFO "$EVENTS_FIFO"
            begin
              run_command_main "$crf" "$cq" "$preset" "$force" "$cpu_only" "$max_slots" $paths
              or set -g RUN_RC 1
              finish_ui
            end 9>"$EVENTS_FIFO"
            return $RUN_RC
          else
            echo "warning: --ui needs a terminal, falling back to plain log output" >&2
          end
        end

        run_command_main "$crf" "$cq" "$preset" "$force" "$cpu_only" "$max_slots" $paths
        return $status
      end

      function run_slot_dispatch
        if test "$UI" -eq 1
          begin
            process_slot $argv
          end 9>"$EVENTS_FIFO"
        else
          process_slot $argv
        end
      end

      function run_monitor_download
        if test "$UI" -eq 1
          begin
            monitor_download $argv
          end 9>"$EVENTS_FIFO"
        else
          monitor_download $argv
        end
      end

      function usage
        echo "Usage:"
        echo "  media-build scan PATH..."
        echo "  media-build encode [--crf=23] [--cq=26] [--preset=medium] [--slots=N] [--force] [--cpu-only] [--ui] PATH..."
      end

      switch "$argv[1]"
        case scan
          set -e argv[1]
          scan $argv
        case encode transcode
          set -e argv[1]
          run_command $argv
        case __slot
          set -e argv[1]
          run_slot_dispatch $argv
        case __monitor-download
          set -e argv[1]
          run_monitor_download $argv
        case '*'
          usage
      end
    '';
  in {
    environment.systemPackages = [ mediaBuild mediaBuildUi ];
  };
}
