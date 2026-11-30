#!/bin/bash
# Compile and run the JUnit suites that exercise the classes shipped in
# bcprov-jdk15on, against the jar built by `ant -f ant/jdk15+.xml build-provider`.
# (`ant ... test` would compile the pkix/tls/mail/pg test trees as well, which are
# separate artifacts.) Test sources and helpers come from the Ant staging dir
# build/jdk1.5; the built jar is first on the runtime classpath.
set -u

JAR=$(ls build/artifacts/jdk1.5/jars/bcprov-jdk15on-*.jar)
SRC=build/jdk1.5
OUT=build/bcprov-test-classes
LOGDIR=build/bcprov-test-logs
CP="$JAR:libs/junit.jar"

rm -rf "$OUT" "$LOGDIR"
mkdir -p "$OUT" "$LOGDIR"

PKGS="org/bouncycastle/crypto/test
org/bouncycastle/asn1/test
org/bouncycastle/util/encoders/test
org/bouncycastle/util/utiltest
org/bouncycastle/math/ec/test
org/bouncycastle/jce/provider/test
org/bouncycastle/jce/provider/test/nist
org/bouncycastle/jcajce/provider/test"

FILES=""
for p in $PKGS; do
  FILES="$FILES $(ls $SRC/$p/*.java)"
done

echo "Compiling test sources from: $PKGS"
if ! javac -nowarn -encoding UTF-8 -J-Xmx2g -d "$OUT" -classpath "$CP" -sourcepath "$SRC" $FILES > "$LOGDIR/javac.log" 2>&1; then
  cat "$LOGDIR/javac.log"
  echo "test compilation failed"
  exit 1
fi
tail -5 "$LOGDIR/javac.log"

# test resources (certs, vectors, PKITS data) next to the test classes
cp -r core/src/test/resources/org "$OUT/"
cp -r prov/src/test/resources/org "$OUT/"
cp -r prov/src/test/resources/PKITS "$OUT/"

SUITES="org.bouncycastle.crypto.test.AllTests
org.bouncycastle.asn1.test.AllTests
org.bouncycastle.util.encoders.test.AllTests
org.bouncycastle.util.utiltest.AllTests
org.bouncycastle.math.ec.test.AllTests
org.bouncycastle.jce.provider.test.AllTests
org.bouncycastle.jce.provider.test.nist.AllTests
org.bouncycastle.jcajce.provider.test.AllTests"

status=0
for s in $SUITES; do
  echo "=== Running $s ==="
  java -Xmx1500m -Dbc.test.data.home=core/src/test/data -cp "$CP:$OUT" junit.textui.TestRunner "$s" > "$LOGDIR/$s.log" 2>&1
  rc=$?
  tail -40 "$LOGDIR/$s.log"
  echo "=== $s exit code $rc ==="
  if [ $rc -ne 0 ]; then
    cat "$LOGDIR/$s.log"
    status=1
  fi
done

echo
echo "================ bcprov test summary ================"
for s in $SUITES; do
  printf '%-55s %s\n' "$s" "$(grep -E '^(OK \(|Tests run:)' "$LOGDIR/$s.log" | tail -1)"
done
echo "Skipped tests: none (junit.textui.TestRunner has no skip mechanism; no test is excluded)"
echo "======================================================"
exit $status
