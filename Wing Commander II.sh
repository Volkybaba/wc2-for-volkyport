#!/bin/bash

XDG_DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}

if [ -d "/opt/system/Tools/PortMaster/" ]; then
  controlfolder="/opt/system/Tools/PortMaster"
elif [ -d "/opt/tools/PortMaster/" ]; then
  controlfolder="/opt/tools/PortMaster"
elif [ -d "$XDG_DATA_HOME/PortMaster/" ]; then
  controlfolder="$XDG_DATA_HOME/PortMaster"
else
  controlfolder="/roms/ports/PortMaster"
fi

source $controlfolder/control.txt

#export PORT_32BIT="Y" # If using a 32 bit port
[ -f "${controlfolder}/mod_${CFW_NAME}.txt" ] && source "${controlfolder}/mod_${CFW_NAME}.txt"

get_controls

GAMEDIR=/$directory/ports/wc/
CONFDIR="$GAMEDIR/conf/"

mkdir -p "$GAMEDIR/conf"

cd $GAMEDIR

> "$GAMEDIR/log.txt" && exec > >(tee "$GAMEDIR/log.txt") 2>&1

export XDG_DATA_HOME="$CONFDIR"
export LD_LIBRARY_PATH="$GAMEDIR/libs.${DEVICE_ARCH}:$LD_LIBRARY_PATH"
export SDL_GAMECONTROLLERCONFIG="$sdl_controllerconfig"
#export TEXTINPUTINTERACTIVE="Y"

# if XDG Path does not work
# Use bind_directories to reroute that to a location within the ports folder.
bind_directories ~/.wc2 $GAMEDIR/conf/.wc2

# If using gl4es
#if [ -f "${controlfolder}/libgl_${CFW_NAME}.txt" ]; then 
#  source "${controlfolder}/libgl_${CFW_NAME}.txt"
#else
#  source "${controlfolder}/libgl_default.txt"
#fi

GAME_ARGS=()
case "${ANALOG_STICKS:-0}" in
    1)
        GAME_ARGS+="--joystick-mode=4button-2axis"
        ;;
    2)
        GAME_ARGS+="--joystick-mode=4button-4axis"
        ;;
esac

cd $GAMEDIR
cp ./wc2-volky.${DEVICE_ARCH} gamedata2/
cd gamedata2

# Volky Klavye ismi+callsign+istatistik: isim.txt ve callsign.txt varsa pilot ismini ve puanlari kayit dosyasina yaz.
ISIM_FILE="/$directory/ports/vkklavye/isim.txt"
CALLSIGN_FILE="/$directory/ports/vkklavye/callsign.txt"
python3 - "$ISIM_FILE" "$CALLSIGN_FILE" "$GAMEDIR/gamedata2/GAMEDAT/savegame.wc2"  << 'PYEOF'
import os, sys, struct
isim_f, cs_f, save_p = sys.argv[1], sys.argv[2], sys.argv[3]
def oku(yol):
    try:
        t = open(yol).read().strip()
    except Exception:
        return ''
    if not t or len(t) > 12 or not all(32 <= ord(c) < 127 for c in t):
        return ''
    return t
isim = oku(isim_f)
if not isim:
    print('Isim yok/gecersiz, atlaniyor'); sys.exit(0)
callsign = oku(cs_f) or isim
SIZE = 15048
SIG = b'Wing Commander II (c) 1991 Origin'
if os.path.isfile(save_p):
    d = bytearray(open(save_p,'rb').read())
    if len(d) != SIZE:
        d = bytearray(SIZE); fresh = True
    else:
        fresh = (d[0] != 1)
else:
    d = bytearray(SIZE); fresh = True
def put(o, t, n):
    b = t.encode('ascii')[:n-1]
    d[o:o+n] = b + b'\x00'*(n-len(b))
def put16(o, v):
    d[o:o+2] = struct.pack('<h', v)
for base in (0, 13376):
    d[base+0:base+2] = (1).to_bytes(2,'little')
    put(base+2, isim, 25); put(base+27, isim, 25); put(base+52, callsign, 13)
    d[base+98:base+134] = SIG + bytes([0])*(36-len(SIG))
    if fresh:
        d[base+65:base+67] = (2).to_bytes(2,'little')
        d[base+88:base+90] = (1).to_bytes(2,'little')
        d[base+90:base+92] = (0).to_bytes(2,'little')
    # pilot istatistikleri (jump pilot) - madalya yazilmiyor (field_45 yuklemeyi bozuyor)
    r = struct.unpack('<h', d[base+65:base+67])[0]
    put16(base+65, max(r, 4))  # rutbe: LT. COL. (mevcut daha yuksekse korunur)
    put16(base+67, 99)   # gorev sayisi (missions)
    put16(base+69, 999)  # dusman oldurme (kills)
open(save_p,'wb').write(bytes(d))
print('Isim+istatistik yazildi:', isim, '/', callsign, '->', save_p)
PYEOF

# $GPTOKEYB "portexecutable.${DEVICE_ARCH}" -c "./wc2.gptk.$ANALOGSTICKS" &
$GPTOKEYB "wc2-volky.${DEVICE_ARCH}" -c "../wc2.gptk.$ANALOGSTICKS" &
pm_platform_helper "$GAMEDIR/wc2-volky.${DEVICE_ARCH}"
./wc2-volky.${DEVICE_ARCH} "${GAME_ARGS[@]}"

pm_finish