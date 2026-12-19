# Relatório — S8.5.1 Ordem de desenho por face + refinos da gaveta

## Identificação

- **Data:** 2026-12-19
- **Ciclo:** 02
- **Branch:** `main`
- **Base:** `bd99cdd docs(report): registrar hash do refino S8.5`
- **Commit A:** `c1c754c S8.5.1: ordem de desenho por face (figura sobre bloco nao some)`
- **Commit B:** `S8.5.1: gaveta recolhivel, camera reenquadra, dica unica, roteiro` (hash no `git log`)
- **Escopo:** corrigir a ordem de desenho de figuras apoiadas sobre blocos e refinar gaveta/câmera/dica/campo do modo Construir, sem mudar schema (v11), backup (v7), banco ou dependências.

## Estado inicial

- `git status`: working tree limpo; branch `main` alinhada a `origin/main`.
- `git log -1`: `bd99cdd docs(report): registrar hash do refino S8.5`.
- O refino visual Nível 1 (relatório 37) já estava commitado em `8e7fe7f fix(ui): refino nivel 1 da interface S8.5` e teve o hash registrado em `bd99cdd`; portanto não houve commit novo só para ele.
- Todas as chaves públicas dos widgets foram mantidas; novas: apenas `drawer_handle` (e `draw_order.dart` como API de geometria interna).

## Commit A — causa confirmada do bug e correção

### Causa confirmada na leitura do código

- Em `lib/widgets/structure_3d_view.dart` (antes), `_paintItems` já ordenava cada face de caixa individualmente por `face.center.distanceTo(camera.position)`, mas:
  - cada forma decorativa não-caixa (cilindro/cone/esfera/plano) era um **único item** de pintura com profundidade calculada por `shapeBlockCenter(block)`;
  - todos os itens (faces de caixa + forma inteira) eram ordenados juntos por distância do centro ao ponto de câmera.
- Numa caixa larga com cilindro apoiado no topo, o centro do cilindro (`posY + sizeH/2`) fica mais alto que o centro da tampa (`posY + sizeH` da caixa). Em pitch baixo, a câmera fica próxima em altura do centro do cilindro, e a distância do centro do cilindro passa a ser **maior** que a distância do centro da tampa. O cilindro era pintado primeiro e a tampa, depois, cobria a figura.
- A hipótese de "ordenação por bloco" foi parcialmente confirmada: caixas já eram por face, mas as formas eram por bloco inteiro. O teste de geometria reproduziu a falha antes da correção em `yaw=0.0 pitch=2.0`: `Expected: a value greater than <24> / Actual: <0>` (triângulo do cilindro no índice 0 antes da tampa no índice 24).

### Correção

- Novo `lib/geometry/draw_order.dart`:
  - `orderStructurePrimitives` gera primitivos de **face** de caixa e de **triângulo** de forma, mantendo filtro de piso, culling de faces/triângulos traseiros e checagem de projeção no plano próximo.
  - profundidade de cada primitivo = média dos vértices no espaço da câmera (`camera.viewPoint(p).z`), do mais distante para o mais próximo.
  - desempate estável: empates dentro de `1e-5` usam relação de apoio (`_restsOn`: bloco apoiado a `1e-4` do topo do de baixo com sobreposição horizontal) para desenhar o apoiado depois do bloco de baixo; demais empates preservam a ordem de geração.
- `lib/widgets/structure_3d_view.dart`: painter passa a usar `orderStructurePrimitives`; triângulos consecutivos da mesma forma são agrupados numa chamada `_shape` (mesmo `drawVertices`, `ImageShader`, UV, sombreamento, bordas, seleção e highlight). Hit-test, culling, recorte no plano próximo, texturas e grade ciano não foram alterados.
- `test/draw_order_test.dart`: caixa larga 8×8×3 com cilindro 2×2×3 apoiado em `y=3`, câmeras em yaw 0–330° (passo 30°) e pitch 2° e 60°, verificando que todo triângulo frontal do cilindro cuja projeção toca a tampa é desenhado depois da tampa.

## Commit B — refinos da gaveta e do Construir

1. **Câmera reenquadra com a gaveta:** `_cameraMovedManually` registra gestos do usuário (`onCameraChanged`); mudanças de viewport (abrir/fechar/recolher a gaveta, tamanho inicial) chamam `fitTo` com o tamanho real da área visível acima da gaveta apenas se a câmera não foi movida manualmente. `Enquadrar` (`structure_reset_camera`) refaz o fit com os limites atuais dos blocos e limpa a marca. `_prepare` também usa o viewport atual e reenquadra no reload enquanto não houver movimento manual.
2. **Gaveta recolhível por arrasto:** `drawer_handle` novo (gesto vertical); arrastar para baixo recolhe para 80 dp (só alça + `drawer_add_button`), arrastar para cima reabre para 236 dp. Estado `_drawerCollapsed` em memória, não persistido. Chaves preservadas: `build_mode_drawer`, `drawer_add_button`, `move_pad`, `move_step_*`, `drawer_edit_selected_button`, `drawer_remove_selected_button`, `structure_duplicate_selected_button`.
3. **Dica única:** as duas linhas soltas (`[Toque numa face para construir]` e `[Selecione um bloco para mover]`) saíram da gaveta. Novo chip no topo da cena mantém a chave `build_mode_hint`: sem seleção mostra `Toque numa face para construir`; com bloco selecionado mostra `Bloco selecionado • use o cruzeiro para mover`.
4. **Campo "Prof.":** label do campo `shape_size_d` passa de `Profundidade` para `Prof.` (e `Prof. (ign.)` para plano), sem truncar `Largura`, `Altura` e `Prof.`; keys `shape_size_*` preservadas.
5. **Roteiro nos documentos:** `HANDOFF.md` e `PROJECT_STATUS.md` (e alinhamento em `ROADMAP.md`, `ARCHITECTURE.md`, `docs/IDEIAS.md`) passam a registrar a ordem combinada: S9.1 biblioteca de recortes e objetos soltos na sala (grade 2.5D aditiva, aba "Objetos", schema v12/backup v8); S9.2 modo Explorar com cartão de memória e âncoras Loci; S9.3 mundo contínuo interior/exterior; S9.4 gavetas inferiores e carrossel de salas; depois prefabs, estrutura dentro de estrutura/planeta/portal, Passo B (mundos e pastas) e Passo C (notas, busca, grafo, rota numerada).
6. **Testes:** novos testes em `test/build_mode_test.dart` para:
   - tocar face e adicionar caixa com a gaveta aberta (teste existente) e com a gaveta recolhida por arrasto;
   - enquadramento com gaveta aberta mantendo os 8 cantos do bloco dentro da área visível;
   - chip de dica mudando ao selecionar e deselecionar;
   - câmera movida manualmente não sendo reenquadrada pela gaveta (e `Enquadrar` reenquadrando depois).
   - `test/widget_test.dart`: novos asserts para `Largura`, `Prof.`, `Altura` e ausência de `Profundidade`; teste existente de 360×640 com gaveta aberta e bloco selecionado continua verificando ausência de exceção/overflow. O teste de arrastar/reenquadrar foi atualizado para simular pinch (mudança de distância) antes de `Enquadrar`, pois o fit automático agora deixa a câmera já enquadrada ao abrir a tela.
   - Não havia expectativa literal das duas linhas antigas nos testes; apenas a chave `build_mode_hint` era testada.

## Arquivos modificados/criados

- `lib/geometry/draw_order.dart` (novo)
- `lib/widgets/structure_3d_view.dart`
- `test/draw_order_test.dart` (novo)
- `lib/screens/structure_screen.dart`
- `test/build_mode_test.dart`
- `test/widget_test.dart`
- `HANDOFF.md`
- `PROJECT_STATUS.md`
- `ROADMAP.md`
- `ARCHITECTURE.md`
- `docs/IDEIAS.md`
- `docs/reports/ciclo-02/38-s8-5-1-ordem-de-desenho-e-gaveta.md` (novo)

## Testes executados e resultados literais

- `git diff --check` (antes dos commits): sem saída; exit code 0.
- `~/flutter/bin/flutter analyze --no-pub`: `Analyzing Spatial-Knowledge...` / `No issues found! (ran in 58.9s)`.
- Geometria (`test/draw_order_test.dart`, `test/outer_faces_test.dart`, `test/shape_meshes_test.dart`, `test/orbit_camera_test.dart`, `test/block_snap_test.dart`): `00:07 +28: All tests passed!`.
- `test/build_mode_test.dart`: `01:24 +11: All tests passed!`.
- `test/widget_test.dart`: `03:51 +40: All tests passed!`.
- Banco (`test/database_migration_test.dart`, `test/database_structures_test.dart`, `test/database_test.dart`, `test/database_v10_migration_test.dart`, `test/database_v7_test.dart`, `test/database_v8_migration_test.dart`, `test/database_v9_migration_test.dart`): `00:43 +23: All tests passed!`.
- Backup/importação (`test/backup_service_test.dart`, `test/import_service_test.dart`): `00:22 +42: All tests passed!`.
- Antes da correção do teste de câmera, a primeira execução de `widget_test.dart` falhou em `arrastar gira a câmera e reenquadrar ajusta a distância` com `Expected: not a numeric value within <0.000001> of <11.680653862975284> / Actual: <11.680653862975284>` porque o fit automático já estava correto; o teste foi atualizado para simular zoom por pinch e a suíte foi reexecutada verde (40 testes).

## O que não foi verificado

- Aparelho Android real: toque, arrasto da gaveta, refit visual em diferentes telas, cores, texturas/ordem de desenho em ângulos reais e desempenho de ordenação por triângulo.
- CI do GitHub Actions após o push destes commits: será conferido após o push normal; não estava concluído no momento da escrita deste relatório.
- Suíte completa em uma única execução (não executada por travar no Termux; testes foram rodados em partes conforme instrução).
- Build release Android da S8.5.1 (o build CI só valida após o push).

## Riscos e próximos passos

- Ordenação do painter agora é por primitivo sem estrutura espacial; cenas com muitas formas triangulares (ex.: muitas esferas) aumentam o custo de ordenação e desenho. O agrupamento de triângulos consecutivos da mesma forma mitigar chamadas extras de `drawVertices`.
- Em empates muito próximos de profundidade, o desempate por apoio resolve blocos empilhados; faces coplanares não apoiadas usam ordem estável de geração, sem promessa de ordem geométrica global.
- Validar S8.5/S8.5.1 no aparelho real.
- S9.1 não foi iniciado, conforme instrução; próximo marco é biblioteca de recortes e objetos soltos na sala (grade 2.5D aditiva, aba "Objetos", schema v12/backup v8).
