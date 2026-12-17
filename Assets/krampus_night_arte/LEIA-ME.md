# Arte e mapas do Krampus' Night (versão HTML) para usar no Godot

Tudo foi desenhado por código no jogo HTML e exportado como PNG (pixel art, sem suavização).
No Godot: Import > Filter = Nearest (ou Project Settings > Rendering > Textures > Default Texture Filter = Nearest).

## Escala
Estes assets foram feitos na mesma escala do Krampus de 48x48 (o aldeão adulto tem 36x62, a casa 320x262).
Use TUDO em escala 1. Não misture com o pack de 16 px sem redimensionar.
Resolução do jogo HTML: 960x540.

## Pastas
- mapas/vila_chao.png (2560x1536): o chão da vila já pintado (neve, estrada, trilha, praça, riacho, ponte, piso do castelo).
  casa_h1_fundo.png, casa_h2_fundo.png e casa_h3_fundo.png (960x540): interiores prontos (piso + paredes) das casas.
- exterior/: casas, pinheiros, árvore de Natal, barracas, torre, portão, muralha, tochas, postes etc.
- interior/: móveis, lareira (fire_0/1 animam), árvore interna (treein_0/1), tapetes, janelas, portas.
- personagens/: adulto, criança e cão (4 direções x 4 frames; cão 2 frames + dog_sleep). Animação andando: 6 fps.
  O Krampus fica na sua pasta (idle 7 fps, andando 11 fps).
- itens_efeitos/: presentes (6 cores), neve, brilho, "!" e "?", marcador de entrada, zzz.
- dados/: posições de tudo em JSON.

## Origem dos sprites
Quase todos os objetos usam origem embaixo-centro (no Godot: Sprite2D com Offset = (0, -altura/2), ou centered=false e posição ajustada).
No JSON, "x" e "y" já são o ponto dos pés do objeto. A profundidade (draw order) é o próprio "y" (use Y Sort).
Exceções (origem no centro): presentes, tapetes, janelas e quadros na parede, efeitos.

## dados/vila.json
- props: cada objeto do mapa (textura, x, y, origem, depth), 520 itens.
- solids: retângulos de colisão (x, y, w, h = canto superior esquerdo) - viram StaticBody2D/CollisionShape2D.
- lights: posições das luzes quentes (poste, tocha, janela, árvore da praça).
- interactables: pontos de interação (entradas das casas, placa, portão), com raio.
- houses / entries: posição das entradas de cada casa (porta, janela, chaminé e, na Casa do Relógio, alçapão) e a porta principal trancada.

## dados/casa_h1.json, casa_h2.json e casa_h3.json
- grid: 30 colunas x 16 linhas de 32 px, '#' = parede, letra = tipo de piso. grid_offset_y = 14 (o grid começa em y=14).
- furniture: cada móvel (k = nome da textura, x, y, body=[largura, altura] da colisão, sight=bloqueia visão, hide=ponto de esconderijo).
- presents [x, y, cor], noise (zonas de tábua que range / vidro), residents (rota de patrulha com tempo de espera),
  dog, entries (onde nasce e sai o jogador), lights, solids (colisão pronta).
- Moradores: velocidade ~45 px/s, cone de visão de ~60 graus e alcance 190 (adulto) / 130 (criança).
