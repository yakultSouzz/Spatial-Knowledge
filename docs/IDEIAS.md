# CORREÇÃO DE DIREÇÃO (dono do projeto, 07/12/2026)

A sala de 3 x 3 m era **só um exemplo** para validar o molde em que se anda. O objetivo real é a **capacidade de criar ambientes e mundos**, partindo do método de loci, e não uma sala fixa.

## O que o dono quer
- Começar com um **ambiente vazio** e ir **acrescentando peças**: uma parede, depois teto, chão, outros objetos dimensionais.
- Cada peça é só um **molde** (ex.: um vaso vazio não é um vaso, é a forma onde se coloca um recorte). Ao receber um recorte, a aparência muda.
- **Empilhar recortes e nós de informação** para montar o cenário que está na mente, tanto imaginado quanto real.
- Nada preso a uma sala: o mesmo sistema serve para quarto, salar, prédio, garagem, cidade ou lugares inventados.
- **Sem 3D real.** Cena congelada, como uma memória, com geometria.
- Recortes feitos de **qualquer imagem** (não só PNG), tirando o fundo ou escolhendo o que fica.
- Informação (memória) ligada às peças e aos recortes.

## Vocabulário combinado
- **Mundo:** conjunto de ambientes que o usuário constrói.
- **Ambiente:** espaço montado por peças.
- **Molde:** forma vazia com cor própria (parede, chão, teto, divisória, coluna, vaso, caixa e o que mais vier).
- **Recorte:** imagem preparada que veste um molde ou fica em cima dele (pode haver vários empilhados).
- **Memória:** informação ligada a uma peça ou a um recorte.

## Consequências para o projeto
- A sala de exemplo e suas medidas deixam de ser o centro: o ambiente começa vazio.
- Colunas e paredes já feitas são os primeiros moldes; faltam moldes volumétricos (caixa, cilindro/vaso) e planos soltos (parede, divisória).
- Salvar ambientes no banco precisa nascer genérico: lista de peças com tipo, posição, medidas, recorte opcional e memória opcional.
- Ainda em aberto: o ambiente começa com chão de tamanho definido ou como espaço sem limites?
- Ainda em aberto: como as peças se encaixam (grade, ímã nas paredes, livre).

# IDEIAS — registro para não perder

## Direção principal (dono do projeto)
O quarto em primeira pessoa é um **molde para construir qualquer ambiente**, como uma planta de construção já erguida no lugar.
- Cada peça (chão, parede, teto, coluna e o que mais for preciso) começa como um "quadro vazio", com uma cor própria.
- O usuário escolhe o tipo de peça (ex.: tipo de chão) e associa uma imagem; ao receber a imagem, a aparência muda.
- Deve servir para quarto, salar, prédio, garagem e outros ambientes.
- Fase atual: trabalhar no molde em que se anda. Fotos nas superfícies vêm depois.

## Experiência desejada (dono do projeto)
- Andar como num jogo 3D em primeira pessoa, arrastando como no scroll do celular.
- Ter controle do local, com medidas (ex.: quarto de 3 m x 3 m).
- Parecer 3D sem ser um modelo 3D: cena congelada, como uma memória, usando geometria.
- Recortes constroem o ambiente inteiro.
- Recortar qualquer imagem (não só PNG): tirar o fundo ou escolher o que fica.
- Tocar no próprio objeto para abrir a memória.
- Remover o efeito do giroscópio (a cena só se mexia ao mover o celular).

## Ideias anteriores já registradas
- Mesma memória acessível em ambientes diferentes.
- Portais entre cenas.
- Zoom fractal e contexto aninhado.
- Distorção de recortes (warping).
- Presets de céu/ar e água/superfície; perspectiva submarina.
- Colunas são colocadas pela planta vista de cima (implementado no protótipo).

## Sugestões ainda não decididas
- Trajeto ordenado (loci) e modo de recordação.
- Portas do quarto levando a outro cômodo ou a outro mundo.
- Revisão espaçada.

## Perguntas em aberto
- Como o usuário escolhe medidas e formato do ambiente?
- Como montar ambientes abertos (salar) com o mesmo molde das salas fechadas?
- Colunas e outras peças com volume: quais entram primeiro? (coluna já entra pela planta)
- Modo espaço sem limites: medidas nulas na cena; falta definir como o espaço cresce e como se limita o andar.

# VISÃO APROVADA — 08/12/2026 (passo A)

## Mundo como vault (estilo Obsidian)
- Vários mundos separados, cada um com **pastas aninhadas**; a separação é por pasta.
- Mover itens entre pastas, favoritos e recentes.
- Memórias como notas: título, texto, etiquetas, links `[[ ]]` e backlinks.
- Busca global.
- Mapa-múndi como visão em grafo.

## Lugar
- Conceito único: **foto** ou **construído**.
- Portais entre qualquer lugar.

## Visual isekai
- Azul-noite + dourado, títulos em serifa, janelas de status, avisos `[ ... ]`.
- Vocabulário do mundo: Mapa-múndi, Território, Grimório, Inventário.
- Névoa em lugares sem memórias.
- Nível por revisão.

## Ordem de construção
1. **A** — tema + hub unificado de lugares (feito).
2. **B** — mundos e pastas, schema v9 (v8 já é do chão por objeto) — feito (schema v16/backup v12).
3. **C** — notas com links, busca global, grafo e percurso numerado — feito (schema v17/backup v13).
4. Peças criáveis pelo usuário e espaço infinito.

## Decisão do usuário
- O "controle" do Obsidian é **separação por pastas**, sem senha.

# DECISÕES — Lugar unificado (S1/S2/S3, 08/12/2026)

Respostas às dúvidas do relatório 18, adotadas por padrão:

1. **Um plano de chão por Lugar** (sem andares nesta fase).
2. **Ambiente construído continua existindo sem foto** (molde vazio).
3. **Portais entre foto e molde ficam para depois**; nesta fase os portais continuam só entre lugares de foto.
4. **Posição do observador persistida por Lugar**: desejada, mas fica para um passo futuro (não fazer agora).
5. **Backup exporta só v3**; a importação continua aceitando v1, v2 e v3.

## Plano seguinte (relatório 18)

- **S4** — chão pela perspectiva (derivar o plano a partir dos VPs/horizonte e posicionar marcadores no chão).
- **S5** — andar na direção do ponto de fuga (avançar/recuar com zoom limitado da foto).
- **S6** — tema isekai no molde (`RoomScreen`).
- **S7** — recorte de foto na peça (Etapa 2: foto vestindo o molde).

# PILARES 2.5D, PERCURSO E SLOTS (09/12/2026)

Formulação externa trazida pelo dono e analisada contra o projeto. Não muda a projeção em perspectiva atual.

## Os 4 pilares do mundo 2.5D (falso 3D de recortes)

1. **Geometria em camadas:** todo cenário nasce de um molde de perspectiva dividido em planos separáveis — fundo, chão, laterais, teto/céu/água e primeiro plano.
2. **Slots dinâmicos de recorte:** cada molde tem zonas de encaixe (âncoras/slots, com caixa delimitadora) cuja escala é proporcional à profundidade daquele ponto. Um recorte solto que entra no slot herda a escala e a **sombra de contato** do plano.
3. **Transições espaciais:** andar significa avançar entre planos (zoom/deslocamento de camadas em direção a um arco/porta) **ou** trocar para o lugar conectado (portal), sempre mantendo a noção de direção: frente, trás, esquerda, direita, entrar.
4. **Semântica loci:** cada objeto é uma âncora interativa ligada a um conteúdo; aprender e lembrar é percorrer o caminho visual que o usuário montou.

## Ideias novas aprovadas para o plano

- **Percurso como ordem de lembrança:** sequência numerada de lugares (e de objetos dentro de um lugar), com próximo/anterior. Entra junto do **Passo C** (links, busca e grafo).
- **Camadas de profundidade:** terceiro jeito de montar um lugar, com recortes soltos em profundidades (fundo, meio, primeiro plano); andar aproxima/escala as camadas. Liga com **S4/S5**: no chão da foto, a posição vertical do ponto define a profundidade e a escala.
- **Slots auto-ajustáveis com sombra de contato:** o recorte pousa no chão com escala pela profundidade e sombra elíptica suave. Entra no **S4** (escala/sombra) e no **S7** (slots).

## Ressalvas

- A aparência da referência (corredor com arcos, camadas pintadas) depende de **recortes já separados**; uma foto única não vira camadas sozinha. Separar camadas exige recorte manual ou remoção automática de fundo — ainda inexistente, prevista para a **Fase 3**.
- A projeção em perspectiva atual já é mais precisa que "trocar ou escalonar planos"; nada muda nela.

## DECISÕES — S7.1: vestir peças do molde (12/12/2026)

- A imagem cobre a face inteira com `cover` centralizado: a razão de aspecto da imagem não distorce a geometria; o excesso é cortado.
- A face é subdividida em 12×12 e recortada contra o plano próximo carregando UV; o desenho usa `drawVertices` + `ImageShader`. A subdivisão reduz o erro afim da perspectiva sem mudar a projeção atual.
- Faces vestidas mantêm a cor base por trás (transparência do PNG aparece) e recebem escurecimento leve por face + arestas; a grade fica desligada. Escolhidos: frente 0,08; direita 0,12; trás 0,16; esquerda 0,20; chão 0,10; teto 0,04.
- `image_path` e `memory_id` convivem na mesma linha `piece_*`. Remover imagem nunca apaga memória; a linha só é apagada se não houver `memory_id`. Limpar a memória de uma peça vestida preserva imagem e linha.
- Vestir ignora colunas e o alcance de 1,8 m; portais ambiente → foto, colunas e peças volumétricas ficam para o S7.2.
- Fora de escopo agora: remover fundo, recortar região da imagem, escolher esticar × cobrir por peça e empilhar recortes.

## DECISÕES — S7.2: portais do molde (13/12/2026)

- O fluxo agora é **foto ↔ ambiente nos dois sentidos**: um hotspot leva da foto ao ambiente (S5.1) e uma face do molde leva do ambiente à foto ou a outro ambiente.
- **Portal é propriedade da face**, não um objeto separado: `scene_parts.target_scene_id` guarda o destino na mesma linha que pode ter `image_path` e `memory_id`.
- A face pode ser vestida e portal ao mesmo tempo; tocar perto abre as duas ações. Portal órfão não é apagado; avisa `[Destino não encontrado]`.
- Sem FK em `target_scene_id`: excluir o destino deixa o portal órfão, como já ocorria com hotspots. A limpeza só acontece quando o usuário escolhe `Sem portal`.
- Fica para o **S7.3**: colunas e peças volumétricas como slots, com sombra e escala por profundidade.

## DECISÕES — S7.2.1: orientação das texturas (13/12/2026)

- Convenção: vista de dentro, a imagem nunca espelha nem gira. Paredes com topo para cima; chão com topo para o fundo; teto com topo para a entrada; esquerda da imagem sempre à esquerda da tela. O cover central continua valendo.
- Os testes de orientação com a projeção do `RoomScreen` falharam nas **seis faces apenas no eixo v** antes da correção; u, ordem esquerda/direita e ausência de rotação já estavam certos. A correção é um `flipV` único em `roomFaceUvMapping`, não uma troca de eixos por face.
- Sem schema e sem backup novos. `FilterQuality.medium` está no `ImageShader` (não no `Paint`), que é o filtro usado por `drawVertices`; granulado em paredes muito próximas pode persistir por falta de mipmaps.


## DECISÕES — S8.1: estruturas e blocos (14/12/2026)

- **Estrutura** é uma composição vertical de ambientes, não um novo tipo de cena. Tabelas próprias `structures` e `structure_blocks` (schema v10).
- O **bloco** guarda o ambiente (`scene_id` sem FK), posição em metros, rotação em graus, dimensões copiadas do ambiente e ordem de baixo para cima. `shape` fica reservado; só `'box'` é usado agora.
- **Adicionar andar** copia largura/profundidade/altura da cena; sem medidas usa **4 × 4 × 3 m**. `pos_x = pos_z = 0`; `pos_y` é a soma das alturas existentes, então o bloco entra no topo.
- A estrutura é uma lista vertical: a UI mostra de cima para baixo, mas a ordem persistida é de baixo para cima. Reordenar recalcula `pos_y` e `sort_order`.
- **Excluir estrutura** apaga seus blocos e nunca ambientes. **Excluir ambiente** não reescreve blocos: eles ficam órfãos, aparecem como `[Ambiente não encontrado]` e só podem ser removidos.
- O hub agora mostra só **Ambientes** e **Estruturas**. Cenas de foto ficam ocultas na lista, mas continuam no banco, no backup, nos portais e nas texturas. A folha “Novo lugar” não cria mais por foto.
- Backup **v6** inclui `structures` e `structureBlocks`; importação aceita v1–v6 e rejeita v7+ com `Versão de backup incompatível`. v1–v5 sem as tabelas importam vazio. `kind` fora da allowlist é rejeitado; `shape` desconhecido vira `'box'` com aviso.
- Passo B (mundos e pastas) passa a ser **schema v11**; depois vem o Passo C.

## DECISÕES — S8.2: ver a Estrutura por fora (14/12/2026)

- A vista externa é uma segunda forma de olhar a mesma Estrutura: **sem schema, sem backup e sem tabela nova**. As texturas continuam sendo `scene_parts.image_path` dos ambientes empilhados.
- A convenção de UV de fora **espelha na horizontal** em relação à convenção de dentro: os cantos são sempre `[TL, TR, BR, BL]` do ponto de vista externo. Isso corrige a direita/esquerda das paredes sem mexer em `RoomScreen`.
- O teto mantém `dv = -z`, e o painter aplica um único `flipV` para o topo da imagem continuar voltado à frente. O piso é gerado para cortes futuros, mas não aparece na vista externa.
- Câmera orbital com `yaw = 0°` em `-Z`, `pitch` de `-10°` a `80°`, distância limitada pela caixa envoltória e alvo no centro. Pan e zoom usam o mesmo gesto de escala; toque só hit-testa quando não houve arraste.
- Hit-test exige face voltada para a câmera e ponto dentro do quadrilátero projetado. A folha do bloco repete as regras de órfão do S8.1; entrar no ambiente e voltar preserva a câmera porque ela vive na tela pai.
- Imagens são cacheadas por caminho com leitura síncrona no teste de widget; arquivo ausente cai na cor do molde sem quebrar o desenho. `getAllSceneParts()` evita consulta por bloco.
- **S8.3 concluído** com cilindro, cone, esfera e plano com vestir; depois S8.4/S8.5 e, mais adiante, S9.1 (schema **v12**/backup **v8**) e Passo B (mundos e pastas).

## Plano atualizado (09/12/2026)

- **Feitos:** S1, S2, S3, S4, S4.1, S4.2, S5, S5.1, S6, S7.1, S7.2, S7.2.1, S8.1, S8.2, S8.2.1, S8.3.
- **S4 — chão pela perspectiva (10/12/2026):** decidido que **`scenes.floor_y` não nulo = chão ligado**. Ligar o Chão no construtor grava o **horizonte confirmado** em `floor_y`; desligar grava nulo. A grade é só de edição (memória). Com chão ligado, hotspots abaixo do horizonte recebem escala `g(y)` (mínimo 0,5) e sombra elíptica de contato; lugares antigos (`floor_y` nulo) ficam exatamente como antes. Sem schema novo.
- **S4.1 — refinamentos (10/12/2026):** a sombra fica centralizada sob a base do ícone e acompanha a escala; `groundScale` afeta **só o ícone** (o rótulo mantém tamanho e legibilidade); a dica do Chão aparece só sem horizonte nas guias e no topo da foto, longe do botão +.
- **S4.2 — chão por objeto e backup com imagens (11/12/2026):** `hotspots.on_ground` (schema v8) decide por objeto se ele pousa no chão; novos hotspots nascem flutuando e o switch aparece na criação e no long-press do construtor. O backup v4 vira `.zip` com `backup.json` + `images/`; a pasta de mídia é a de documentos do app. A migração v7→v8 marca `on_ground=1` nos hotspots de cenas com `floor_y`.
- **S5 — andar na direção do ponto de fuga (11/12/2026):** com chão ligado, o botão Andar entra na AppBar. `Z/(Z-d)` escala o chão, a foto/flutuantes usam meia-paralaxe `1 + 0,35·(d/dMax)` e o objeto passado some (opacidade + `IgnorePointer`) até recuar. Sem persistir posição e sem consultar o banco por frame.
- **Mapa-múndi enquadrado (11/12/2026):** o mapa abre com fit automático nos lugares e ganhou o botão **Enquadrar lugares**; a investigação de ambientes no mapa continua pendente.
- **S5.1 — foto → portal → ambiente (11/12/2026):** o fluxo desejado é usar um PNG de redemoinho como portal na foto e atravessar para um ambiente construído (`RoomScreen`). O dropdown agora lista fotos e ambientes; o caminho de volta (ambiente → foto) ainda não existe e fica para o S7, quando peças do molde puderem virar portais. Portais órfãos avisam `[Destino não encontrado]`; excluir o ambiente não limpa o hotspot, só o deixa órfão.
- **S5.1 — refinos (11/12/2026):** avisos do visualizador no formato `[ ... ]`, diálogo do chão com a explicação em largura total e `floor_y` atualizado junto das guias quando o Chão está ligado.
- **S7.1 — vestir peças (12/12/2026):** paredes, chão e teto recebem qualquer imagem por `scene_parts.image_path`, com cache `ui.Image`, `cover`, subdivisão 12×12 e recorte no plano próximo. Sem schema novo. Remover imagem não apaga memória.
- **S7.2 — portais do molde (13/12/2026):** faces viram portais para foto/ambiente com `scene_parts.target_scene_id`; schema **v9** e backup **v5**. O fluxo foto ↔ ambiente agora funciona nos dois sentidos.
- **S7.2.1 — orientação das texturas (13/12/2026):** as seis faces usam o mesmo `flipV`; nenhum eixo horizontal precisou trocar. A convenção de topo/base/esquerda está testada com câmera de dentro. Sem schema/backup.
- **S7.3 — slots volumétricos:** colunas e peças volumétricas como slots, com sombra e escala por profundidade.
- **S8.1 — estruturas e blocos (14/12/2026):** schema **v10**, backup **v6**. Ambientes empilháveis em `StructureScreen`; a lista de cenas de foto sai do hub, mas os dados continuam. Excluir ambiente deixa bloco órfão; excluir estrutura nunca apaga ambientes.
- **S8.2 — ver a Estrutura por fora (14/12/2026):** sem schema/backup novos. Caixas vestidas com as faces externas, câmera orbital, hit-test e folha do bloco. UV externo espelha na horizontal; teto com `flipV`; câmera preservada ao entrar no ambiente. Próximo: **S8.3 — cilindro, cone, esfera e plano com vestir**, depois S8.4/S8.5.
- **S8.3 — formas decorativas (16/12/2026):** cilindro, cone, esfera e plano no schema **v11** e backup **v7**. Formas são exteriores (`scene_id` nulo), vestem com imagem ou cor e não oferecem `Entrar`. O alternador foi para o menu ⋮; `+` abre Andar/Forma; editor com posição/tamanho/giro usa passos de 0,5 m e 15°.
- **S8.4 — Modo Construir (16/12/2026):** encaixe por face (grade 0,5 m, SAT XZ+Y, tolerância 1 mm), `build_face_sheet` (andar/forma/mesmo tamanho), duplicar (tenta leste/norte/oeste/sul/topo), mover por passos e desfazer/refazer em memória (máx. 30, limpa ao sair). Formas curvas encaixam pela caixa envolvente. Remoção automática de fundo descartada pelo usuário.
- **S8.5 — Interface de construção (18/12/2026):** pílula Construir|Explorar, barra de ferramentas, gaveta inferior fixa, move pad, cartão deslizante do bloco e formulário em seções. Ciano passou a ser o acento do modo Construir (grade, seleção, highlight e ações); dourado ficou com título/Explorar/rótulos/avisos. Mapa-múndi passou a listar estruturas como nós somente leitura, sem nova lógica de domínio. Zero schema/backup/dependências novos e zero mudança de geometria/câmera/encaixe.
- **S9.1 concluído — biblioteca de recortes e objetos soltos na sala (19/12/2026):** recortes PNG da galeria em `cutouts`, instâncias em `room_objects` (schema v12, backup v8), snap de 0,25 m ligado por padrão, planta com seleção/arrasto, modo Andar com textura, sombra elíptica e ordem por profundidade/camada, edição/duplicar/excluir/desfazer. Sem remoção automática de fundo; memória/âncoras ficam para S9.2.
- **S9.1.1 — refinos de interface dos recortes (20/12/2026):** nome padrão pelo arquivo (ou `Recorte N`), dica na gaveta e na Planta, marcador com miniatura/nome e toque de 44 dp, abas compactas em 360 dp, ações fixas na folha de edição e legenda da camada. Sem schema/backup/geometria novos.
- **S9.4 — gavetas inferiores compactas e carrossel (24/12/2026):** gaveta de construção caiu para 176 dp abertos (80 dp recolhidos), com `Adicionar` e cartão do bloco na mesma linha; gaveta de recortes recolhe por arrasto em 220/46 dp e os controles secundários (`room_secondary_controls`) continuam visíveis; o hub mostra ambientes em carrossel horizontal `scene_carousel`. Sem schema/backup/dependências novos.
- **S10.1 — prefabs em código e aninhamento adiado (24/12/2026):** catálogo puro com Casa simples, Torre, Portal / Arco, Ponte / Passarela e Planeta com anel; botão `Prefab` (44 dp) na gaveta de construção 176/80 dp, folha rolável e inserção como blocos comuns em `structure_blocks` (ponto livre em grade, transação, desfazer/refazer), sem schema/backup novos. Estrutura dentro de estrutura/planeta/portal exige vínculo persistente e foi parada para aprovação Nível 2 de schema v15/backup v11 (Opção A: colunas em `structure_blocks`; Opção B: tabela `structure_block_links`).
- **S10.2 (aninhamento, Opção A aprovada):** `structure_blocks.link_kind`/`linked_structure_id` (schema v15, backup v11), importação v1–v11 que sanitiza vínculos inválidos, limpeza transacional ao excluir alvo e UI de vínculo/navegação em `StructureScreen`; entregue.
- **Passo B — mundos e pastas aninhadas (25/12/2026):** schema **v16**/backup **v12** com `worlds`/`folders` e `world_id`/`folder_id`/`favorite`/`last_opened_at` em cenas/estruturas; migração cria “Meu mundo”; hub ganha mundos, pastas aninhadas, filtros Todos/Favoritos/Recentes, mover e favoritar; excluir pasta preserva subpastas/itens e excluir mundo exige vazio (nunca o último); importação v1–v12 (legados em “Meu mundo”, v12 sanitizada com avisos, v13+ rejeitada). Entregue (relatório 50).
- **Passo C — notas, busca, grafo e percurso numerado (27/12/2026):** schema **v17**/backup **v13** com `notes`, `routes` e `route_stops`; migração aditiva v16→v17; notas do Grimório por mundo/pasta com título, corpo, etiquetas, favorito e links `[[Título]]` derivados com backlinks/pendentes; hub ganha Grimório, busca global (notas, lugares, estruturas, objetos, recortes e memórias) e percurso; Mapa-múndi em grafo mostra notas, links resolvidos e pendentes, mantendo lugares e estruturas; percurso numerado por mundo com paradas de cena/estrutura/memória de objeto, reordenação, próximo/anterior, abertura e limpeza de órfãos; importação v1–v13 (listas antigas vazias, v13 sanitizada com avisos, v14+ rejeitada). Entregue (relatório 51).
- **C3.1 — ergonomia do Modo Construir (28/12/2026):** grade ajustável só em memória (0,25/0,5/1,0 m, padrão 0,5 m) aplicada ao mover por passo e ao snap do arrasto direto, sem alterar o encaixe por face (que segue em 0,5 m) nem a pilha de desfazer/refazer (máx. 30); régua compacta `structure_measure_ruler` com `L × P × A`, posição e deslocamento (`ΔX`/`ΔZ`) legível em 360×640; `build_direct_drag_toggle` ativa o arrasto do bloco selecionado na vista com hit-test na face, projeção no plano X/Z, snap, bloqueio de sobreposição, cancelamento com dois dedos (volta à órbita), desfazer/refazer e Enquadrar; sem schema/backup/dependências novos (relatório 52).
- **Próximos:** validar S10.2, Passo B, Passo C e C3.1 em aparelho e CI dos pushes; depois peças criáveis pelo usuário e espaço sem limites.
- **Pós-S8.4 (modo Construir):** arrastar bloco com o dedo na vista, grade ajustável, copiar/colar grupo, régua/medidas. (C3.1 entregou arrasto direto, grade ajustável e régua/medidas; copiar/colar grupo continua pendente.)

## DECISÕES — S8.5.1: ordem de desenho e gaveta (19/12/2026)

- **Figura apoiada não some:** a ordenação do pintor passa a ser por face de caixa e por triângulo de forma, usando a profundidade média dos vértices no espaço da câmera; em empate/coplamar, o bloco apoiado desenha depois do que está embaixo. Culling, recorte no plano próximo, UV, texturas e hit-test intactos.
- **Gaveta recolhível por arrasto:** alça `drawer_handle`; arrastar para baixo deixa só alça + Adicionar (80 dp), arrastar para cima reabre (236 dp). Estado em memória, não persistido.
- **Câmera:** abrir/fechar/recolher a gaveta reenquadra o bloco na área visível acima dela apenas se o usuário não tiver movido a câmera manualmente; o botão Enquadrar refaz o fit e libera o reenquadramento automático.
- **Dica única:** um chip no topo da cena (`build_mode_hint`) substitui as duas linhas da gaveta; muda entre "Toque numa face para construir" e "Bloco selecionado • use o cruzeiro para mover".
- **Campo de tamanho:** `Profundidade` vira `Prof.` para caber sem truncar ao lado de Largura e Altura.
- **Ordem combinada do S9:** S9.1 biblioteca de recortes e objetos soltos na sala (grade 2.5D aditiva, aba "Objetos", schema v12/backup v8); S9.2 modo Explorar com cartão de memória e âncoras Loci; S9.3 mundo contínuo interior/exterior; S9.4 gavetas inferiores e carrossel de salas; depois prefabs, estrutura dentro de estrutura/planeta/portal, Passo B (mundos e pastas) e Passo C (notas, busca, grafo, rota numerada).

## DECISÕES — S9.2: memória do recorte e modo Explorar (21/12/2026)

- **Tabela própria `object_memories`** (1:1 com `room_objects`, sem FK, apagada em transação), em vez de estender `memories`: evita misturar memórias de cena/hotspot, não altera exportação existente e permite backup/imagem própria por memória. Schema **v13**, backup **v9**; importação v1–v8 continua aceita (v10+ rejeitada).
- **Número Loci:** `MAX(locus_number)+1` por ambiente; nunca reaproveita nem renumera ao excluir. Excluir objeto/ambiente apaga a memória vinculada; desfazer exclusão do objeto restaura a memória; duplicar objeto **não** copia memória.
- **Billboard:** `room_objects.billboard` (0/1) faz o recorte encarar a câmera só no eixo vertical ao andar, preservando rotação Y na Planta. Ordem de desenho, hit-test e `projectLocusPin` usam a mesma geometria escolhida por `_objectQuadFor`.
- **Modo Explorar:** a pílula fica sobreposta no topo do `Expanded` (não consome 52 px) para não alterar a área de toque/arraste dos testes existentes. Em Explorar ficam visíveis pinos Loci (alvo 44 dp), cartão e revisão; ações de construção/edição do objeto somem. Pan continua movendo a câmera.
- **Carregamento:** `object_memories` entra na mesma consulta SQL dos `room_objects` (`LEFT JOIN`) via `getRoomObjectsWithMemoriesForEnvironment`; consultas extras em sequência/concorrência estouravam o settle dos testes de widget e criavam timers pendentes do sqflite.
- **Revisão:** `Lembrei` incrementa `recall_ok`, `Esqueci` incrementa `recall_miss`; ambos atualizam `last_reviewed_at` e `updated_at`. A memória é editável (título, corpo, tags, imagem própria, excluir).
- **Aviso de aba vazia:** a gaveta distingue biblioteca inteira vazia (`[Importe um recorte para começar]`) de aba sem itens (`Nenhum recorte nesta aba`, `room_cutout_empty_tab`).
- **Fora do escopo:** S9.3 (mundo contínuo), S9.4 (gavetas inferiores/carrossel), revisão espaçada automática e remoção de fundo.

## Ideia — Mundo que cresce + livro pop-up + início como mapa de memória (não agendada)

- O mundo contínuo do S9.3 pode se aproximar de jogos de construir e expandir, em que a cidade ou o mundo cresce conforme o usuário constrói.
- Hoje a tela inicial é uma lista. A ideia é transformá-la num panorama espacial, como um livro pop-up: estruturas e ambientes aparecem como volumes que se levantam da página e se ligam às memórias.
- Cada lugar teria uma coordenada no mundo, e a memória ficaria presa a essa coordenada; assim o usuário enxergaria o mundo inteiro como um mapa de loci.
- **Status:** ideia, sem implementação, a analisar quando surgir oportunidade (provavelmente junto do S9.3 ou do Passo B/C). Não altera o cronograma S9.3 → S9.4 → prefabs → Passo B → Passo C. O S9.3.1 entregou apenas chão plano, câmera de andar e controles externos; pop-up, coordenadas de memória no mundo e mundo que cresce continuam fora do escopo.

## IDEIAS — S9.3.2.1: porta por dentro e refinos (23/12/2026)

Registradas para depois do S9.3.3, sem entrar no escopo imediato:

- **Porta com largura e posição escolhidas:** hoje o contorno interno tem ~1,0 × 2,1 m fixos e fica centrado na face; no futuro o bloco pode guardar largura, altura e deslocamento lateral da porta (sem alterar a geometria do ambiente).
- **Mais de uma porta por bloco:** uma face (ou faces diferentes) pode ter múltiplas portas, cada uma com sua pose externa e seu destino; o S9.3.2.1 mantém uma única `door_face` por bloco.
- **Interior desenhado pela mesma câmera (opção B):** unificar a vista externa orbital e o interior em um único pipeline de câmera/desenho, em vez de alternar `StructureScreen` e `RoomScreen`; preserva a continuidade visual e simplifica transições, mas exige repensar paredes, molde e hit-test.

Pendências técnicas do S9.3.3 (entregue depois do S9.3.2.1): posição do observador em memória/sessão e culling/desempenho; persistir a pose em banco exigiria schema v15/backup v11, fora do escopo.

## DECISÕES — C3.1: ergonomia do Modo Construir (28/12/2026)

- **Sem schema/backup novos:** permanecem v17 e v13; grade, arrasto direto e régua vivem só em memória na `StructureScreen` e não criam persistência nova (se houvesse necessidade de guardar a grade, seria parada para aprovação Nível 2).
- **Grade:** presets `0,25 m`, `0,5 m` (padrão) e `1,0 m` em `build_grid_button`; valem para `move_step_*` e para o snap X/Z do arrasto direto. O encaixe por face (`planBlockPlacement`/`snapNewBlock` ao adicionar andar/forma/mesmo tamanho e duplicar) continua fixo em 0,5 m; desfazer/refazer continua com máximo de 30 entradas.
- **Régua:** `structure_measure_ruler` mostra dimensões `L × P × A`, posição/grade ou deslocamento/`ΔX`/`ΔZ` durante o arrasto e aviso `Espaço ocupado`, com quebra de linha e sem overflow em 360×640; controles interativos de grade/arrasto usam alvos de 44 dp.
- **Arrasto direto:** `build_direct_drag_toggle` exige bloco selecionado; o gesto só inicia se o toque cair na face do bloco selecionado, usa projeção no plano horizontal (`_screenToPlane`), preview em memória com snap e bloqueio `overlapsAny`, e cancelamento com dois dedos (`onDragSelectedCancel`) devolvendo o gesto à órbita. Ao soltar, grava a posição válida e empilha desfazer/refazer; Enquadrar continua reenquadrando os blocos atuais.
- **Limites:** arrasto só no plano X/Z (sem subir/descer, girar ou redimensionar); grade não persiste entre execuções; validação em aparelho físico e CI do push permanecem pendentes.
