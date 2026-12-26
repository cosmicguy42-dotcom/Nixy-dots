export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-emoji — Fast Searchable Emoji Picker -> Clipboard (Super+Ctrl+E)
# Uses rofimoji if installed, else built-in curated searchable emoji dataset.
# ==============================================================================

HUB_RASI="$HOME/.config/rofi/omarchy-hub.rasi"

emoji_catalog() {
  cat <<'EOF'
😀 grinning face happy smile
😃 smiley happy joy
😄 smile happy laugh
😁 beaming grin happy
😆 laughing satisfied
😅 sweat smile relief
🤣 rofl rolling floor laughing
😂 joy tears laugh
🙂 slightly smiling
😉 wink playful
😊 blush warm happy
😇 innocent halo angel
🥰 smiling hearts love adore
😍 heart eyes love crush
🤩 star struck excited wow
😘 kiss blowing heart
😋 yum delicious tasty
😎 sunglasses cool chill
🤓 nerd glasses geek
🧐 monocle inspect curious
🤔 thinking hmm ponder
🫡 saluting respect aye
🤫 shushing quiet secret
🫠 melting hot awkward
😴 sleeping zzz tired
🤯 exploding head mind blown
🥳 partying celebrate birthday
🥹 holding back tears touched
😭 loudly crying sob sad
😤 steam nose triumph
😡 pouting angry rage
💀 skull dead lmao
👻 ghost spooky halloween
👽 alien ufo space
🤖 robot ai bot
👾 space invader retro game
🎃 jack o lantern pumpkin
❤️ red heart love
🧡 orange heart
💛 yellow heart
💚 green heart
💙 blue heart
💜 purple heart
🖤 black heart
🤍 white heart
💔 broken heart
❣️ heart exclamation
✨ sparkles magic stars clean
🔥 fire flame lit hot
⚡ high voltage zap fast lightning
💥 collision boom explosion
💫 dizzy shooting star
🌈 rainbow colors pride
☀️ sun sunny bright light
🌙 crescent moon dark night
⭐ star favorite rating
🌊 ocean wave water kanagawa
❄️ snowflake cold winter nord
🌸 cherry blossom sakura pink
🌲 evergreen tree pine forest
🍀 four leaf clover luck
🍁 maple leaf autumn
☕ hot beverage coffee espresso ristretto
🍵 teacup matcha green tea
🍺 beer mug cheers
🍕 pizza slice food
🍜 steaming bowl ramen noodles
🍣 sushi japan
🎂 birthday cake celebrate
👍 thumbs up approve yes +1
👎 thumbs down no -1
👏 clapping hands applause bravo
🙌 raising hands hooray celebrate
🤝 handshake deal agree
🙏 folded hands please thank you pray
✌️ victory peace hand
🤞 crossed fingers luck
🫶 heart hands love
💪 flexed biceps strong muscle
👀 eyes look see watch
🧠 brain smart mind think
🎯 bullseye target goal exact
🚀 rocket launch ship deploy fast
🛸 flying saucer ufo
🎉 party popperada congrats
🏆 trophy winner champion gold
🥇 first place medal gold
🎮 video game controller play
🎲 game die random
🎸 guitar music rock
🎧 headphone audio music listen
📷 camera photo screenshot
🎬 clapper board video record
💻 laptop computer code dev
🖥️ desktop monitor screen
⌨️ keyboard typing keybinds
🖱️ computer mouse click
🔋 battery power charge
🔌 electric plug ac power
🔍 magnifying glass search find
🔒 locked security private
🔓 unlocked open
🔑 key secret auth
🛠️ hammer wrench tools build fix
⚙️ gear settings config setup
🧪 test tube lab verify experiment
📦 package box nix module bundle
📁 file folder directory path
📝 memo note edit nvim markdown
📌 pushpin pin save
📎 paperclip attach
🗑️ wastebasket delete trash clean
✅ check mark button done pass ok
☑️ check box with check
✔️ check mark
❌ cross mark fail error close
⚠️ warning alert caution
🚫 prohibited blocked no
♻️ recycling symbol cycle sync
🔄 counterclockwise arrows reload refresh
➡️ right arrow next
⬅️ left arrow prev back
⬆️ up arrow
⬇️ down arrow
 nixos linux snowflake flake
❄️ nixos flake snow
🦀 crab rust cargo
🐍 snake python
🐳 whale docker container
🦊 fox browser git
🐱 cat kitty terminal catppuccin
🌹 rose flower rose-pine
🗼 tokyo tower tokyo-night
EOF
}

FROM_HUB=0
if [ "${1:-}" = "--from-hub" ]; then
  FROM_HUB=1
  shift
fi

if [ "${1:-}" = "--list" ]; then
  emoji_catalog
  exit 0
fi

if [ "$FROM_HUB" -eq 0 ] && pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
  pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1 || true
  exit 0
fi

if [ "$FROM_HUB" -eq 0 ] && command -v rofimoji >/dev/null 2>&1; then
  exec rofimoji --action copy
fi

args=(
  -dmenu -i -no-custom -p "  Emoji"
  -kb-move-char-back "Control+b"
  -kb-move-char-forward "Control+f"
  -kb-accept-entry "Return,KP_Enter,Right"
  -kb-custom-1 "Left"
)
[ -f "$HUB_RASI" ] && args+=(-theme "$HUB_RASI")

rc=0
CHOSEN="$(emoji_catalog | rofi "${args[@]}")" || rc=$?
if [ "$rc" -eq 10 ]; then
  [ "$FROM_HUB" -eq 1 ] && exit 10
  exit 0
elif [ "$rc" -ne 0 ]; then
  exit 0
fi
[ -n "$CHOSEN" ] || exit 0

GLYPH="${CHOSEN%% *}"

if [ -n "${WAYLAND_DISPLAY:-}" ] && command -v wl-copy >/dev/null 2>&1; then
  printf '%s' "$GLYPH" | wl-copy
elif command -v xclip >/dev/null 2>&1; then
  printf '%s' "$GLYPH" | xclip -selection clipboard
fi

if command -v notify-send >/dev/null 2>&1; then
  notify-send -u low -t 1800 -a "NixOS Emoji" -i nix-snowflake \
    -h string:x-dunst-stack-tag:omarchy-emoji \
    "  Copied Emoji" "$GLYPH  copied to clipboard" >/dev/null 2>&1 || true
fi

printf '%s\n' "$GLYPH"
