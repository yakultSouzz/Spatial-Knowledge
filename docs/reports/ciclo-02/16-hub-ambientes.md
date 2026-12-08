# 16 — Hub de ambientes (listar, criar, renomear, excluir)

- **Data/Hora (UTC):** 2026-12-08 01:55 UTC
- **Branch/HEAD de partida:** main @ f5e115e
- **Escopo:** o hub de cenas (`SceneListScreen`) passa a listar, criar, abrir, renomear e excluir ambientes (`scenes.type == 'environment'`), junto das cenas de imagem. O ícone de porta temporário foi removido.

## Comportamento entregue

- **Lista:** ambientes e cenas de imagem aparecem juntos. Ambiente usa `Icons.meeting_room`, mostra o nome e as medidas (ex.: `3 × 3 × 2,7 m`) no lugar da miniatura. Nunca tenta abrir `image_path` como foto; `image_path` vazio é aceito.
- **Abrir:** tocar num ambiente abre `RoomScreen(sceneId: id)`; cenas de imagem continuam abrindo `SceneViewer`.
- **Criar:** ação `add_environment_button` na AppBar (substitui o antigo atalho de porta). Diálogo pede nome e medidas, com presets Quarto/Garagem/Salão e sliders de largura, comprimento e altura. Nome vazio vira `Ambiente N` (N = quantidade atual de ambientes + 1). Cada criação gera um novo ambiente. `image_path` fica vazio.
- **Renomear/excluir:** toque longo num ambiente abre um menu com Renomear e Excluir. Excluir pede confirmação. Cenas de imagem mantêm o toque longo como exclusão, como antes.
- **Medidas nulas:** a exibição usa fallback 3 × 3 × 2,7 m; o `RoomScreen` já fazia o mesmo no carregamento.

## Escolhas e correções

- **Memórias órfãs:** antes, `deleteScene` apagava `scene_parts` mas deixava as `memories` referenciadas por `memory_id` órfãs. Agora, na mesma transação, as memórias ligadas às peças do ambiente são removidas **antes** das `scene_parts` (subconsulta em `scene_parts.memory_id`). Isso não muda o esquema nem a versão.
- **Mapa do universo:** ambientes **não são listados** (escolha mais simples e segura). O mapa filtra `type == 'environment'`. Portais vindos de cenas filtradas são ignorados pelo painter (checagem de posição nula já existente).
- **Destino de portais:** o dropdown de cena destino em `SceneViewer` passou a excluir ambientes (só cenas de imagem).
- **Backup:** exportação já incluía `type`/`width`/`depth`/`height` e `sceneParts`; a importação já aceitava. Correção pequena: a importação não aplica mais o placeholder de imagem nem conta "imagem ausente" para ambientes (que usam `image_path` vazio). Versão do arquivo inalterada (v2).
- **Singleton existente:** não é criado automaticamente ao abrir o app. O hub não chama `getOrCreateSingletonEnvironment`; o ambiente antigo, se existir, aparece normalmente na lista com o nome salvo.

## Fora de escopo

- Alterar o desenho/navegação interna do `RoomScreen` (apenas recebe `sceneId`).
- Schema, build, workflows, dependências.
- Warping e recortes (Fase 3).

## Validação

- `flutter analyze`: 0 issues.
- `flutter test`: 45 testes passando (43 anteriores + 1 banco + 1 widget).

## Testes adicionados

- `test/database_test.dart`: dois ambientes com medidas diferentes; listar; renomear; excluir um; o outro e suas peças permanecem; sem `scene_parts` nem memórias de peças órfãs.
- `test/widget_test.dart`: o hub mostra o ambiente com o texto das medidas e tocar nele abre o `RoomScreen`.
