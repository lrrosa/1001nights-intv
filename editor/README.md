# 1001 Nights Adventure — Level Editor / Editor de Fases

*(English below)*

## Português

Um editor visual para criar fases novas para o jogo, testá-las no emulador e
montar um jogo completo com elas. Roda no navegador, mas tudo fica no seu
computador (o servidor só aceita conexões da própria máquina).

### Abrir

- **Windows:** dois cliques em `editor.bat` (na pasta do jogo).
- **Linux / macOS:** `./editor.sh`
- Ou: `python editor/server.py` → abre `http://127.0.0.1:8611/`

Precisa de Python 3 com Pillow (`python -m pip install pillow`) e, para
testar e gerar ROMs, do jzIntv (`as1600` e `jzintv`) e das ROMs do sistema
`exec.bin` e `grom.bin` (que não podem ser distribuídas junto). Por padrão o
editor procura em `../jzintv/bin/` e `../`. Se estiverem em outro lugar,
copie `editor/config.example.json` para `editor/config.json` e ajuste os
caminhos (relativos à pasta `editor/`). Os binários do jzIntv podem ser
compilados dos fontes (GPL v2) para Linux e macOS.

### Usar

- Escolha uma peça à esquerda e clique/arraste no mapa (o ponteiro do mouse
  mostra a peça). **Shift+arrastar** preenche um retângulo; **Ctrl+clique**
  (qualquer um dos dois Ctrl) copia a peça do mapa (de novo na mesma casa:
  a decoração ou o personagem que está nela); **Esc** (ou o **Ponteiro**)
  solta a peça.
- Clique num **+** ao lado de uma sala para criar outra, vazia (botão direito
  no **+**: uma sala já com piso nas 3 linhas). **Botão direito** numa sala:
  apagar a peça (ou só a decoração ou o personagem dela), copiar/colar/apagar
  sala, **testar daqui**, **ver no emulador** (a sala como o jogo a desenha).
- **Portões e placas:** ponha o portão e escolha embaixo da paleta se ele
  **fecha sozinho** ou **fica aberto** depois que uma placa o abre. Depois
  ponha a placa e clique no portão que ela abre (ou fecha). Passe o mouse numa
  placa ou num portão para ver a ligação (verde = abre, vermelho = fecha);
  botão direito na placa troca o portão, no portão troca "fecha sozinho" /
  "fica aberto". O editor escolhe os números dos portões (no arquivo: 0–7
  fecham sozinhos, 8–F ficam abertos) e nunca repete um.
- A aba **Verificação** roda o verificador do jogo (`tools/check.py`) a cada
  mudança: saída alcançável, becos sem saída, pisos soltos que prendem o
  jogador, portões que dá para pular, lâminas soltas, itens inalcançáveis,
  limites (31 salas, 32 objetos, 16 portões). Clique num item para vê-lo no
  mapa. "Alcance" mostra onde o príncipe consegue ficar de pé; "Rota", o
  caminho até a saída.
- **Testar fase** (F5) monta um cartucho só com aquela fase, que já começa
  nela (sem título), e abre no jzIntv.
- A aba **Campanha** monta a lista de fases de um jogo completo (as originais,
  as suas, em qualquer ordem), verifica todas, gera a ROM
  (`build/editor/game-<nome>/nights.rom`) e abre para jogar.
- Teclado: setas movem o cursor no mapa, Espaço pinta, Delete apaga (de novo:
  a decoração que sobrou), I copia a peça, Shift+F10 abre o menu;
  Ctrl+Z/Ctrl+Y, Ctrl+S, +/−.

Onde fica cada coisa: suas fases em `mylevels/`, campanhas em `campaigns/`,
as 12 fases do jogo em `levels/` (o editor pede confirmação antes de
sobrescrevê-las). Fases e campanhas excluídas vão para `.trash/`.

### Agentes de IA (MCP)

`editor/mcp_server.py` é um servidor MCP (stdio, só biblioteca padrão) com as
mesmas operações: `get_reference`, `list_levels`, `read_level`,
`create_level`, `write_level`, `edit_tiles`, `validate_level`,
`render_level` (imagem), `playtest_level` (roda no emulador com entrada
roteirizada e devolve capturas de tela), `test_level` (abre a janela do
emulador para a pessoa jogar), `save_campaign`, `build_campaign`.

O Claude Code encontra o servidor sozinho pelo `.mcp.json` na pasta do jogo.
Para outros clientes (Claude Desktop, etc.):

```json
{
  "mcpServers": {
    "nights-levels": {
      "command": "python",
      "args": ["C:/caminho/para/1001nights/editor/mcp_server.py"]
    }
  }
}
```

## English

A visual editor to make new levels for the game, test them in the emulator
and build a full game with them. It runs in your browser, but everything stays
on your computer (the server only accepts connections from this machine).

**Start:** double-click `editor.bat` (Windows), run `./editor.sh` (Linux,
macOS) or `python editor/server.py`, then open `http://127.0.0.1:8611/`.
Needs Python 3 with Pillow; testing and building need jzIntv (`as1600`,
`jzintv`) and the system ROMs `exec.bin` / `grom.bin` (not distributable).
Set their paths in `editor/config.json` (see `config.example.json`) if they
are not in `../jzintv/bin/` and `../`.

**Use:** paint pieces on the map (the mouse pointer shows the piece;
Shift+drag = rectangle, Ctrl+click = pick, again on the same tile = its
decoration or character, Esc or the Pointer = no piece),
click a **+** to add an empty room (right-click it for one with floors),
right-click to erase a piece or for room actions, *test from here* and
*see it in the emulator*. Gates and plates: put the gate down and choose under
the palette whether it *shuts by itself* or *stays open* once a plate opens it;
then put the plate down and click its gate. Point at a plate or gate to see the
link (green = opens, red = shuts); right-click a plate to change its gate. The
editor picks the gate numbers (in the file: 0–7 shut by themselves, 8–F stay
open) and never repeats one. The **Check** tab runs the game's own level checker
on every change and points at each problem on the map. **Test level** (F5)
builds a cartridge with just that level and opens it in jzIntv. The
**Campaign** tab orders levels into a full game, checks them all and builds
the ROM. The interface is in Portuguese and English.

**AI agents:** `editor/mcp_server.py` is a stdio MCP server with the same
operations (see the list above); Claude Code picks it up from `.mcp.json`.

### How it fits the game

- `editor/core.py` does everything (both servers call it): level text ⇄
  model, validation through `tools/levels.py` + `tools/check.py`, builds in
  `build/editor/<name>/` from a copy of `src/` with its own `levels.asm` and
  `opts.asm` (`TEST_MODE` = boot straight into level 1), jzIntv runs.
- Level header fields used by the ROM: `sword:` (yes / no / auto: the prince
  starts with his sword unless the level has one to find) and `sorcerer:`
  (yes: the strong guard is the final boss). They used to depend on the
  level's number (1 and 12); now any level can sit anywhere in a campaign.
- The editor draws rooms with the game's own cards, theme colours and sprites,
  read from `tools/gfx_bg.py`, `tools/sprites.py` and `src/*.asm`.
