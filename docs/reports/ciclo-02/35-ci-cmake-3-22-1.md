# 35 — CI: destravar `cmake;3.22.1` no build release

## Identificação da tarefa
- CI do SKE falhou em `flutter build apk --release` (`8_Build APK.txt`) durante `:jni:configureCMakeRelWithDebInfo[arm64-v8a]`.
- Ambiente do relato: Android/Termux com OpenCode via proot-distro; build real acontece no GitHub Actions (`ubuntu-latest`).

## Objetivo
- Corrigir a instalação/cache do `cmake;3.22.1` no workflow para destravar `assembleRelease`, sem alterar lógica/código da S8.5.
- Verificar se havia configuração nativa quebrada no repositório e confirmar que o aviso do KGP/`share_plus` continua não-bloqueante.

## Estado anterior
- S8.5 fechada em `9a259b4`, com analyze limpo e testes verdes por partes; esses commits não foram revertidos.
- `.github/workflows/build_apk.yml` rodava `flutter pub get`, `flutter test`, restauração de keystore e `flutter build apk --release`.
- Não havia chave `actions/cache` para Android SDK/ou `cmake` no workflow; o `cache: true` do `subosito/flutter-action` cobre cache do Flutter/pub, não o CMake SDK package.
- Erro relatado: `ZipException: Archive is not a ZIP archive` ao instalar `cmake;3.22.1`.

## Arquivos analisados
- `.github/workflows/build_apk.yml` — fluxo de build/assinatura/publicação.
- `android/build.gradle.kts` — `compileSdkVersion(36)`, repositórios.
- `android/app/build.gradle.kts` — `ndkVersion = flutter.ndkVersion`, assinatura via `SKE_KEYSTORE_PATH`/`SKE_KEYSTORE_PASSWORD`.
- `android/gradle.properties` — flags `android.newDsl=false`/`android.builtInKotlin=false`.
- `android/settings.gradle.kts` — AGP `9.3.1`, Kotlin plugin `2.4.20`.
- `pubspec.yaml` — `share_plus: ^10.1.4` (somente leitura).
- `android/build/reports/problems/problems-report.html` — aviso local `kgp:deprecation`, severidade `WARNING`, `requestedTasks: assembleRelease` (somente leitura).
- `android/local.properties` — intencionalmente não alterado.

## Arquivos modificados
- `.github/workflows/build_apk.yml`
- `docs/reports/ciclo-02/35-ci-cmake-3-22-1.md` (este relatório)

## Alterações realizadas
- Adicionada `env` de job: `ANDROID_CMAKE_VERSION: '3.22.1'`.
- Nova etapa **Prepare Android CMake** antes de `flutter pub get`:
  - resolve `ANDROID_HOME`/`ANDROID_SDK_ROOT`;
  - localiza `sdkmanager` em `$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager` ou no `PATH`;
  - remove `$ANDROID_HOME/cmake/3.22.1` e `$ANDROID_HOME/.temp` antes de cada tentativa;
  - instala `cmake;3.22.1` com `sdkmanager --sdk_root=... --install`;
  - valida `$ANDROID_HOME/cmake/3.22.1/bin/cmake --version`;
  - tenta até 3 vezes com limpeza entre tentativas e falha explícita se não validar.
- Nenhuma linha de `flutter build apk --release`, assinatura, artefato, `android/` ou Dart foi alterada.

## Decisões técnicas
- Não remover chave de cache: o workflow não possui cache de Android SDK/CMake; criar um cache versionado para `cmake/3.22.1` poderia exatamente persistir o ZIP corrompido.
- Limpar o diretório do pacote e o diretório `.temp` do SDK no runner é seguro porque o runner é descartável e resolve downloads parciais.
- Pré-instalar e validar antes do build falha cedo com mensagem clara, em vez de depender do download implícito do AGP durante `:jni:configureCMakeRelWithDebInfo[arm64-v8a]`.
- Manter `SKE_KEYSTORE_*` e `apksigner verify --print-certs` intactos; nenhum segredo ou keystore foi exposto.
-Não alterar `android/gradle.properties`: o aviso do Kotlin plugin é apenas `WARNING`, não causa o `ZipException`.

## Testes executados
- `python3 -c 'import yaml, ... yaml.safe_load(...)'` em `.github/workflows/build_apk.yml`: `YAML OK`.
- Extração do bloco `Prepare Android CMake` + `bash -n`: `Shell OK`.
- `git diff --check`: sem erros.
- `"$HOME/flutter/bin/flutter" analyze --no-pub`: `No issues found! (ran in 67.4s)`.
- `gh auth status`: `You are not logged into any GitHub hosts`; não foi possível disparar/acompanhar o workflow daqui.

## Resultados
- Planejado: diagnosticar origem do ZIP corrompido e endurecer instalação do CMake no CI.
- Executado: workflow ajustado com limpeza, retry e validação de `cmake;3.22.1`.
- Testado: YAML, shell do step, diff e analyze locais.
- Validado: sintaxe local e ausência de mudanças Dart/Android.
- Pendente: commit/push autorizados e execução do GitHub Actions com `assembleRelease` verde.

## Evidências
- Erro do usuário: `ZipException: Archive is not a ZIP archive` ao tentar instalar `cmake;3.22.1` em `:jni:configureCMakeRelWithDebInfo[arm64-v8a]`.
- Antes: etapa `Build APK` chamava diretamente `flutter build apk --release` sem preparação do CMake.
- Depois (diff):

```diff
diff --git a/.github/workflows/build_apk.yml b/.github/workflows/build_apk.yml
@@ -5,6 +5,8 @@ on:
 jobs:
   build:
     runs-on: ubuntu-latest
+    env:
+      ANDROID_CMAKE_VERSION: '3.22.1'
     steps:
       - uses: actions/checkout@v4
       - uses: actions/setup-java@v4
@@ -15,6 +17,45 @@ jobs:
         with:
           channel: 'stable'
           cache: true
+      - name: Prepare Android CMake
+        shell: bash
+        run: |
+          set -euo pipefail
+          if [ -z "${ANDROID_HOME:-}" ]; then
+            export ANDROID_HOME="${ANDROID_SDK_ROOT:-}"
+          fi
+          if [ -z "${ANDROID_HOME:-}" ]; then
+            echo "::error::ANDROID_HOME/ANDROID_SDK_ROOT não definidos."
+            exit 1
+          fi
+          CMAKE_VERSION="$ANDROID_CMAKE_VERSION"
+          CMAKE_DIR="$ANDROID_HOME/cmake/$CMAKE_VERSION"
+          SDKMANAGER="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
+          if [ ! -x "$SDKMANAGER" ]; then
+            SDKMANAGER="$(command -v sdkmanager || true)"
+          fi
+          if [ -z "$SDKMANAGER" ] || [ ! -x "$SDKMANAGER" ]; then
+            echo "::error::sdkmanager não encontrado em $ANDROID_HOME."
+            exit 1
+          fi
+
+          for attempt in 1 2 3; do
+            echo "Installing cmake;$CMAKE_VERSION (attempt $attempt)"
+            rm -rf "$CMAKE_DIR" "$ANDROID_HOME/.temp"
+            set +o pipefail
+            yes | "$SDKMANAGER" --sdk_root="$ANDROID_HOME" --install "cmake;$CMAKE_VERSION"
+            set -o pipefail
+            if [ -x "$CMAKE_DIR/bin/cmake" ] &&
+              "$CMAKE_DIR/bin/cmake" --version | grep -q "cmake version $CMAKE_VERSION"; then
+              "$CMAKE_DIR/bin/cmake" --version
+              exit 0
+            fi
+            echo "::warning::Instalação de cmake;$CMAKE_VERSION não validou; tentando limpeza/retry."
+            sleep 5
+          done
+
+          echo "::error::Falha ao instalar/validar cmake;$CMAKE_VERSION em $CMAKE_DIR."
+          exit 1
       - name: Install dependencies
         run: flutter pub get
       - name: Run tests
         run: flutter test
```

## Problemas encontrados
- Download/descompactação do pacote `cmake;3.22.1` corrompido no runner (`Archive is not a ZIP archive`).
- O workflow não tinha verificação explícita nem retry limpo para instalação de CMake.
- `gh` sem login neste ambiente, bloqueando disparo/acompanhamento remoto.
- `8_Build APK.txt` não está versionado nem foi encontrado no workspace; diagnóstico baseado no trecho fornecido.

## Riscos
- A etapa extra aumenta alguns segundos o tempo do job.
- Se o espelho `dl.google.com` devolver novamente um arquivo inválido nas 3 tentativas, o job falha antes do build com erro explícito (melhor que falha opaca no CMake).
- `rm -rf "$ANDROID_HOME/.temp"` afeta apenas o runner descartável; não há risco para o repositório ou keystore.

## Pendências
- Autorização para commit/push do workflow e do relatório.
- Execução do workflow no GitHub Actions e confirmação de `assembleRelease`/artifact `app-release`.
- Se falhar novamente, anexar o log completo da etapa **Prepare Android CMake** e do `:jni:configureCMakeRelWithDebInfo[arm64-v8a]`.

## Próximas ações
1. Com autorização: commitar apenas `.github/workflows/build_apk.yml` e este relatório, fazer push sem force.
2. Disparar/acompanhar `Build Android APK` no GitHub e registrar conclusão/HEAD.
3. Se o ZIP corrompido persistir, substituir a instalação por download com verificação de checksum ou trocar a imagem do runner; sempre sem mexer na S8.5.
