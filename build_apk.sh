#!/usr/bin/env bash
# بناء الـ APK على جهازك (يحتاج Flutter + Android SDK مثبتين).
# الاستخدام:  CLOUD_URL=https://اسم-مشروعك-default-rtdb.firebaseio.com ./build_apk.sh
set -euo pipefail
cd "$(dirname "$0")"

flutter create --platforms=android --org com.studyspark --project-name studyspark .
rm -rf test
flutter pub get
flutter build apk --release --dart-define=CLOUD_URL="${CLOUD_URL:-}"

echo
echo "تم! الملف هنا: build/app/outputs/flutter-apk/app-release.apk"
