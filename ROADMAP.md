# ROADMAP — Spatial Knowledge Explorer

## Fase 1: MVP (Concluído)
- Hub de Cenas, portais, criação/edição/exclusão de memórias e hotspots.

## Fase 2: Imersão Visual (Em andamento)
- [ ] Edição visual de cenas (trocar imagem de fundo) — a confirmar
- [x] Moldes de perspectiva 1, 2 e 3 pontos (v1.1)
- [x] Importação de backup (JSON e .zip com imagens)
- [x] Protótipo de quarto 3 x 3 m em primeira pessoa

## Fase 2B: Construtor de ambientes (Próximo)
Ordem por dependência técnica:
- [x] Molde em que se anda (sala de exemplo) e planta vista de cima
- [x] Colunas como primeiro molde
- [x] Assinatura fixa do APK
- [x] **Salvar ambientes no banco (schema v6)**
- [x] **Ambiente como tipo de cena (type='environment')**
- [x] **Hub lista, cria, renomeia e exclui ambientes**
- [x] RoomScreen lê/escreve no banco
- [ ] Ambiente vazio e peças acrescentadas pelo usuário (parede, chão, teto, divisória)
- [ ] Moldes volumétricos (caixa, cilindro/vaso)
- [ ] Biblioteca de recortes (qualquer imagem, tirando fundo ou escolhendo o que fica)
- [x] Vestir molde com recorte retangular (sem warp — Fase 3) — S7.1
- [ ] Empilhar recortes
- [x] **Empilhar ambientes em estruturas (S8.1)**
- [x] Memórias ligadas a peças e recortes
- [x] Remover o parallax por giroscópio

## Fase 3: Expansão Cognitiva (Futuro)
- Zoom fractal, contexto aninhado, warping, presets de céu e água.
- Ideia não agendada: mundo que cresce + livro pop-up + início como mapa de memória — ver `docs/IDEIAS.md` (não altera S9.3 → S9.4 → prefabs → Passo B → Passo C).

## Fase 2C: Interface de mundo (ordem aprovada em 08/12/2026)
- [x] **Passo A — Tema isekai e hub unificado de lugares**
- [x] **Passo B — Mundos e pastas aninhadas** (schema v16/backup v12: `worlds`/`folders` aninhadas, organização de ambientes/estruturas, favoritos/recentes, política de exclusão e UI do hub)
- [x] **Passo C — Notas com links, busca global, Mapa-múndi em grafo e percurso numerado** (schema v17/backup v13: notas por mundo/pasta com links/backlinks, Grimório, busca global, Mapa-múndi em grafo e percursos numerados)
- [x] **C3.1 — Ergonomia do Modo Construir** (grade ajustável em memória 0,25/0,5/1,0 m no passo e no snap do arrasto direto sem alterar o encaixe por face; régua compacta com L × P × A, posição e deslocamento em 360×640; arrasto direto na vista com snap, bloqueio de sobreposição, cancelamento multitoque para órbita, desfazer/refazer e Enquadrar; sem schema/backup/dependências novos)
- [x] **C3.2 — Controles PS no Explorar e UI de Construção mobile** (D-pad/estilo gamepad no Andar com frente/trás/strafe, girar/avançar/reposicionar, arraste para olhar, toggle de sensibilidade em memória e 360×640 sem overflow; ações rápidas por ícone Mover/Girar/Tamanho/Grade/Arrastar/Prefab e atalhos ±0,1 m/±0,5 m/±15° no formulário mantendo encaixe por face em 0,5 m e grade em memória restrita a passo/arrasto direto; sem schema/backup/dependências novos)
- [x] **C3.2a — Refino visual do controle Andar/Explorar** (`structure_walk_bar` com 140 dp, só o D-pad translúcido de quatro setas em 44 dp e o micro-toggle `structure_walk_sensitivity`; cluster `△/○/✕`/giro/reset removido, arraste para olhar e sensibilidade normal/alta em memória preservados; sem schema/backup/dependências novos)
- [x] **C3.3 — Ajuste de imagem/UV e edição fácil de formas** (schema v18/backup v14: `offset_x`/`offset_y`/`scale`/`rotation_deg`/`fit_mode` em peças e blocos, modos `cover`/`contain`/`stretch`/`tile`, folha compacta na face e no formulário de forma, passos ±0,05/±0,1/±15°, persistência e sanitização na importação v1–v14)
- [x] **C3.4 — Prefabs criáveis e armazenáveis** (schema v19/backup v15: tabela `custom_prefabs` com nome/categoria/blocos JSON relativos preservando UV, salvar seleção/estrutura, inserir com snap/sobreposição/undo-redo, renomear/excluir com confirmação e importação v1–v15 com sanitização e rejeição v16+)
- [x] **C3.5 — Colagem em camadas e fusão em objeto único** (schema v20/backup v16: `surface_layers` por peça/bloco, editor compacto com reordenar/visibilidade/duplicar/remover e ajuste de posição/escala/rotação/opacidade, fusão PNG local com fallback seguro, overlays em sala/estrutura, undo/redo no bloco e importação v1–v16 sanitizada com rejeição v17+)
- [x] **C3.6 — Tela inicial Start Graph** (grafo orbital imersivo como abertura do app com nós reais de estruturas/ambientes/notas, arestas de portais/vínculos/links, resumo, pan/zoom, mini-cartão com foco de conexões, CTA `ENTRAR / START` para última cena ou Hub, atalhos `Abrir Hub`/`Mapa Livre` e atualização; sem schema/backup/dependências novos)
- [x] **C3.6c — Orientação e cérebro em grafo volumétrico na StartGraphScreen** (eixo Y corrigido, malha 3D de 80 pontos/arestas em hemisférios/lobos/cerebelo/tronco, conectores 3D dos nós reais, profundidade/paralaxe/atenuação, piso de zoom 0,82 sem colapso, reset completo e rótulos focados ampliados; sem schema/backup/dependências novos)
- [x] **C3.6d — Malha cortical densa, feixes radiais e leitura de cérebro na StartGraphScreen** (182 pontos paramétricos com giros/sulcos, cerebelo estriado e tronco, k-NN curto, feixes radiais com núcleo luminoso cacheado, contorno/sulcos com glow, pitch `-4°..34°`, micro-rótulos padrão sem sobrepor o CTA e 360×640 sem overflow; sem schema/backup/dependências novos)
- [x] **C3.6e — Anatomia cerebral detalhada e hierarquia visual na StartGraphScreen** (contorno cortical 3D contínuo em 2 passes, 30 curvas anatômicas cacheadas para giros/sulco central/Sylvian/cerebelo/tronco, supressão das fatias verticais, feixes/arestas/halos discretos, rótulos em repouso com opacidade 0,46 e destaque completo em seleção/foco/zoom com mini-cartão, 44 dp/360×640 sem overflow; sem schema/backup/dependências novos)
- [x] **C3.6f — Silhueta anatômica explícita de cérebro na StartGraphScreen** (córtex lateral fechado em `cubicTo`, cerebelo em meia-lua recortado com 7 estrias, tronco fechado com gradiente e borda dupla, 14 giros/sulcos internos recortados pela silhueta, paralaxe controlada por yaw/pitch, grafo discreto em repouso com alpha 0,12 e destaque em seleção/foco/zoom, 44 dp/360×640 sem overflow; sem schema/backup/dependências novos)
- [x] **C3.6g — Transformação única, ancoragem exata e acabamento sinapse na StartGraphScreen** (`_BrainTransform.worldToScreen` fonte única para cérebro, malha, arestas, conectores, nós e rótulos; âncoras determinísticas no envelope cerebral; rótulos em repouso com margem de 12 px e recuo de 68 px; nós sinapse/joia com núcleo 3,5–5,0 dp, anel 1,1 px, halo ≤0,16 e toque de 44 dp; zoom 0,82 com piso de `unit` 0,90 e abertura ~62–66% em 360×640; tronco com alpha externo 0,28; sem schema/backup/dependências novos)
- [x] **C3.6h — OrbitCamera/Vec3 e cérebro em 3 camadas volumétricas na StartGraphScreen** (`_StartCameraTransform` com `OrbitCamera` real, `projectWorld` único, yaw ±0,65 rad e pitch -0,18..0,35 rad, distância 4,2, `focal = baseUnit × 4,2`; camadas posterior `z -0,22` com silhueta recuada/estrias atenuadas, média `z 0` com silhueta lateral, Sylvian, sulco central, arco parieto-occipital, 12 giros, cerebelo e tronco curto integrado com alpha externo ≤0,28, e anterior `z +0,22` com realce frontal; curvas normalizadas e planos `_BrainLayers`/`_MeshPlan`/`_GraphCurvePlan` em cache por pintor; halos ancorados na câmera; sinapse/joia, rótulos com margem 12 px/recuo 68 px, 44 dp e chaves públicas preservados; sem schema/backup/dependências novos)
- [x] **C3.6b — Cérebro pseudo-3D e expandir/diminuir na StartGraphScreen** (projeção `OrbitCamera`/`Vec3` reaproveitada, yaw/pitch por arrasto, profundidade Z em nós/filamentos/camadas do cérebro, ordenação por profundidade com atenuação atmosférica, controles `start_graph_zoom_in/out/reset` em 44 dp com dispersão radial, rótulos completos só em seleção/foco/zoom maior e micro-marcadores nos demais; sem schema/backup/dependências novos)
- [x] **C3.6a — Refino visual da StartGraphScreen** (canvas sem moldura de card com fundo/glow/vinheta, cérebro lateral com lobos/tronco/cerebelo/sulcos/halo/órbitas e nós decorativos, conexões curvas, nós reais com halo/cores ouro-ciano-violeta e rótulos em pílula com truncamento/anticolisão/zoom baixo, resumo compacto acima do CTA e cabeçalho discreto; sem schema/backup/dependências novos)
- [ ] Peças criáveis pelo usuário e espaço sem limites

## Lugar unificado e estruturas (S1–S8.2)
- [x] **S1 — Remover paralaxe/sensor do visualizador**
- [x] **S2 — Schema v7 com guias de perspectiva persistidas**
- [x] **S3 — Backup v3 com guias de perspectiva**
- [x] **S6 — Tema isekai no molde (`RoomScreen`)**
- [x] **S4 — Chão pela perspectiva** (chão ligado por `floor_y`, escala por profundidade + sombra de contato)
- [x] **S4.1 — Refinos do chão** (sombra centralizada, rótulo sem escala do chão, dica só sem horizonte)
- [x] **S4.2 — Chão por objeto e backup com imagens** (schema v8 com `hotspots.on_ground`; switch por objeto; backup `.zip` v4 com fotos)
- [x] **S5 — Andar na direção do ponto de fuga** (avançar/recuar no chão, fundo em meia-paralaxe e objeto passado oculto)
- [x] **S5.1 — Portal de foto para ambiente e refinos** (dropdown com ambientes, `RoomScreen` no destino, avisos `[ ... ]`, diálogo do chão e `floor_y` acompanhando as guias)
- [x] **S7.1 — Vestir peças do molde com imagens** (paredes, chão e teto; `image_path` em `scene_parts`; barra e textura refinadas no S7.2)
- [x] **S7.2 — Faces do molde como portais para foto e ambiente** (schema v9 com `scene_parts.target_scene_id`; backup v5)
- [x] **S7.2.1 — Orientação das imagens nas faces vestidas** (topo, base e esquerda corretos nas 6 faces; sem schema)
- [x] **S8.1 — Estruturas e blocos de ambientes** (schema v10 com `structures`/`structure_blocks`; backup v6; hub só com ambientes/estruturas; `StructureScreen`)
- [x] **S8.2 — Ver a Estrutura por fora (câmera orbital)** (sem schema; caixas vestidas com `scene_parts`, pan/zoom, hit-test e folha do bloco)
- [x] **S8.2.1 — Refinos da estrutura** (chip legível, aviso sem vazar entre telas, andar N sem `y`, contagem do hub ao voltar)
- [ ] **S7.3 — Colunas e peças volumétricas como slots** (sombra e escala por profundidade)
- [x] **S8.3 — Cilindro, cone, esfera e plano com vestir** (schema v11; backup v7; UI de formas)
- [x] **S8.4 — Modo Construir (encaixe por face, duplicar/mover/desfazer)**
- [x] **S8.5 — Interface de construção** (pílula, barra, gaveta inferior, move pad, formulário em seções, ciano e mapa com estruturas)
- [x] **S8.5.1 — Ordem de desenho por face e refinos da gaveta** (figura sobre bloco não some; gaveta recolhível; câmera reenquadra; dica única; campo "Prof.")
- [x] **S9.1 — Biblioteca de recortes e objetos soltos na sala** (grade 2.5D aditiva, aba "Objetos", schema v12/backup v8)
- [x] **S9.1.1 — Refinos dos recortes na sala** (só interface: nome padrão, dicas, marcador com miniatura, abas em 360 dp, rodapé fixo da folha e ajuda de camada)
- [x] **S9.2 — Modo Explorar com cartão de memória e âncoras Loci** (memória por recorte em `object_memories`, billboard, numeração Loci estável, revisão e schema v13/backup v9)
- [x] **S9.3 — Mundo contínuo interior/exterior**
  - [x] **S9.3.1 — Terreno e andar por fora** (chão plano/infinito, câmera de andar em primeira pessoa, colisão com blocos de base < 2,0 m, grade alinhada de 1 m/10 m, culling a 300 m e barra Passo/Reposicionar; sem schema ou backup novos)
  - [x] **S9.3.2 — Entrada contínua por porta marcada** (schema v14 com `structure_blocks.door_face`/backup v10; geometria pura de portal, marcador dourado na face, seletor no formulário de andar, botão `Entrar` em Andar, fade até `RoomScreen` na entrada correspondente e `Sair` de volta à pose externa; sem mudar o hub)
  - [x] **S9.3.2.1 — Porta por dentro, transição sem tela preta e refinos de interface** (título da sala com prioridade de largura e Sair em ícone com tooltip, barra de comandos compacta/rolável, indicador de carregamento discreto, pré-carregamento da sala com teto de 1,5 s e scrim de tema sem tela preta, contorno dourado da porta na parede interna e `Sair` flutuante a ≤ 1,5 m; sem schema/backup novos)
  - [x] **S9.3.3 — Posição do observador salva e culling/desempenho** (pose externa em memória/sessão por estrutura/criação, restaurada ao reabrir e gravada em passo/arraste/Reposicionar/porta; culling/grade/ordem de desenho com menos alocações e mesmo comportamento S9.3.1–S9.3.2.1; sem schema v15/backup v11)
- [x] **S9.4 — Gavetas inferiores e carrossel de salas** (gaveta de construção 176/80 dp com Adicionar e cartão na mesma linha; gaveta de recortes recolhível por arrasto 220/46 dp com controles secundários visíveis; ambientes do hub em carrossel horizontal `scene_carousel`; sem schema/backup novos)
- [x] **S10.1 — Prefabs em código** (5 templates relativos: Casa simples 7, Torre 6, Portal / Arco 7, Ponte / Passarela 6 e Planeta com anel 14 blocos; catálogo puro com bounds/ponto livre; botão `drawer_prefab_button` 44 dp na gaveta 176/80 dp, folha `prefab_sheet`, inserção transacional em `structure_blocks` com desfazer/refazer; sem schema/backup novos)
- [x] **S10.2 — Estrutura dentro de estrutura/planeta/portal** (Opção A aprovada: schema v15/backup v11 com `link_kind`/`linked_structure_id`, UI de vínculo/navegação e testes)
- [x] **Passo B — Mundos e pastas** (schema v16/backup v12; hub com mundos, pastas aninhadas, filtros, mover/favoritar e backup/importação sanitizada)
- [x] **Passo C — Notas com links, busca, grafo e rota numerada** (schema v17/backup v13; Grimório, editor de notas, busca global, grafo com notas/pendentes e percursos por cena/estrutura/memória de objeto)

## Pendências técnicas
- [x] Portal de foto para ambiente abre `RoomScreen`; destino excluído vira órfão e avisa `[Destino não encontrado]`.
- [x] Mapa-múndi abre enquadrando os lugares, com botão **Enquadrar lugares**.
- [x] Backup `.zip` inclui as imagens locais (S4.2).
- Assinatura fixa concluída (95b1d70), atualização por cima confirmada.

## Notas anteriores
- Fase 2B (texto anterior, 07/12/2026): "Construtor de ambientes (Próximo)" com itens: molde em que se anda (x); colunas como primeiro molde (x); assinatura fixa (x); ambiente vazio e peças acrescentadas; moldes volumétricos; salvar ambientes no banco (peças genéricas); biblioteca de recortes; vestir molde com recorte; empilhar recortes; memórias ligadas a peças e recortes; ambiente como tipo de cena; remover o parallax por giroscópio.
- Fase 2B (texto anterior): "Molde de ambiente (Próximo)" com itens: melhorar o molde em que se anda; peças como quadros vazios; medidas e formato configuráveis (medidas feitas, formato não); colunas pela planta [x]; divisórias; imagem por peça; recorte de qualquer imagem; salvar ambientes e memórias; quarto como tipo de cena; remover o parallax por giroscópio.
- Fase 2 (texto anterior): "Edição visual de Cenas (trocar imagem de fundo)." sem marcação de status.
- Fase 3 (detalhes anteriores): "Zoom Infinito / Fractal (fatiamento de imagens gigantes para navegação profunda)"; "Contexto Aninhado (adicionar contextos dentro de contextos na mesma memória)"; "Distorção de Recortes (Warping): Permitir que as imagens (PNGs) sejam distorcidas em formas trapezoidais para simular profundidade (ex: deitar um objeto no chão)"; "Presets de Ambiente: Criar regras de iluminação e profundidade para cenários de \"Céu/Ar\" e \"Água/Superfície\"".
