# Krampus' Night

Jogo de furtividade em visão de cima (*top-down*) com tema de Natal. Você controla o **Krampus**, o irmão malvado do Papai Noel, que invade as casas de uma vila na noite de Natal para roubar os presentes sem ser visto.

![Menu do jogo](docs/img/menu.jpg)

## Como jogar

- Invada as três casas da vila pelas entradas (porta dos fundos, janela lateral, chaminé ou alçapão).
- Roube a **cota de presentes** de cada casa e fuja por uma saída.
- Evite o **cone de visão** dos moradores. Se eles te virem, você é descoberto.
- Tábuas que rangem, enfeites de vidro e o cachorro fazem barulho e chamam os moradores. Ande devagar com **Shift** para não fazer barulho.
- Esconda-se em sofás, armários e na árvore de Natal.
- Depois de saquear as três casas, siga a estrada até o castelo.

### Controles

| Tecla | Ação |
|---|---|
| `W` `A` `S` `D` / setas | Mover |
| `E` / `Espaço` | Interagir (pegar presente, esconder, entrar e sair) |
| `Shift` | Andar devagar (sem barulho) |
| `Esc` | Pausar |
| `M` | Ligar e desligar o som |

## Baixar

Baixe a versão mais recente na página de **[Releases](../../releases/latest)** ou pelo [site do jogo](docs/index.html):

- **Windows:** `KrampusNight_windows.zip`. Extraia e abra `KrampusNight.exe`.
- **Linux:** `KrampusNight_linux.zip`. Extraia, dê permissão com `chmod +x KrampusNight.x86_64` e execute.

> No Windows, o SmartScreen pode avisar que o aplicativo não é reconhecido, pois o executável não é assinado. Clique em **Mais informações** e depois em **Executar assim mesmo**.

## Capturas de tela

| Vila | Casa Norte | Casa Sul | Casa do Relógio |
|---|---|---|---|
| ![Vila](docs/img/vila.jpg) | ![Casa Norte](docs/img/casa1.jpg) | ![Casa Sul](docs/img/casa2.jpg) | ![Casa do Relógio](docs/img/casa3.png) |

## Tecnologias

- **Engine:** Godot 4.7 (GDScript)
- **Arte:** o Krampus foi criado no Pixellab; cenário, casas, móveis e personagens foram desenhados por código e exportados como imagens
- **Áudio:** efeitos e músicas sintetizados por código (arquivos `.wav`)
- **Iluminação:** `CanvasModulate` e `PointLight2D` para a noite
- **Inteligência dos moradores:** navegação com `AStarGrid2D`, cone de visão com verificação de obstáculos e reação a barulho

## Estrutura do projeto

```
Assets/
  audio/               efeitos e músicas
  krampus/             sprites de andar do Krampus
  krampus_idle/        sprites parado do Krampus
  krampus_night_arte/  cenário, interiores e dados das fases (.json)
Scenes/                menu, vila, casa e Krampus
Scripts/
  jogo.gd              estado global e funções de apoio
  menu_builder.gd      menu inicial
  vila_builder.gd      monta a vila a partir de vila.json
  casa_builder.gd      monta as casas e a furtividade
  morador.gd, cao.gd   moradores e cachorro
  krampus.gd           movimento do jogador
  hud.gd               interface, pausa e painéis
  som.gd               sons e música
docs/                  site do jogo (GitHub Pages)
```

## Executar o projeto

1. Instale o [Godot 4.7](https://godotengine.org/download).
2. Clone este repositório e abra a pasta no Godot (**Importar**, selecionando o `project.godot`).
3. Aperte **F5** para jogar. A cena principal é o menu.

## Exportar

**Projeto > Exportar...**, adicione as predefinições **Windows Desktop** e **Linux** e, na aba **Recursos**, coloque `*.json` em *Filtros para exportar arquivos que não são recursos*. Sem esse filtro, o jogo exportado não encontra os dados das fases.

## Equipe

- Moisés Henrique Campanholo da Silva
- Bryan Juogiski Martini

Projeto desenvolvido como trabalho de faculdade.
