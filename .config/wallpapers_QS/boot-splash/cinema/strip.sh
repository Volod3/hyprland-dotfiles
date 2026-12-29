# strip.sh OUT W H COLS t1 t2 … — кадри в один аркуш
o=$1; W=$2; H=$3; C=$4; shift 4; d=$(mktemp -d ~/.cache/nshell-work/st.XXXX); i=0
for t in "$@"; do ./shrender scene.frag post.frag $W $H 60 $t 1 6 2>$d/err > $d/$(printf %02d $i).rgb || cat $d/err; ffmpeg -v error -y -f rawvideo -pix_fmt rgb24 -s ${W}x$H -i $d/$(printf %02d $i).rgb $d/$(printf %02d $i).png; i=$((i+1)); done
ffmpeg -v error -y -i $d/%02d.png -vf "tile=${C}x$(( (i+C-1)/C )):padding=4" -frames:v 1 $o; cat $d/err; rm -rf $d
