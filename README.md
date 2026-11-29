# 1001 Nights Adventure

*(English below)*

Um jogo de plataforma cinematográfico original para o **Mattel Intellivision**,
escrito em assembly CP1610: 12 fases de masmorras e palácios, guardas,
espadas, armadilhas, portões e placas de pressão. Inclui um **editor de fases**
visual (no navegador) e um servidor **MCP** para que agentes de IA também
criem fases.

![Mapa da fase de demonstração](docs/demo-level.png)

## Conteúdo

| Pasta | O que tem |
|---|---|
| `src/` | Código-fonte do jogo (assembly CP1610, `main.asm`) |
| `levels/` | As 12 fases do jogo, em texto |
| `mylevels/` | Fases feitas no editor; `level-1.txt` é uma **fase de demonstração** para servir de exemplo |
| `editor/` | Editor de fases (web + MCP); veja [editor/README.md](editor/README.md) |
| `tools/` | Geradores de gráficos/fases, verificador de fases (`check.py`), testes no emulador |
| `tests/` | Roteiros de teste (entrada automatizada no jzIntv) |

## Requisitos

- Python 3 com Pillow (`python -m pip install pillow`)
- [jzIntv / SDK-1600](http://spatula-city.org/~im14u2c/intv/) (`as1600`,
  `bin2rom`, `jzintv`). Os scripts procuram em `../jzintv/bin/`.
- As ROMs do sistema `exec.bin` e `grom.bin` para rodar no jzIntv nativo. Elas
  são da Mattel e **não estão incluídas**. O botão "Jogar aqui" do editor usa o
  jzIntv compilado para WebAssembly com EXEC/GROM substitutos livres e não
  precisa delas.

## Compilar e jogar

```sh
python tools/levels.py   # fases -> src/levels.asm
sh build.sh              # -> build/nights.rom
jzintv build/nights.rom
```

## Editor de fases

Windows: dois cliques em `editor.bat`. Linux/macOS: `./editor.sh`. Depois abra
`http://127.0.0.1:8611/`. Abra a fase `mylevels/level-1.txt` para ver um
exemplo completo: 21 salas com portões ligados a placas, armadilhas e a
espada para encontrar. Detalhes em
[editor/README.md](editor/README.md).

## Licença

GPL v3 ou posterior (veja [LICENSE](LICENSE)). Os arquivos em
`editor/static/play/` são o jzIntv compilado para WebAssembly, sob GPL v2 ou
posterior; a origem do código está em `editor/static/play/SOURCE.txt`.

---

## English

An original cinematic platformer for the **Mattel Intellivision**, written in
CP1610 assembly: 12 levels of dungeons and palaces, guards, swords, traps,
gates and pressure plates. It comes with a visual **level editor** (in the
browser) and an **MCP** server so AI agents can make levels too.

**Layout:** `src/` game source (`main.asm`), `levels/` the 12 game levels as
text, `mylevels/level-1.txt` a **demo level** to use as an example in the
editor, `editor/` the level editor ([editor/README.md](editor/README.md)),
`tools/` graphics/level generators, level checker and emulator test runner,
`tests/` scripted emulator tests.

**Needs:** Python 3 with Pillow; jzIntv / SDK-1600 (`as1600`, `bin2rom`,
`jzintv`, looked up in `../jzintv/bin/`); Mattel's `exec.bin` and `grom.bin`
for the native emulator (**not included**). The editor's "Play here" button
runs jzIntv compiled to WebAssembly with free EXEC/GROM replacements and does
not need them.

**Build:** `python tools/levels.py`, then `sh build.sh` → `build/nights.rom`.

**Editor:** `editor.bat` (Windows) or `./editor.sh`, then open
`http://127.0.0.1:8611/` and load `mylevels/level-1.txt` for a full example:
21 rooms with plate-linked gates, traps and a sword to find.

**License:** GPL v3 or later ([LICENSE](LICENSE)). The files in
`editor/static/play/` are jzIntv compiled to WebAssembly, under GPL v2 or
later; see `editor/static/play/SOURCE.txt` for the source.
