# 07 — Moldes v1: Grid de Perspectiva Real
- **Data/Hora (UTC):** 2026-12-05 09:34 UTC
- **Contexto:** v0 (skeleton) entregue em dbc9c0f. v1 substitui o painter por grid completo.
- **Base visual:** 4 imagens de referência do dono do projeto (sala 1pt, rua 2pt, aérea 3pt, submarino 1pt — submarino deferido para Fase 3).
- **Mudança visual:** defaults de cor passam a ser `Colors.cyanAccent` (primária) e `Colors.pinkAccent` (secundária), alinhados às referências.
- **Escopo v1:** 1pt = grid sala (piso/teto/paredes + parede de fundo). 2pt = rua com cores duais + fachadas verticais. 3pt = aérea com 3º VP abaixo + verticais convergentes.
- **Geometria:** profundidade da sala em retângulos concêntricos; raios de 2pt/3pt para as duas bordas; VPs do horizonte com a mesma altura; 3pt com horizonte alto.
- **Limitação conhecida:** VPs presos dentro da tela (revisar em v2).
- **Fora de escopo:** submarino (Fase 3), persistência de VPs, snap, warping.
