# usage: K=2 bash dev/pt/fun_batch.sh easy route route ...   (one godot at a time)
d=$1; shift; for r in "$@"; do R=$r bash dev/pt.sh fun_routes ${d/normal/} | grep -E "RUN|SCRIPT ERR|stuck|respawn|ALERT|DEATH|recorded|whistle|eaten|friend|held|parrot|    L |cargo|prompt|power still|inside at|\.\." | cut -c1-420; done
