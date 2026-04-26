#!/usr/bin/env bash
set -u

VIDEO_DIR="/home/miloroche-vandenbroucque/videos"
MAP_FILE="/home/miloroche-vandenbroucque/nfc_map.txt"
#PLAYER_CMD=(cvlc --play-and-exit --fullscreen)   # ou: mpv --fs / omxplayer --no-osd
PLAYER_CMD=(vlc --play-and-exit --fullscreen)   # ou: mpv --fs / omxplayer --no-osd

# --- fonctions utilitaires ---
kill_players() {
  pkill -f -x vlc 2>/dev/null || true
  killall vlc || true
  pkill -f -x cvlc 2>/dev/null || true
  pkill -f -x mpv 2>/dev/null || true
  pkill -f omxplayer 2>/dev/null || true
}

lookup_file() {
  local uid="$1"
  awk -F= -v u="$uid" '$1==u{print $2; exit}' "$MAP_FILE"
}

read_uid_once() {
  # Lance nfc-list et extrait le premier UID/NFCID détecté sous la forme 0411AABB...
  nfc-list 2>/dev/null | awk '
    BEGIN{uid=""}
    toupper($0) ~ /(UID|NFCID)/ {
      for(i=1;i<=NF;i++)
        if($i ~ /^[0-9A-Fa-f]{2}$/) uid=uid toupper($i)
      if(uid!=""){ print uid; exit }
    }'
}

# --- démarrage ---
echo "[NFC] Dossier vidéos : $VIDEO_DIR"
echo "[NFC] Fichier mapping : $MAP_FILE"
echo "[NFC] Lecteur       : ${PLAYER_CMD[*]}"
echo "[NFC] Assure-toi que pcscd tourne (ex: 'sudo pcscd -f' dans un autre terminal)"
echo "[NFC] Prêt. Approche un tag… (Ctrl+C pour quitter)"

last_uid=""
wait_tag_removed() {
  local last="$1"
  # on attend que plus aucun UID ne soit lu, puis que l'on voie
  # soit rien, soit un UID différent (tag retiré)
  while :; do
    cur="$(read_uid_once)"
    # plus rien lu -> sortir
    [ -z "$cur" ] && break
    # tag différent -> considéré comme "retrait/pose" -> sortir
    [ "$cur" != "$last" ] && break
    sleep 0.2
  done
}

while true; do
  uid="$(read_uid_once)"
  if [ -z "$uid" ]; then
    sleep 0.2
    continue
  fi

  echo "[NFC] Tag : $uid"
  file="$(lookup_file "$uid")"
  if [ -n "${file:-}" ] && [ -f "$VIDEO_DIR/$file" ]; then
    echo "[NFC] Lecture : $VIDEO_DIR/$file"
    kill_players
    "${PLAYER_CMD[@]}" "$VIDEO_DIR/$file" >/dev/null 2>&1 &
  else
    echo "[NFC] Pas de mapping ou fichier introuvable pour $uid"
  fi

  # ⬇️ clé du problème : attendre que le tag soit retiré
  wait_tag_removed "$uid"
  # petite pause anti-bounce
  sleep 0.2
done
