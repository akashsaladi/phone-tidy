#!/system/bin/sh
# Runs on the phone (pushed and started by phone-tidy.ps1 over adb).
# Moves files from internal storage to the memory card and clears junk.
# Only touches: Download/Quick Share, Pictures, old WhatsApp backups,
# old APK installers in Download, the gallery thumbnail cache, app caches.

INT=/sdcard

# Memory card: pass its ID as the first argument (e.g. 1A2B-3C4D),
# or leave it out and the first removable volume under /storage is used.
if [ -n "$1" ]; then
  CARD="/storage/$1"
else
  CARD=""
  for v in /storage/*; do
    case "${v##*/}" in emulated|self) continue ;; esac
    [ -d "$v" ] && { CARD="$v"; break; }
  done
fi

free_kb() { df /data | tail -1 | awk '{print $4}'; }

if [ -z "$CARD" ] || [ ! -d "$CARD/DCIM" ]; then
  echo "NO_CARD: memory card not mounted, skipping"
  exit 2
fi

BEFORE=$(free_kb)
MOVED=0

# move_tree SRC DST: move files older than 60 min (so nothing still being
# written is touched), keep folder structure, never overwrite on the card.
move_tree() {
  src="$1"; dst="$2"
  [ -d "$src" ] || return 0
  cd "$src" || return 0
  find . -type f -mmin +60 ! -name .nomedia ! -path "./.thumbnails/*" > /data/local/tmp/tidy.list
  while IFS= read -r f; do
    rel="${f#./}"
    dir="${rel%/*}"; [ "$dir" = "$rel" ] && dir=""
    mkdir -p "$dst/$dir"
    if [ -e "$dst/$rel" ]; then
      echo "SKIP (already on card): $rel"
    else
      mv -n "$f" "$dst/$rel" && MOVED=$((MOVED+1))
    fi
  done < /data/local/tmp/tidy.list
  rm -f /data/local/tmp/tidy.list
  find "$src" -mindepth 1 -type d -empty -delete 2>/dev/null
}

move_tree "$INT/Download/Quick Share" "$CARD/Download/Quick Share"
move_tree "$INT/Pictures" "$CARD/Pictures"
echo "moved_to_card=$MOVED"

# Gallery thumbnail cache (rebuilds itself)
rm -rf "$INT/Pictures/.thumbnails"

# WhatsApp + WhatsApp Business: keep only the newest local backup
for DB in "$INT/Android/media/com.whatsapp/WhatsApp/Databases" \
          "$INT/Android/media/com.whatsapp.w4b/WhatsApp Business/Databases"; do
  if [ -s "$DB/msgstore.db.crypt15" ]; then
    # only dated full backups (msgstore-2026-12-04.1.db.crypt15);
    # never msgstore-increment-* files, which belong to the current backup
    for old in "$DB"/msgstore-[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]*.db.crypt*; do
      [ -e "$old" ] && rm -f "$old" && echo "deleted old backup: ${old##*/}"
    done
  fi
done

# APK installers in Download older than 7 days (installed apps are not affected)
find "$INT/Download" -maxdepth 1 -type f -iname "*.apk" -mtime +7 2>/dev/null | while IFS= read -r a; do
  rm -f "$a" && echo "deleted apk: ${a##*/}"
done

# App caches (apps rebuild them; no data or logins are touched)
pm trim-caches 999G >/dev/null 2>&1

sleep 2
AFTER=$(free_kb)
echo "free_before_kb=$BEFORE free_after_kb=$AFTER freed_mb=$(( (AFTER-BEFORE)/1024 ))"
df -h /data | tail -1 | awk '{print "internal: " $3 " used, " $4 " free (" $5 ")"}'
