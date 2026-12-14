<p align="center">
  <img src="docs/domina_promo.png" alt="DOMINA: roguelite de damas" width="100%">
</p>

<h1 align="center">DOMINA</h1>

<p align="center">
  <b>Roguelite de damas.</b> Atravesse ilhas flutuantes, duele em tabuleiros que mudam de regra a cada partida<br>
  e monte o seu jogo com <b>Leis</b> que reescrevem as regras e <b>Cartas de Ação</b> que as quebram na hora certa.
</p>

<p align="center">
  <img alt="versão" src="https://img.shields.io/badge/versão-6.5--beta-c99a3a">
  <img alt="Godot" src="https://img.shields.io/badge/Godot-4.8-478cbf?logo=godotengine&logoColor=white">
  <img alt="plataforma" src="https://img.shields.io/badge/plataforma-Windows-5a4a6a">
  <img alt="idiomas" src="https://img.shields.io/badge/idiomas-EN%20%7C%20PT--BR-3a7a5a">
</p>


## Trailer

https://github.com/user-attachments/assets/ddf6aa8f-8e0d-4bf8-832d-0c2b1814632e

---

## O jogo

Uma partida de damas comum termina quando um lado fica sem peças. Em DOMINA, o caminho até lá muda a cada duelo.

- **Leis:** regras permanentes que você carrega pela run. Uma Lei pode deixar a captura opcional, promover quem pisa no centro, fazer as peças andarem para trás… e elas se somam, deixando cada duelo mais caótico.
- **Cartas de Ação:** poderes de uso único por duelo, tirados do seu baralho: eliminar uma Dama, converter uma peça inimiga, erguer pontes, plantar árvores e cactos, erguer muros de chamas, congelar uma peça, girar uma moeda que decide a sorte de alguém.
- **Mapa de ilhas:** cada run é uma trilha de nós com duelos, duelos fortes, eventos, lojas, apostas, altares de Leis, o Arcano e, no fim de cada ilha, um chefe.
- **Chefes:** cada bioma termina num chefe com Leis exclusivas que dobram as regras do seu jeito e que comenta a partida enquanto você joga.
- **Eventos encenados:** encontros contados como pequenas cenas no próprio tabuleiro, com personagens, escolhas e consequências. Às vezes um cofre enterrado, às vezes um mercador, às vezes uma emboscada.
- **Morte Súbita:** se o duelo se arrasta, entra a morte súbita. O tabuleiro aperta e vence quem tiver mais peças no fim.
- **Grimório:** a progressão entre runs. Ganhe Coroas, desbloqueie Leis e Cartas no Oráculo, escolha o que levar na mochila e personalize a sua peça (cores, estrelas e até o rosto que te representa no mapa).
- **Versus online:** crie uma sala e duele contra um amigo, com draft de Leis e Cartas, escolha de arena e relógio.
- **Inglês e português:** o jogo contém uma tradução apra inglês.

<table>
  <tr>
    <td width="50%" align="center">
      <img src="docs/domina_chefe.gif" alt="Duelo contra Musgo, o Ancião" width="100%"><br>
      <sub><b>Chefes.</b> Musgo, o Ancião, o chefe da Floresta, entra em cena com as Leis dele.</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/domina_cartas.gif" alt="Cartas de Ação sendo usadas num duelo" width="100%"><br>
      <sub><b>Cartas de Ação.</b> Use na hora certa e o tabuleiro vira do avesso.</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="docs/domina_evento.gif" alt="Evento Cofre Enterrado" width="100%"><br>
      <sub><b>Eventos.</b> Um cofre enterrado na Floresta. Arriscar abrir a tranca?</sub>
    </td>
    <td width="50%" align="center">
      <img src="docs/domina_mapa.png" alt="Mapa da Floresta" width="100%"><br>
      <sub><b>Mapa.</b> A ilha da Floresta: escolha o caminho entre duelos, eventos e lojas.</sub>
    </td>
  </tr>
</table>

<p align="center">
  <img src="docs/domina_biomas_7.png" alt="Mapas dos sete biomas" width="100%">
  <br>
  <sub>Floresta, Deserto, Mina, Cume Congelado, Caldeira, Costa do Farol e Arquivo das Horas: uma ilha por bioma.</sub>
</p>

<p align="center">
  <img src="docs/oraculo.gif" alt="Oráculo sendo usado para desbloquear uma Lei nova" width="640">
  <br>
  <sub>No Grimório, gaste Coroas no Oráculo para desbloquear uma Lei ou Carta nova.</sub>
</p>

Tem um tutorial dentro do jogo (botão **Tutorial** no menu) que ensina o básico passo a passo.

## Como jogar

| Ação | Controle |
| --- | --- |
| Mover uma peça | Clique na peça e na casa de destino |
| Usar uma Carta | Clique na carta (ou arraste até o alvo) |
| Ver as Leis ativas | `Tab` (ou `I` no mapa) |
| Avançar diálogos | Clique, `Espaço` ou `Enter` |
| Configurações e fechar janelas | `Esc` |

O jogo roda em 1920×1080 e escala para outras resoluções no menu de configurações.

## Rodando o projeto

Você precisa do [Godot 4.8](https://godotengine.org/download/).

1. Clone o repositório:
   ```bash
   git clone https://github.com/mioj0kt/project-domina
   ```
2. Abra o Godot, clique em **Importar** e selecione o `project.godot` na raiz da pasta.
3. Na primeira abertura o Godot importa as imagens e os sons, o que pode levar alguns minutos.
4. Aperte `F5` para jogar. A cena inicial é `scenes/splash_view.tscn`.

Para gerar um executável, use **Projeto → Exportar**. O repositório já tem um preset para Windows (`export_presets.cfg`).

## Estrutura do repositório

```
assets/
  audio/
    musica/         mapa (menu, um tema por bioma e faixas de evento) e duelo (por bioma e por chefe, em seções)
    sfx/            efeitos por tipo: duelo, cartas, moedas, chefes, vozes, cassino, grimório, interface
  fonts/            fontes pixel próprias (Domina Serifa e Domina Serifa Grossa)
  theme/            tema da interface
  video/            vídeo de abertura
  sprites/
    biomas/         arte de cada bioma: floresta, deserto, mina, cume, caldeira, costa e arquivo (tabuleiro, trilhas, chefe, cenário)
    cards/          Cartas de Ação: faces, ícones e versos
    events/         cenas, personagens e objetos dos eventos, cenário da biblioteca
    fx/             efeitos animados (raízes, cipós, vaga-lumes, brasas etc.)
    hud/            painéis, botões e ícones da interface
    mapa/           nodos, anéis e a base de pedra das ilhas (uma por bioma)
    menu/           menu e ilhas flutuantes do fundo
    pieces/         peças e Damas
    retratos/       rostos falantes do Guia, do Irmão e dos chefes
    rules/          Leis: artes e versos
    tabuleiro/      peças do tabuleiro padrão
    tutorial/       arte própria do tutorial
    ui/             elementos de interface avulsos
scenes/             todas as cenas (.tscn)
scripts/
  autoload/         progresso, run atual, configurações, transição de cena, música e efeitos sonoros
  duel/             tabuleiro, regras de movimento, IA, turnos, Morte Súbita e desafios do duelo forte
    modes/          duelo padrão, forte e de chefe (um por bioma)
    boss/           falas, entradas e efeitos das Leis dos chefes
    fx/             efeitos visuais do duelo
    ui/             HUD, indicador de vez, revelação da carta do inimigo e plaquinha do desafio
  cards/            Cartas de Ação: baralho e recompensas
    catalog/        uma carta por arquivo
    visuals/        desenho das cartas
    modals/         janelas de recompensa, de escolha e de espiar cartas
  rules/            Leis: pipeline de eventos
    catalog/        uma Lei por arquivo (boss/ tem as Leis de chefe)
    modals/         janelas de recompensa e de descarte de Lei
  map/              geração e tela do mapa, trilhas, grutas, tempestade, avalanche, lava, maré e base das ilhas
    nodes/          loja, evento (com a cena encenada), aposta, roleta, altar e Arcano
  backgrounds/      fundos animados (biomas, espaço, tempestade de areia)
  versus/           Versus online: lobby, salas, draft, rede e cursor do adversário
  i18n/             tradução: textos em inglês e troca de idioma
  ui/               desenho em pixel, cores e personalização das peças, transições e efeitos compartilhados
  data/             tabelas de sorteio (loot_tables.gd)
  menu/             menu, Grimório e Oráculo, personalização da peça, fim de run
  tutorial/         tutorial guiado
  debug/            atalhos e console de depuração
tools/              geradores da trilha sonora, dos efeitos, das fontes, da logo e da tradução (Python)
docs/               imagens, GIFs e trailer deste README
```

## Contribuindo

Sugestões e relatos de bug são bem-vindos nas Issues. Se for abrir um Pull Request, abra antes uma Issue contando o que pretende mudar.

## Licença e créditos

© 2026 Wrong Moon. Todos os direitos reservados. Código e arte não podem ser copiados, modificados ou redistribuídos sem permissão.

- Design, programação e sprites: Wrong Moon
- Fontes: Domina Serifa e Domina Serifa Grossa, desenhadas pixel a pixel pela Wrong Moon
- Engine: [Godot Engine](https://godotengine.org) (licença MIT)
- Música e efeitos sonoros: criados do zero pela Wrong Moon, sintetizados por código (Python + NumPy), sem samples nem bibliotecas de som de terceiros.
