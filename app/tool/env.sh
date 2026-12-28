# بيئة بناء «هامش المصحف» الرسمية المحلية — source tool/env.sh
# الإصدارات المثبتة في ~/workspace/toolchains (2026-12-28):
#   Flutter 3.50.4 stable (Dart 3.14.4) من releases_linux.json الرسمي،
#     sha256 42e2c5ae1fb14b1653570b17d5f7b30d11cc3fb412d03e695ef8150bb8abf468
#   Temurin JDK 17.0.21.1+2 (Adoptium)
#   Android command-line tools 17093898 (dl.google.com)
#   platform-tools 37.0.3، platforms;android-36 (r02)، build-tools;36.0.0
# ملحوظة: sdkmanager/android CLI لا يقرأ بروكسي البيئة هنا
# (Failed to connect to remote repository)، فثُبّتت حزم SDK الرسمية
# نفسها مباشرة من dl.google.com/android/repository وقُبلت التراخيص
# في android-sdk/licenses.
export JAVA_HOME="$HOME/workspace/toolchains/jdk"
export ANDROID_HOME="$HOME/workspace/toolchains/android-sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$HOME/workspace/toolchains/flutter/bin:$JAVA_HOME/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$PATH"
export GRADLE_USER_HOME="$HOME/workspace/toolchains/gradle-home"
