#!/bin/sh
# Starts the server as PUID:PGID instead of root. The settings folder is handed to that user first.
set -e
dir="${VISION_CONFIG_DIR:-/data/config}"
export HOME="$dir"

if [ "$(id -u)" != 0 ]; then # started with docker run --user
  exec /app/vision-server launch "$@"
fi

uid="${PUID:-1000}"
gid="${PGID:-100}"
case "$uid$gid" in
  *[!0-9]*)
    echo "PUID 和 PGID 只能填数字，现在是 PUID=$uid PGID=$gid" >&2
    exit 1
    ;;
esac

mkdir -p "$dir"
# A share that refuses chown (NFS, SMB) may still be writable: the server checks that itself.
find "$dir" \( ! -user "$uid" -o ! -group "$gid" \) -exec chown -h "$uid:$gid" {} + 2>/dev/null ||
  echo "配置文件夹 $dir 里有文件改不了所有者，如果下面提示写不进去，请检查它的权限" >&2

exec su-exec "$uid:$gid" /app/vision-server launch "$@"
