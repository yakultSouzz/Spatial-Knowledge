# Relatório 49 — S10.2: aninhamento estrutura/planeta/portal (Opção A)

**Data:** 2026-12-24
**Ciclo:** 02
**Marco:** S10.2
**Estado:** entregue localmente (Opção A aprovada); push/CI não conferido (`gh` sem login); validação visual em aparelho físico pendente

## Diagnóstico da retomada (interrupção por queda de internet)

- `git status -sb` no início da retomada: `## main...origin/main [ahead 2]`; sem stash.
- `git log --oneline -8`: `ea60f8f` (UI de vínculo/navegação) e `98c5be8` (schema v15/backup v11) já estavam commitados localmente sobre `9718720` (S10.1); nada publicado ainda.
- Alterações locais não commitadas: testes (`test/backup_service_test.dart`, `test/import_service_test.dart`, `test/database_v14_migration_test.dart`, `test/nested_structure_test.dart`), documentação (`ARCHITECTURE.md`, `HANDOFF.md`, `PROJECT_STATUS.md`, `ROADMAP.md`, `docs/IDEIAS.md`) e este relatório 49. Nenhum trabalho foi descartado.
- Classificação da retomada:
  1. **Feito:** schema v15 com checagem `sqlite_master`/`PRAGMA table_info` antes dos `ALTER TABLE`, modelo `StructureBlock` com `linkKind`/`linkedStructureId`/`clearLink` e backup/importação v11 (v1–v11 aceita, v12+ rejeitada, vínculo inválido limpo com aviso), nos commits `98c5be8` e `ea60f8f`.
  2. **Feito:** UI em `StructureScreen` com `block_link_kind_selector`, seletor de alvo sem auto-vínculo, limpeza na exclusão da estrutura-alvo, `structure_open_link_button` e `Navigator.push` preservando câmera/seleção/pose de origem (commit `ea60f8f`).
  3. **Parcial (não commitado):** testes novos/editados presentes e executados em partes com resultados verdes; faltava apenas o commit de testes/docs.
  4. **Parcial (não commitado):** documentação e relatório 49 já escritos; faltava inserir este diagnóstico, rodar a verificação final e commitar/publicar.

## Contexto e decisão

- S10.1 concluída e publicada em `origin/main` (`9718720`), com CI verde e validação em aparelho físico informadas pelo usuário no início do S10.2.
- O relatório 48 deixou o aninhamento bloqueado até aprovação Nível 2. O usuário aprovou a **Opção A**: colunas aditivas em `structure_blocks`, schema **v15** e backup **v11**.
- Escopo mantido: não iniciar Passo B nem Passo C.

## Implementação

### Schema v15 e modelo

- `structure_blocks` ganha `link_kind TEXT` (`structure`, `planet`, `portal` ou nulo) e `linked_structure_id INTEGER` (referência lógica a `structures.id`, sem FK).
- `DatabaseHelper` está na versão **15** nas três aberturas de banco. A migração `oldVersion < 15` consulta `sqlite_master` e `PRAGMA table_info` antes de adicionar as colunas, preservando bancos/fixtures antigos.
- `StructureBlock` expõe `linkKind`, `linkedStructureId`, `fromMap`, `toMap` e `copyWith`, incluindo `clearLink`; `structureBlockLinkKinds` restringe os valores válidos.
- Excluir uma estrutura limpa `link_kind`/`linked_structure_id` dos blocos de outras estruturas que apontavam para ela, na mesma transação da exclusão dos próprios blocos.

### Backup e importação

- Exportação JSON passa a **v11** e inclui `link_kind` e `linked_structure_id` em `structureBlocks`.
- `ImportService` aceita **v1–v11** e rejeita **v12+** com `Versão de backup incompatível`.
- Em v1–v10 os dois campos ausentes viram nulos. Em qualquer versão, `link_kind` inválido, par incompleto ou `linked_structure_id` inexistente limpa ambos os campos e adiciona aviso `$n vínculo(s) de bloco inválido(s) — vínculo limpo.`, sem rejeitar o arquivo.

### UI e navegação (`StructureScreen`)

- O formulário de forma decorativa ganha a seção **Vínculo** com `block_link_kind_selector` (Nenhum/Estrutura/Planeta/Portal) e `block_link_target_selector` (estruturas existentes, exceto a atual).
- A lista de estruturas é carregada em `_prepare` e mantida em cache, mantendo o formulário síncrono e evitando regressão de timing em testes de fluxo.
- A folha do bloco mostra o vínculo quando presente e oferece `structure_open_link_button` (44 dp; label `Entrar` para portal e `Abrir vínculo` nos demais) quando o alvo existe.
- Tocar abre `StructureScreen(structureId: alvo)` via `Navigator.push`; ao voltar, a origem chama `_reload()` e mantém câmera orbital, seleção e pose de `WalkPoseSession` preservadas pela rota ainda montada.
- Auto-vínculo direto é bloqueado pela lista que exclui a estrutura atual; ciclos indiretos entre estruturas não são impedidos nesta entrega.

## Testes e validação

- **Análise estática:** `~/flutter/bin/flutter analyze --no-pub` → `No issues found! (ran in 101.4s na verificação final da retomada; 88.6s na rodada anterior).`
- **`git diff --check`:** limpo.
- **Testes em partes (Termux, `--concurrency=1`):**
  - `test/database_v14_migration_test.dart`: **1** verde (v14→v15, colunas, preservação de dados, vínculo e `clearLink`).
  - `test/nested_structure_test.dart`: **2** verdes (teste puro de limpeza de vínculo ao excluir o alvo e fluxo widget em 360×640: vincular → abrir → voltar preservando câmera/seleção, sem overflow).
  - `test/backup_service_test.dart`: **11** verdes (inclui round-trip v11 com vínculo).
  - `test/import_service_test.dart`: **40** verdes (inclui `T38` v10 sem vínculo nulo, `T39` v11 válido, `T40` vínculos inválidos limpos com aviso e `T31` rejeitando v12).
  - `test/build_mode_test.dart`: **13** verdes.
  - `test/walk_mode_test.dart`: **7** verdes.
  - `test/door_flow_test.dart`: **14** verdes.
  - `test/prefabs_test.dart`: **6** verdes.
  - `test/widget_test.dart`: **41** verdes.
- Expectativas antigas de `user_version` foram atualizadas para 15 e as de versão exportada para 11 nos testes de migração/backup/importação.

## Commits

- `98c5be8` — `S10.2: schema v15 e backup v11 (link_kind e linked_structure_id)`.
- `ea60f8f` — `S10.2: UI de vinculo e navegacao para estrutura aninhada`.
- Commit de testes, docs e deste relatório 49.

## Documentos atualizados

- `ARCHITECTURE.md`: schema v15, backup/importação v11, seção S10.2 e descrições de exclusão/UI.
- `PROJECT_STATUS.md`: S10.2 entregue, schema/backup, testes e próximo passo (Passo B).
- `HANDOFF.md`: estado atual, análise, pendências, próximos passos e reports 32–49.
- `ROADMAP.md`: S10.2 marcada como feita (Passo B/C pendentes).
- `docs/IDEIAS.md`: registro da Opção A aprovada e entregue.
- Este relatório 49.

## Não verificado / limites

- Validação visual em aparelho físico da S10.2 (seção Vínculo, dropdown de alvo, botão Abrir vínculo/Entrar e navegação para estrutura aninhada com retorno preservando câmera/seleção/pose) não realizada.
- CI do push da S10.2: **não conferido** (`gh` sem login neste ambiente).
- Ciclos indiretos de vínculo não são bloqueados; a integridade referencial é lógica, mantida por limpeza na exclusão e na importação.
- Passo B e Passo C não foram iniciados.
