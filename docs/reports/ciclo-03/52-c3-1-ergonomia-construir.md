# Relatório 52 — C3.1: Ergonomia do Modo Construir (sem alterar schema)

**Data:** 2026-12-28
**Ciclo:** 03
**Marco:** C3.1
**Estado:** concluído (schema SQLite v17 e backup `.zip` v13 preservados)

## Fase 0 — Diagnóstico da retomada

- `git status -sb`: `## main...origin/main` (sem commits `ahead`).
- `git status --short`: três arquivos modificados e não commitados:
  - `lib/screens/structure_screen.dart`
  - `lib/widgets/structure_3d_view.dart`
  - `test/build_mode_test.dart`
- `git log --oneline -8`: topo em `466c26a Passo C: docs e relatorio 51`, seguido de `99de949`, `54ee1f7`, `9cac336`, `ad69684`, `014db0c`, `ea60f8f`, `98c5be8`.
- `git stash list`: vazio.
- `docs/reports/ciclo-03/`: não existia; o relatório 52 ainda não tinha sido criado (os relatórios 50 e 51 estão em `docs/reports/ciclo-02/`).

Classificação dos itens do C3.1 antes da retomada:

1. **Grade ajustável em memória — parcial:** presets `0,25/0,5/1,0 m` (padrão `0,5 m`), label do `move_pad` e snap do arrasto direto já estavam implementados, mas `_buildGrid` também estava sendo passado ao encaixe por face (`planBlockPlacement`/`snapNewBlock` em andar/forma/mesmo tamanho e duplicar), alterando o que o escopo manda preservar. A pilha de desfazer/refazer já permanecia com máximo de 30.
2. **Régua e medidas visuais compactas — parcial:** `structure_measure_ruler` já mostrava `L × P × A`, posição/grade e deslocamento com `ΔX`/`ΔZ`, e `build_grid_button`/`build_direct_drag_toggle` já tinham 44 dp; faltavam a verificação final de regressões e documentação.
3. **Arrastar bloco diretamente na vista — parcial:** arrasto com hit-test na face selecionada, projeção no plano X/Z, snap, bloqueio de sobreposição, preview em memória, undo/redo e limpeza de estado já existiam; faltava salvaguarda para o gesto com dois dedos (evitar conflito com órbita/pinça) e verificação explícita do botão Enquadrar após o arrasto.
4. **Testes e documentação — parcial:** quatro testes novos em `test/build_mode_test.dart` já passavam (17 no total), mas as regressões listadas ainda não haviam sido rodadas nesta retomada e `ARCHITECTURE.md`, `PROJECT_STATUS.md`, `HANDOFF.md`, `ROADMAP.md`, `docs/IDEIAS.md` e este relatório 52 não estavam atualizados.

## Finalização realizada nesta retomada

- Removido o repasse de `_buildGrid` ao encaixe por face: `planBlockPlacement`/`snapNewBlock` em adicionar andar, adicionar forma, adicionar mesmo tamanho e duplicar voltaram à grade padrão de 0,5 m. A grade ajustável fica restrita ao passo do `move_pad` e ao snap X/Z do arrasto direto.
- Adicionada salvaguarda multitoque em `Structure3DView`: o arrasto direto só inicia com um ponteiro (`details.pointerCount <= 1`) e, se um segundo dedo entrar durante o arrasto, o preview é cancelado via `onDragSelectedCancel` (estado limpo na `StructureScreen`) e o gesto segue para a órbita.
- Teste de face no modo Construir passou a selecionar grade `1,0 m` antes de tocar a face leste e continua esperando o bloco em `x = 3,5` (encaixe por face inalterado).
- Teste de arrasto direto passou a acionar `structure_reset_camera` (Enquadrar) após o refazer e conferir que o bloco permanece em `x = 1,5`.
- Documentação atualizada nos cinco arquivos de estado/arquitetura/ideias e criado este relatório em `docs/reports/ciclo-03/`.
- Nenhuma alteração de schema (permanece v17), backup (permanece v13), dependências ou chaves públicas existentes.

## Verificação

- `git diff --check`: limpo.
- `~/flutter/bin/flutter analyze --no-pub`: `No issues found! (ran in 74.0s)`.
- Testes em partes com `~/flutter/bin/flutter test --no-pub --concurrency=1` (a suíte completa em processo único não foi executada, conforme orientação para Termux):
  - `test/build_mode_test.dart`: 17 verdes (grade/passo, face snap inalterado com grade 1 m, régua/deslocamento, arrasto direto com snap/desfazer/refazer/Enquadrar, sobreposição e 360×640; `tester.takeException()` nulo).
  - `test/block_placement_test.dart`: 4 verdes.
  - `test/block_snap_test.dart`: 10 verdes.
  - `test/nested_structure_test.dart`: 2 verdes.
  - `test/prefabs_test.dart`: 6 verdes.
  - `test/walk_mode_test.dart`: 7 verdes.
  - `test/notes_routes_ui_test.dart`: 4 verdes.
  - `test/door_flow_test.dart`: 14 verdes.
  - `test/widget_test.dart`: 41 verdes.
- Schema/backup/migração não foram alterados em código nem executados nesta rodada (apenas testes de UI/geometria/regressão acima).

## O que não foi verificado

- **Aparelho físico:** validação visual e de toque real da grade ajustável, da régua/medidas em 360×640 e do arrasto direto (incluindo o cancelamento com dois dedos/órbita, feedback visual do preview, bloqueio por sobreposição, desfazer/refazer e Enquadrar) não foi realizada. A validação visual pendente de S8.5–S10.2, Passo B e Passo C também continua pendente.
- **CI:** não conferido (`gh` sem autenticação); o workflow do push do C3.1 não foi acompanhado.
