# Crowley Tool — app Android

Wrapper WebView leve (~66 KB) que abre `http://192.168.4.1/` no ESP32 e mostra
uma tela offline com instruções quando a placa não está acessível.

- Pacote: `com.michaelmedellin.crowleytool`
- Android 7.0+ (minSdk 24, targetSdk 34)
- APK pronto: [`../apk/CrowleyTool.apk`](../apk/CrowleyTool.apk)

## Compilar

Requer JDK 17+, `ANDROID_HOME` com `platforms/android-34` e
`build-tools/34.0.0` (o script não usa Gradle: `aapt2` + `javac` + `d8` +
`zipalign` + `apksigner`).

```bash
cd android-app
KS_PASS='sua-senha-do-keystore' bash build_apk.sh
```

- `KS_PASS` (obrigatória) é a senha do keystore. O script usa
  `keystore/crowley.keystore` por padrão; para usar outro caminho, defina
  `KS=/caminho/do/keystore` e, se necessário, `KS_ALIAS`.
- Na primeira vez, se o keystore não existir, ele é criado com a senha de
  `KS_PASS`.
- O keystore e a senha **não são versionados** (veja o `.gitignore` da raiz).
  Guarde uma cópia privada: sem o mesmo keystore não é possível atualizar o APK
  já instalado no celular.
- O resultado é `android-app/CrowleyTool.apk`.
