# 17 — Tema isekai e hub unificado de lugares (passo A)

- **Data/Hora (UTC):** 2026-12-08 14:34 UTC
- **Branch/HEAD de partida:** main @ 3367e0a
- **Escopo:** aparência e organização da lista inicial. Sem mudança de banco, dependências, build ou desenho interno das telas de andar.

## Comportamento entregue

- **Tema central** (`lib/theme/isekai_theme.dart`): paleta azul-noite (`#0A1020` de fundo, superfícies `#121A2E`/`#1A2440`), dourado (`#D8B65A`/`#E8D49A`) como destaque, texto claro suave (`#EDE7D8`) e vermelho-vinho (`#9E3B4B`) para erro. Aplicado no `MaterialApp` via `buildIsekaiTheme()`.
- **Títulos serifados** (`fontFamily: 'serif'`, fonte do sistema) em AppBar, títulos de diálogo, nomes de cartões e opções. Texto corrido continua na fonte padrão.
- **Cartão de lugar** (`IsekaiPlaceCard`): janela de status com borda dourada fina, cantos arredondados, ícone em moldura dourada (`IsekaiIconFrame`), nome em serifa, linha de detalhe e chevron. Mesmo cartão para foto e ambiente construído.
- **Hub unificado** (`SceneListScreen`): uma lista só. Ícones da mesma família: `Icons.photo_camera` para "lugar com foto" e `Icons.meeting_room` para "lugar construído". Detalhe: medidas do ambiente (fallback `3 × 3 × 2,7 m`) ou `Cena com foto`. O caminho do arquivo nunca aparece.
- **Vocabulário:** AppBar mantém o nome do mundo (`Universo Mental`) com tooltip "Mundo atual"; cabeçalho da lista "Lugares"; mapa como "Mapa-múndi".
- **AppBar enxuta:** só o Mapa-múndi fica visível; Exportar e Importar backup foram para o menu overflow (⋮) com rótulos escritos e mesmas `Key`s.
- **Criar lugar:** o FAB `+` abre a folha "Novo lugar" com "Cena com foto" e "Ambiente construído" (descrições). Cada opção abre o fluxo existente. A opção de ambiente mantém a `Key` `add_environment_button`.
- **Estado vazio:** `Nenhum lugar neste mundo ainda` + `Crie seu primeiro lugar para começar a construir seu mundo.` + botão "Criar primeiro lugar" abrindo a mesma folha.
- **Avisos do sistema:** `showIsekaiMessage` usa `SnackBar` estilizado no formato `[Lugar criado]`, `[Lugar renomeado]`, `[Lugar excluído]`, `[Backup exportado]`, `[Universo substituído]`. Diálogos herdam o tema (sem fundo cinza solto).
- **Telas existentes:** `RoomScreen`, `SceneViewer` e `UniverseMapScreen` herdam o tema. No `SceneViewer` removi o fundo preto fixo da AppBar e fundos cinza fixos de diálogos; no mapa, idem. O desenho/pintura (sala, cena, grafo) não foi alterado.

## Escolhas e correções

- **Ícones:** `photo_camera` e `meeting_room`, ambos preenchidos e de peso semelhante, dentro da mesma moldura dourada.
- **Paleta:** mantida a sugerida com ajuste fino de contraste; texto principal `#EDE7D8` e mutado `#A9B0C3` sobre fundo escuro.
- **Contagem de memórias:** não exibida. Não havia função barata por lugar (só `getAllMemories`); evitei consulta N+1 e mantive apenas o tipo/detalhe.
- **Cantos:** usei cantos arredondados (a opção "chanfrado" era alternativa).
- **Sem fontes em arquivo e sem novas dependências.**
- **Correção de testes:** o teste de backup passou a abrir o menu overflow antes de procurar as opções; o estado vazio agora testa a folha "Novo lugar" antes do diálogo de foto; textos de exclusão e aviso atualizados para o vocabulário "lugar".

## Fora de escopo (próximos passos)

- Pastas/mundos, links entre memórias, busca e grafo (passos B e C).
- Névoa no mapa, nível/XP e animações elaboradas.
- Mudança de schema, formato de backup ou dependências.

## Validação

- `flutter analyze`: 0 issues.
- Testes em partes: `test/widget_test.dart` = 18 passando; `database + import + perspective + room` = 30 passando. Total 48.

## Testes adicionados/atualizados

- Hub: foto e ambiente aparecem na mesma lista com o mesmo cartão.
- Ambiente mostra medidas; foto mostra `Cena com foto` e não o caminho do arquivo.
- FAB abre a folha "Novo lugar" com as duas opções.
- Estado vazio com o texto novo e abertura da folha.
- Mapa com o rótulo "Mapa-múndi".
- Backup no menu overflow.
- Exclusão e avisos no vocabulário "lugar".
