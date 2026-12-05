# HANDOFF — Spatial Knowledge Explorer
## Ciclo: 01 (Encerrado)

## Visão do Produto
Sistema Universal de Exploração Cognitiva Espacial.

## Estado Atual (Ciclo 01 - Encerrado)
- App funcional (Android) e MVP validado.
- Experiência em primeira pessoa "Point-and-Click": sem zoom/pan livre da imagem; portais com transição Fade (~500ms).
- Efeito Parallax 2.5D (giroscópio) ativo na exploração e desativado no Modo Construtor.
- Objetos customizados em PNG com escala, rotação e z-index; pulso apenas no Modo Construtor.
- Modo Construtor para arrastar e posicionar objetos com persistência.
- Banco de dados SQLite v5 com migrações.
- Hub de Cenas com estado vazio e criação da primeira cena.
- Exportação de Backup em JSON via share sheet.
- Mapa do Universo (Graph View) com navegação e exclusão de cenas.
- Editor Rich Text (Flutter Quill) com suporte a imagens locais.
- CI/CD via GitHub Actions (build release APK).

## Mudança de Direção
- O foco deixou de ser "Zoom Livre" e passou a ser "Exploração Point-and-Click".
- O zoom/pan livre foi removido do visualizador de cena para preservar a experiência em primeira pessoa.
- O suporte a panorama 360° foi removido do MVP.

## Arquitetura
- Flutter/Dart, SQLite (sqflite), Flutter Quill, Image Picker, sensors_plus e share_plus.
- Padrão de Projeto: MVC/Provider simplificado.
- Navegação por portais (`targetSceneId`) e transições com `PageRouteBuilder`/`FadeTransition`.

## Decisões Aprovadas
- Foco em App Standalone (não integração direta com Obsidian no MVP).
- Uso de Imagens Locais e Galeria (File Service) em vez de apenas URLs.
- Navegação por Portais (targetSceneId).
- Experiência Point-and-Click em primeira pessoa, sem zoom livre da imagem.
- Objetos/hotspots customizáveis e posicionáveis no Modo Construtor.

## Próximos Passos (Ciclo 02)
- Implementar a Importação de Backup (reverter o JSON para o banco).
- Implementar o "Zoom Fractal" (Longo Prazo).
- Refinar a UI/UX do Modo Construtor.
- Adicionar suporte a múltiplos idiomas ou temas visuais.

## Instruções para o Próximo CTO/PM
1. Ler este arquivo e o PROJECT_STATUS.md.
2. Solicitar ao OpenCode um report de estado do repositório.
3. Iniciar o Ciclo 02 pela implementação da Importação de Backup.

## Ciclo 02 — estado para retomada
- Ler docs/IDEIAS.md, PROJECT_STATUS.md e ROADMAP.md.
- Direção atual: molde de ambiente navegável em primeira pessoa.
- Mudança em relação ao Ciclo 01: além do point-and-click, há deslocamento livre no quarto.
- Importação de backup já entregue (o item em "Próximos Passos" do Ciclo 01 está concluído).
