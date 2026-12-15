# 31 — S8.2.1: refinos da Estrutura vistos no aparelho

- **Data/Hora (UTC):** 2026-12-14
- **Branch/HEAD de partida:** main @ `4b65c933eade8d450cb2723a6af173e44d8928d4` (working tree limpo)
- **Escopo:** corrigir 4 defeitos visuais/de fluxo vistos no aparelho no S8.1/S8.2 (chip de tipo ilegível, aviso vazando entre telas, linha técnica do andar, contagem do hub desatualizada). Sem schema, backup, dependências ou geometria da vista de fora.

## Entregue

### Commit 1 — refinos + testes (`10b343f`)

1. **Chip de tipo ilegível (`create_structure_dialog`)**
   - Causa: `ChoiceChip` selecionado usava o estilo padrão do tema com texto/contraste insuficiente sobre o dourado.
   - Correção no tema isekai (`lib/theme/isekai_theme.dart`): `ChipThemeData` passou a definir `selectedColor: IsekaiColors.gold`, `secondaryLabelStyle` com `color: IsekaiColors.background` e peso forte, `checkmarkColor` escuro. O não selecionado mantém `labelStyle` dourado claro e borda dourada sobre fundo escuro.
   - Chips encontrados no app (varredura por `ChoiceChip/ActionChip/FilterChip/Chip(`):
     - `lib/screens/scene_list_screen.dart:303` — `ChoiceChip` de tipo da estrutura (Prédio/Cidade/Planeta/Outro). Era o caso com estado selecionado ilegível; corrigido pelo tema.
     - `lib/screens/scene_list_screen.dart:182` — `ActionChip` de presets no diálogo “Novo ambiente construído”. Sem estado selecionado; usa `labelStyle` claro sobre superfície escura, legível.
     - `lib/screens/room_screen.dart:1564` — `ActionChip` de presets no diálogo de medidas do molde (`RoomScreen`). Sem estado selecionado; legível.
     - Nenhum `FilterChip`/`Chip` com seleção encontrado.

2. **Aviso `[ ... ]` vazando entre telas**
   - Causa: `showIsekaiMessage` apenas mostrava um `SnackBar` flutuante no `ScaffoldMessenger`; ele não era descartado ao navegar para outra rota.
   - Correção: `showIsekaiMessage` registra um `RouteAware` na rota atual (`PageRoute`) via `isekaiRouteObserver`. Em `didPushNext` ou `didPop` da rota emissora, o snackbar é escondido (`hideCurrentSnackBar`). A inscrição é removida quando o snackbar fecha.
   - `MaterialApp` passou a registrar `navigatorObservers: [isekaiRouteObserver]`.
   - Comportamento preservado: avisos emitidos na tela de destino (contexto da rota nova) não são afetados pela rota anterior; avisos sem navegação (ex.: validação/“Destino não encontrado”) continuam visíveis até fechar/timeout.

3. **Linha do andar (`StructureScreen`)**
   - Resumo: `0 andar(es)` → `0 andares`/`1 andar`/`N andares` (singular/plural correto), com `maxLines`/ellipsis.
   - Lista: `Andar N • L × P × A m` (N de baixo para cima, começando em 1). Removido o `y` técnico.
   - Bloco com `label`: label vira título; nome do ambiente vira subtítulo; linha de medidas continua `Andar N • ...`.
   - Folha da vista externa: mesma linha sem `y`, com ellipsis.

4. **Contagem do hub desatualizada**
   - O hub já recarregava após `await Navigator.push(...)` ao abrir estrutura e ao abrir ambiente (`_openStructure`/`_openEnvironment`). O reload foi mantido; o teste confirma a contagem atualizada ao voltar da estrutura após adicionar andar (`Prédio • 1 andar`).

## Testes

Executados em partes com `~/flutter/bin/flutter test --no-pub` (havia 2 processos `flutter_tester` órfãos no ambiente; os comandos completaram normalmente):

- `test/widget_test.dart`: **30** testes passando (27 anteriores + 3 novos).
- DB/backup: `test/database_test.dart test/database_migration_test.dart test/database_v7_test.dart test/database_v8_migration_test.dart test/database_v9_migration_test.dart test/database_structures_test.dart test/backup_service_test.dart test/import_service_test.dart`: **57** testes passando.
- Puros/gráficos: `test/face_orientation_test.dart test/face_texture_test.dart test/ground_plane_test.dart test/perspective_guides_test.dart test/portal_environment_test.dart test/room_screen_test.dart test/viewer_ground_test.dart test/walk_mode_test.dart test/orbit_camera_test.dart test/outer_faces_test.dart`: **75** testes passando.
- **Total: 162 testes passando.**

`flutter analyze --no-pub`: **No issues found!**

## Primeira falha exata

Durante o Commit 1, ao rodar `test/widget_test.dart`:

```text
Expected: exactly one matching candidate
  Actual: _TextContainingWidgetFinder:<Found 0 widgets with text containing Andar 1 • 4 × 4 × 2,8 m: []>
   Which: means none were found but one was expected
#4      main.<anonymous closure> (file:///.../test/widget_test.dart:1010:5)
The test description was:
  estrutura empilha, reordena, renomeia e remove andares
```

Causa: a expectativa nova do teste usava `4 × 4 × 2,8 m`, mas o fixture do teste cria a Sala com `5 × 6 × 2,8 m`. Ajuste: expectativa alinhada ao fixture (`Andar 1 • 5 × 6 × 2,8 m`). Os testes novos de aviso/chip/hub também precisaram de ajustes de setup (contexto de rota real para o `RouteObserver` e espera por DB sem `pumpAndSettle` onde havia animação/DB).

## Arquivos alterados

- `lib/theme/isekai_theme.dart` — tema de chips selecionados + `showIsekaiMessage` com descarte por rota.
- `lib/main.dart` — registra `isekaiRouteObserver`.
- `lib/screens/structure_screen.dart` — pluralização de andares e linha `Andar N • medidas` sem `y`.
- `test/widget_test.dart` — 3 testes novos + expectativa do teste de estrutura atualizada.
- `ROADMAP.md` — S8.2.1 marcado como concluído.
- `docs/reports/ciclo-02/31-s8-2-1-refinos-estrutura.md` — este relatório.

## Fora de escopo

- Vista de fora (S8.2), novas formas (S8.3), mover blocos livremente (S8.4), escala (S8.5).
- Sem mudança de schema/backup/dependências.
