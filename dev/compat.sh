# $1 = وسم الإصدار القديم المنشور
set -u; cd "$GITHUB_WORKSPACE"; rm -rf /tmp/up /tmp/old; mkdir -p /tmp/up
git fetch -q --depth 1 origin tag $1; git worktree add -q /tmp/old $1
rm -rf /tmp/old/server; cp -r server /tmp/old/server
cp dev/old_test.dart /tmp/old/test/zz_compat_test.dart; cp dev/new_test.dart test/zz_compat_test.dart
(cd /tmp/old && flutter pub get >/dev/null)
echo "=====BEGIN"
node dev/relay.js & R=$!; sleep 1
for s in o1 n1 o2 n2 o3 n3; do
  case $s in o*) cd /tmp/old;; *) cd "$GITHUB_WORKSPACE";; esac
  echo "-- $1 $s"; flutter test --name "^$s\$" test/zz_compat_test.dart || break
done
kill $R
cd /tmp/old; echo "-- اختبارات $1 نفسها على الخادم 16"
flutter test test/v158_test.dart test/v159_test.dart test/v119_test.dart test/v134_test.dart test/sync_test.dart --exclude-tags x || true
echo "=====END"
