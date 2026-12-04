#!/bin/sh
# git 無法連線時,用 gh 上傳 HEAD 這一個 commit(非強制;遠端須等於 HEAD~1)。刪除的檔案一併移除。
set -e
R=repos/taiwanape/mahjong-club
D=$(mktemp -d)
P=$(git rev-parse HEAD~1)
[ "$(gh api $R/git/ref/heads/main -q .object.sha)" = "$P" ]
E=""
git diff --no-renames --name-status HEAD~1 HEAD > "$D/files"
while read -r s f; do
  if [ "$s" = "D" ]; then
    E="$E,{\"path\":\"$f\",\"mode\":\"100644\",\"type\":\"blob\",\"sha\":null}"
    continue
  fi
  b=$(git rev-parse "HEAD:$f")
  { printf '{"encoding":"base64","content":"'; git cat-file blob $b | base64 -w0; printf '"}'; } > "$D/b.json"
  [ "$(gh api $R/git/blobs --input - -q .sha < "$D/b.json")" = "$b" ]
  E="$E,{\"path\":\"$f\",\"mode\":\"100644\",\"type\":\"blob\",\"sha\":\"$b\"}"
done < "$D/files"
echo "{\"base_tree\":\"$(git rev-parse HEAD~1^{tree})\",\"tree\":[${E#,}]}" > "$D/t.json"
T=$(gh api $R/git/trees --input - -q .sha < "$D/t.json")
[ "$T" = "$(git rev-parse HEAD^{tree})" ]
W="{\"name\":\"$(git log -1 --format=%an)\",\"email\":\"$(git log -1 --format=%ae)\",\"date\":\"$(git log -1 --format=%aI)\"}"
X=$(echo "$W" | sed "s|$(git log -1 --format=%aI)|$(git log -1 --format=%cI)|")
M=$(git log -1 --format=%B | perl tools/json_msg.pl)
[ -n "$M" ]
printf "%s" "{\"message\":$M,\"tree\":\"$T\",\"parents\":[\"$P\"],\"author\":$W,\"committer\":$X}" > "$D/c.json"
C=$(gh api $R/git/commits --input - -q .sha < "$D/c.json")
echo "remote $C local $(git rev-parse HEAD)"
[ "$C" = "$(git rev-parse HEAD)" ]
gh api -X PATCH $R/git/refs/heads/main -f sha=$C -F force=false -q .object.sha
git update-ref refs/remotes/origin/main $C
