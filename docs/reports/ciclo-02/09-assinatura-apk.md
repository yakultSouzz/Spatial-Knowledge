# 09 — Assinatura fixa do APK
- **Data/Hora (UTC):** 2026-12-07 11:59 UTC
- **Problema:** release assinado com chave de debug; atualização exigia desinstalar.
- **Solução:** keystore fixa em GitHub Secrets, restaurada em diretório temporário do runner.
- **Falha segura:** o CI para se os secrets estiverem ausentes.
- **Transição:** é preciso desinstalar uma última vez.
- **Validação:** `flutter analyze` = 0 issues; `flutter test` = 37/37 em partes (3 + 20 + 14). CI a confirmar (não validado localmente).
