# Task 12 - Portais e Navegação Imagem-dentro-de-Imagem

## Resumo
Implementada navegação por portais entre cenas no SKE. Hotspots agora suportam `targetSceneId`; ao tocar em um portal, o app busca a cena destino e empilha um novo `SceneViewer`, criando o efeito imagem-dentro-de-imagem.

## Alterações

- `lib/models/hotspot.dart`
  - Adicionado `int? targetSceneId`.
  - `toMap()` e `fromMap()` passaram a persistir/ler `targetSceneId`.
  - Coluna mantida como `targetSceneId` para aderir ao contrato da task; o schema existente continua majoritariamente snake_case e a divergência foi registrada.

- `lib/database/database_helper.dart`
  - DB elevado para `version: 2` em todas as aberturas.
  - Adicionado `onUpgrade`: para `oldVersion < 2`, executa `ALTER TABLE hotspots ADD COLUMN targetSceneId INTEGER`.
  - `onCreate` atualizado com `targetSceneId INTEGER` na tabela `hotspots`.
  - Adicionado `getSceneById(int sceneId)`.
  - `seedDatabase` tornou-se idempotente para expansão: mantém seed original quando vazio, preserva ajuste de imagem local para cena 1, garante Cena 2 “Cidade Flutuante” (`assets/cidade.jpg`) e garante hotspot portal na Cena 1 (`x=0.8, y=0.2`, `type='portal'`, `label='Portal para Cidade'`, `targetSceneId` da cena 2).

- `lib/screens/scene_viewer.dart`
  - `onTap` do hotspot agora roteia por tipo/comportamento: se houver `targetSceneId`, busca cena com `getSceneById` e faz `Navigator.push` para `SceneViewer(scene: targetScene)`; caso contrário, abre memória como antes.
  - Diálogo de criação de hotspot ganhou seletor de tipo (`Memória`/`Portal`).
  - Para portal, pede “ID da Cena de Destino”, valida título/ID/cena existente e cria hotspot sem associação de memória.
  - Para memória, fluxo existente preservado (cria memória + hotspot + associação).

- `pubspec.yaml`
  - Declarado `assets/cidade.jpg`.

- `assets/cidade.jpg`
  - Criado placeholder local copiando `assets/salar.jpg` para viabilizar seed/testes sem dependência de rede.

- `test/widget_test.dart`
  - Ajustado teste de criação de hotspot para considerar o portal seedado (ID dinâmico do novo hotspot).
  - Adicionado teste “SceneViewer navigates to another scene through portal hotspot”: abre cena 1, toca no portal, verifica Cena 2, volta e confirma Cena 1.

## Validação

- `flutter analyze`: sem issues.
- `flutter test`: todos os testes passando (5 testes no total, incluindo database_test).

## Observações

- Build local de APK segue inviável neste ambiente aarch64/PRoot por incompatibilidade de CMake/NDK x86_64; validação de release permanece pelo GitHub Actions.
- A navegação por portal usa pilha do Navigator; botão voltar retorna à cena anterior.
