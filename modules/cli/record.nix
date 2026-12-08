{
  flake.modules.homeManager.cli = { pkgs, ... }: {
    home.packages = with pkgs; [
      zenity
      ffmpeg
      gifsicle
      (writeScriptBin "record" #fish
      ''
        #!${pkgs.fish}/bin/fish
        set TMP_FILE_UNOPTIMIZED "/tmp/recording_unoptimized.gif"
        set TMP_PALETTE_FILE "/tmp/palette.png"
        set TMP_MP4_FILE "/tmp/recording.mp4"
        set TMP_GIF_RESULT "/tmp/gif_result"
        set APP_NAME "Recorder"

        set OUT_DIR "$HOME/Videos"
        set filename (date +"%Y-%m-%d_%H-%M-%S")
        set FILENAME "$OUT_DIR/$filename."

        if not test -d "$OUT_DIR"
            mkdir -p "$OUT_DIR"
        end

        function is_recorder_running
            pgrep -x wf-recorder > /dev/null
        end

        function convert_to_gif
            ffmpeg -i "$TMP_MP4_FILE" -filter_complex "[0:v] palettegen" "$TMP_PALETTE_FILE"
            ffmpeg -i "$TMP_MP4_FILE" -i "$TMP_PALETTE_FILE" -filter_complex "[0:v] fps=10,scale=1400:-1,setpts=0.5*PTS [new];[new][1:v] paletteuse" "$TMP_FILE_UNOPTIMIZED"
            if test -f "$TMP_PALETTE_FILE"
                rm "$TMP_PALETTE_FILE"
            end
            if test -f "$TMP_MP4_FILE"
                rm "$TMP_MP4_FILE"
            end
            gifsicle -O3 --lossy=100 -i "$TMP_FILE_UNOPTIMIZED" -o "$TMP_GIF_RESULT"
            if test -f "$TMP_FILE_UNOPTIMIZED"
                rm "$TMP_FILE_UNOPTIMIZED"
            end
        end

        function notify
            notify-send -a "$APP_NAME" "$argv[1]" "$argv[2]" -t 5000
        end

        function screen
            notify "Starting Recording" "Your screen is being recorded"
            timeout 600 wf-recorder -F format=rgb24 -x rgb24 -p qp=0 -p crf=0 -p preset=slow -c libx264rgb -f "$TMP_MP4_FILE"
        end

        function area
            set GEOMETRY (slurp)
            if test -n "$GEOMETRY"
                notify "Starting Recording" "Your screen is being recorded"
                timeout 600 wf-recorder -F format=rgb24 -x rgb24 -p qp=0 -p crf=0 -p preset=slow -c libx264rgb -g "$GEOMETRY" -f "$TMP_MP4_FILE"
            end
        end

        function gif
            touch /tmp/recording_gif
            area
        end

        function stop
            if is_recorder_running
                kill (pgrep -x wf-recorder)

                if test -f /tmp/recording_gif
                    notify "Stopped Recording" "Starting GIF conversion phase..."
                    set FILENAME "$FILENAME""gif"
                    convert_to_gif
                    set SavePath (zenity --file-selection --save --file-filter='*.gif' --filename="$OUT_DIR/.gif")
                    if test -z "$SavePath"
                        set SavePath "$FILENAME"
                    end
                    string match -q '*.gif' "$SavePath"; or set SavePath "$SavePath.gif"
                    mv $TMP_GIF_RESULT $SavePath
                    wl-copy -t image/png < $SavePath
                    notify "GIF conversion completed" "GIF saved to $SavePath"
                else
                    set FILENAME "$FILENAME""mp4"
                    set SavePath (zenity --file-selection --save --file-filter='*.mp4' --filename="$OUT_DIR/.mp4")
                    if test -z "$SavePath"
                        set SavePath "$FILENAME"
                    end
                    string match -q '*.mp4' "$SavePath"; or set SavePath "$SavePath.mp4"
                    mv $TMP_MP4_FILE $SavePath
                    wl-copy -t video/mp4 < $SavePath
                    notify "Stopped Recording" "Video saved to $SavePath"
                end

                test -f $TMP_FILE_UNOPTIMIZED; and rm -f "$TMP_FILE_UNOPTIMIZED"
                test -f $TMP_PALETTE_FILE; and rm -f "$TMP_PALETTE_FILE"
                test -f $TMP_GIF_RESULT; and rm -f "$TMP_GIF_RESULT"
                test -f $TMP_MP4_FILE; and rm -f "$TMP_MP4_FILE"
                test -f /tmp/recording_gif; and rm -f /tmp/recording_gif

                exit 0
            end
        end

        if is_recorder_running
            stop
        end

        if test "$argv[1]" != "stop"
            test -f $TMP_FILE_UNOPTIMIZED; and rm -f "$TMP_FILE_UNOPTIMIZED"
            test -f $TMP_PALETTE_FILE; and rm -f "$TMP_PALETTE_FILE"
            test -f $TMP_GIF_RESULT; and rm -f "$TMP_GIF_RESULT"
            test -f $TMP_MP4_FILE; and rm -f "$TMP_MP4_FILE"
            test -f /tmp/recording_gif; and rm -f /tmp/recording_gif
        end

        switch "$argv[1]"
            case screen
                screen
            case area
                area
            case gif
                gif
            case stop
                stop
            case '*'
                echo "Usage: "(status filename)" {screen|area|gif|stop}"
                exit 1
        end
      '')
    ];
  };
}
