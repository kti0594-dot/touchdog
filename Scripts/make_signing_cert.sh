#!/bin/bash
# GitHub Actions 서명용 고정 자체 서명 인증서 생성 (Mac에서 한 번만 실행)
# 결과: ~/TouchDog-signing/ 에 cert.p12, 암호, base64 → GitHub 시크릿 SIGNING_P12 / SIGNING_P12_PASSWORD 에 등록
set -euo pipefail
OUT="$HOME/TouchDog-signing"
mkdir -p "$OUT"
chmod 700 "$OUT"
cd "$OUT"
[ -f cert.p12 ] && { echo "이미 있습니다: $OUT/cert.p12 (새로 만들면 다음 업데이트 때 권한을 한 번 더 허용해야 함)"; exit 1; }
umask 077

cat > openssl.cnf <<'CNF'
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = TouchDog Self-Signed Code Signing
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CNF

/usr/bin/openssl req -x509 -newkey rsa:2048 -sha256 -days 3650 -nodes \
    -keyout key.pem -out cert.pem -config openssl.cnf
/usr/bin/openssl rand -hex 16 | tr -d '\n' > password.txt
/usr/bin/openssl pkcs12 -export -inkey key.pem -in cert.pem \
    -name "TouchDog Self-Signed Code Signing" -out cert.p12 -passout file:password.txt \
    -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1
base64 -i cert.p12 | tr -d '\n' > cert.p12.base64.txt
rm -f key.pem openssl.cnf

echo
echo "완료: $OUT"
echo "  SIGNING_P12          ← cert.p12.base64.txt 내용"
echo "  SIGNING_P12_PASSWORD ← password.txt 내용"
echo
echo "SIGNING_P12 값을 클립보드에 복사했습니다."
pbcopy < cert.p12.base64.txt
open "https://github.com/kti0594-dot/touchdog/settings/secrets/actions/new"
