// 1001 Nights level editor -- texts (Português / English).
"use strict";

const I18N = {
  pt: {
    "app.title": "Editor de Fases",
    "lv.mine": "Minhas fases", "lv.official": "Fases do jogo",
    "unsaved": "(não salva)",
    "btn.new": "Nova", "btn.saveAs": "Salvar cópia", "btn.save": "Salvar", "btn.delete": "Excluir",
    "btn.undo": "Desfazer (Ctrl+Z)", "btn.redo": "Refazer (Ctrl+Y)", "btn.test": "Testar fase",
    "btn.testTip": "Monta um cartucho só com esta fase e abre no emulador (F5)",
    "btn.testTip@coco": "Monta um programa só com esta fase e abre no emulador XRoar (F5)",
    "btn.help": "Ajuda", "btn.lang": "Mudar idioma", "level": "Fase",
    "machine": "Máquina", "machine.tip": "A versão do jogo: muda o desenho e o emulador (a fase é a mesma)",
    "palette": "Peças", "zoomIn": "Aumentar zoom", "zoomOut": "Diminuir zoom",
    "tool.pointer": "Ponteiro", "tool.pointerTip": "Nenhuma peça escolhida (Esc)",
    "tool.pointerNote": "Nenhuma peça escolhida: clicar no mapa não muda nada. Escolha uma peça para desenhar; Esc volta para o ponteiro.",
    "msg.pickPiece": "Escolha uma peça à esquerda para desenhar.",
    "msg.pickAgain": "Ctrl+clique de novo na mesma casa para copiar: %1",
    "show.grid": "Grade", "show.ids": "Ids", "show.links": "Ligações", "show.reach": "Alcance", "show.route": "Rota",
    "show.reachTip": "Marca os lugares onde o príncipe consegue ficar de pé",
    "show.routeTip": "Mostra o caminho mais curto até a saída",
    "show.linksTip": "Mostra a ligação de cada placa com o seu portão (passe o mouse numa placa ou portão para destacar)",
    "group.terrain": "Terreno", "group.traps": "Armadilhas", "group.gates": "Portões e placas",
    "group.items": "Itens", "group.deco": "Decoração de paredes", "group.actor": "Personagens",
    "id.phase": "Fase da lâmina",
    "gate.after": "Depois que uma placa o abre", "gate.timed": "Fecha sozinho", "gate.open": "Fica aberto",
    "gate.timedTip": "Fica aberto alguns segundos e fecha de novo (no arquivo: portões 0–7)",
    "gate.openTip": "Fica aberto depois de erguido (no arquivo: portões 8–F)",
    "link.open": "Clique no portão que esta placa abre · Esc: fica a ligação mostrada",
    "link.shut": "Clique no portão que esta placa fecha · Esc: fica a ligação mostrada",
    "hover.timed": "fecha sozinho", "hover.stays": "fica aberto", "hover.plates": "placas: %1",
    "hover.toGate": "portão da sala %1", "hover.toExit": "porta de saída da sala %1", "hover.noGate": "nenhum portão",
    "menu.linkPlate": "Escolher o portão desta placa…",
    "menu.makeOpen": "Mudar o portão para: fica aberto", "menu.makeTimed": "Mudar o portão para: fecha sozinho",
    "msg.linked": "Placa ligada ao portão da sala %1.", "msg.linkedExit": "Placa ligada à porta de saída da sala %1.",
    "msg.placeGate": "Ainda não há portão. Ponha um: a placa se liga a ele sozinha.",
    "msg.adopted": "Placas sem portão ligadas a este portão: %1.",
    "msg.noTimedGate": "Já há 8 portões que fecham sozinhos, o máximo do jogo.",
    "msg.noOpenGate": "Não cabe mais um portão que fica aberto (8 no máximo, contando as portas de saída).",
    "msg.tooManyGates": "A fase já tem 16 portões e portas, o máximo do jogo.",
    "msg.sharedGates": "Havia portões com o mesmo número, o que o jogo não aceita; %1 ganharam um número novo. Confira as placas deles (botão direito na placa → Escolher o portão).",
    "tab.level": "Fase", "tab.check": "Verificação", "tab.campaign": "Campanha",
    "f.name": "Nome (até 20 letras)", "f.theme": "Tema", "f.guard": "Habilidade dos guardas",
    "f.sword": "O príncipe começa com a espada", "f.sorc": "O guarda forte é o feiticeiro (chefe final)",
    "f.notes": "Anotações", "f.file": "Arquivo:",
    "sword.auto": "automático (sim, a não ser que haja uma espada na fase)", "sword.yes": "sim", "sword.no": "não",
    "theme.dungeon": "Masmorra", "theme.palace": "Palácio", "theme.tower": "Torre",
    "official.note": "Esta é uma das 12 fases do jogo. Use “Salvar cópia” para fazer a sua versão.",
    "stat.rooms": "salas", "stat.objects": "objetos", "stat.gates": "portões", "stat.guards": "guardas", "stat.words": "palavras",
    "stat.words@coco": "bytes",
    "room": "Sala", "row": "linha", "col": "coluna", "phase": "fase",
    "hover.ghost": "Clique para criar uma sala aqui",
    "val.checking": "Verificando…", "val.ok": "Fase válida ✓", "val.okWarn": "Fase válida, com %1 aviso(s)",
    "val.bad": "%1 problema(s): a fase não é válida", "val.invalid": "inválida",
    "val.facts": "Lugares alcançáveis: %1 · portões que abrem: %2 · começa com espada: %3",
    "val.help": "O verificador explora a fase com os movimentos do jogo. Clique num item para ver onde está no mapa.",
    "yes": "sim", "no": "não",
    "menu.testRight": "▶ Testar daqui (olhando →)", "menu.testLeft": "▶ Testar daqui (olhando ←)",
    "menu.snapshot": "📷 Ver no emulador", "menu.pick": "Copiar esta peça (Ctrl+clique)",
    "menu.erase": "Apagar %1", "menu.eraseNone": "Apagar peça (a casa já está vazia)",
    "menu.copyRoom": "Copiar sala", "menu.pasteOver": "Colar sala aqui (substitui)", "menu.deleteRoom": "Apagar sala",
    "menu.addRoom": "Criar sala vazia aqui", "menu.addRoomFloors": "Criar sala com piso nas 3 linhas", "menu.pasteRoom": "Colar sala aqui",
    "confirm.deleteRoom": "Apagar esta sala?", "confirm.discard": "Há mudanças não salvas. Descartar?",
    "confirm.official": "Esta é uma fase original do jogo. Substituir o arquivo? (Para fazer uma versão sua, use “Salvar cópia”.)",
    "confirm.deleteLevel": "Mover a fase “%1” para a lixeira (mylevels/.trash)?",
    "confirm.invalidTest": "A verificação encontrou problemas. Testar mesmo assim?",
    "confirm.deleteCamp": "Mover esta campanha para a lixeira (campaigns/.trash)?",
    "msg.noModHere": "Esta peça não aceita decoração nem personagem.",
    "msg.actorFloor": "Personagens precisam de um piso (não vazio, não parede).",
    "msg.decoCovered": "Parede e pilar cobrem a decoração: o jogo não a desenha ali.",
    "msg.decoBones": "Os ossos cobririam essa decoração; ao lado deles só cabe uma tocha.",
    "msg.patchTheme": "Tijolos à mostra não existem no tema Torre.",
    "msg.windowTheme": "Janelas só existem no tema Torre.",
    "msg.tooManyRooms": "No máximo %1 salas por fase.", "msg.lastRoom": "A fase precisa de pelo menos uma sala.",
    "msg.copied": "Sala copiada.", "msg.saved": "Salva em %1", "msg.created": "Fase criada: %1",
    "msg.deleted": "Fase movida para mylevels/.trash", "msg.cantDelete": "Só fases em “Minhas fases” podem ser excluídas.",
    "msg.running": "Abrindo o emulador…", "msg.saveFirst": "Salve a fase primeiro.",
    "msg.campSaved": "Campanha salva.",
    "msg.noServer": "Não consegui falar com o servidor do editor. Ele está rodando? (python editor/server.py)",
    "busy.loading": "Carregando…", "busy.saving": "Salvando…", "busy.building": "Montando o cartucho…",
    "busy.building@coco": "Montando o programa do CoCo…",
    "busy.snapshot": "Rodando no emulador…", "busy.checking": "Verificando as fases…",
    "build.failed": "Não deu para montar o cartucho", "build.failed@coco": "Não deu para montar o programa do CoCo",
    "snap.title": "Sala %1 no emulador", "snap.alt": "Tela do jogo no emulador",
    "new.title": "Nova fase", "new.name": "Nome", "new.theme": "Tema", "new.size": "Tamanho inicial (salas)",
    "new.w": "largura", "new.h": "altura", "new.create": "Criar", "new.defaultName": "MINHA FASE",
    "cancel": "Cancelar", "close": "Fechar",
    "camp.title": "Campanha = a lista de fases do jogo completo, em ordem.",
    "camp.original": "1001 Nights (original)", "camp.new": "Nova campanha", "camp.newName": "Minha aventura",
    "camp.name": "Nome da campanha", "camp.officialNote": "A campanha original não pode ser alterada: crie uma nova (ela começa com as mesmas fases).",
    "camp.add": "Adicionar", "camp.addCur": "Adicionar a fase aberta", "camp.save": "Salvar campanha", "camp.delete": "Excluir",
    "camp.check": "Verificar todas", "camp.build": "Gerar ROM", "camp.play": "▶ Jogar",
    "camp.build@coco": "Gerar programa, disco e fita",
    "btn.play": "Jogar aqui",
    "btn.playTip": "Monta o cartucho e joga nesta página, sem abrir o jzIntv (F5 repete o último teste)",
    "camp.playHere": "▣ Jogar aqui",
    "play.title": "Jogar aqui", "play.restart": "Recomeçar", "play.pause": "Pausar", "play.resume": "Continuar",
    "play.full": "Tela cheia",
    "play.starting": "Iniciando o emulador…",
    "play.running": "Jogando: %1 · ROMs do sistema: %2 · clique no jogo se as teclas não responderem",
    "play.error": "O emulador parou: %1",
    "play.noRom": "Não achei a ROM montada.",
    "play.sound": "Clique aqui ou aperte uma tecla para ligar o som.",
    "play.keys": "Setas ou WASD: mover · Z, Espaço ou Shift: pular (botão de cima) · X, C ou Ctrl: ação (botões de baixo) · P: pausa do jogo · Esc: fechar",
    "play.bios": "ROMs do sistema (EXEC e GROM)",
    "play.biosMini": "Mini EXEC/GROM livres do jzIntv (padrão; as letras do texto ficam um pouco diferentes)",
    "play.biosOwn": "Os meus arquivos exec.bin e grom.bin da Mattel",
    "play.biosPick": "Escolher exec.bin e grom.bin…",
    "play.biosForget": "Esquecer os arquivos",
    "play.biosSaved": "Guardados só neste navegador.", "play.biosNone": "Nenhum arquivo escolhido.",
    "play.biosBad": "Escolha os dois arquivos: exec.bin (8192 bytes) e grom.bin (2048 bytes).",
    "play.biosOk": "Arquivos guardados neste navegador.",
    "play.biosNote": "Os arquivos da Mattel não vêm com o editor. Se você escolher os seus, eles ficam guardados só neste navegador (IndexedDB) e não são enviados a lugar nenhum.",
    "play.biosMiniShort": "mini (livres)", "play.biosOwnShort": "os seus",
    "play.credit": "Emulador: jzIntv, de Joe Zbiciak (licença GPL v2), compilado para WebAssembly.",
    "play.source": "Código-fonte",
    "camp.open": "Abrir no editor", "camp.up": "Subir", "camp.down": "Descer", "camp.remove": "Tirar da campanha",
    "camp.someBad": "%1 fase(s) com problemas.", "camp.allOk": "Todas as fases são válidas.",
    "camp.saveFirst": "Salve a campanha primeiro.", "camp.romOk": "Cartucho pronto:",
    "camp.romOk@coco": "Programa pronto (na mesma pasta: o disco nights.dsk e a fita nights.cas):",
    "camp.space@coco": "Memória do CoCo para as fases",
    "camp.usage@coco": "Fases: %1 bytes · espaço livre: %2 bytes",
    "camp.space": "Espaço de dados do cartucho",
    "camp.usage": "Fases: %1 palavras · espaço livre: %2 palavras", "camp.openFolder": "Abrir pasta",
    "help.title": "Como usar o editor", "help.ref": "Referência do formato (para quem edita o texto)",
    "help.tools": "Ferramentas encontradas:",
    "help.html": `
<h3>Desenhar</h3>
<ul>
<li>Escolha uma peça à esquerda e <b>clique ou arraste</b> no mapa (o ponteiro do mouse mostra a peça). <b>Esc</b> ou o <b>Ponteiro</b> soltam a peça.</li>
<li><b>Shift + arrastar</b>: preenche um retângulo. <b>Ctrl + clique</b> (qualquer um dos dois Ctrl, ou o botão do meio): copia a peça do mapa; de novo na mesma casa, copia a decoração ou o personagem que está nela.</li>
<li><b>Decoração e personagens</b> ficam por cima da peça (uma tocha num piso, um guarda num piso…).</li>
<li>Clique num <b>“+”</b> ao lado de uma sala para criar uma sala nova, vazia (com o botão direito no “+” dá para criar uma já com piso). <b>Botão direito</b> numa sala: apagar a peça (ou só a decoração ou o personagem dela), copiar, colar, apagar a sala, testar dali.</li>
<li><b>Portões e placas:</b> ponha o portão e escolha embaixo da paleta se ele <b>fecha sozinho</b> ou <b>fica aberto</b> depois que uma placa o abre. Depois ponha a placa e clique no portão que ela abre (ou fecha). Passe o mouse numa placa ou num portão para ver a ligação; botão direito na placa troca o portão. Os números dos portões o editor escolhe sozinho.</li>
<li>Teclado: clique no mapa e use as <b>setas</b>; <b>Espaço</b> pinta, <b>Delete</b> apaga (de novo: a decoração que sobrou), <b>I</b> copia a peça, <b>Shift+F10</b> abre o menu.</li>
<li><b>Ctrl+Z / Ctrl+Y</b> desfazer/refazer · <b>Ctrl+S</b> salvar · <b>+ / −</b> ou <b>Ctrl+roda</b> zoom · <b>F5</b> testar.</li>
</ul>
<h3>Verificar</h3>
<p>A cada mudança o verificador do jogo explora a fase com os movimentos do príncipe e diz se a saída pode ser alcançada, se há becos sem saída, pisos soltos que prendem o jogador, portões que dá para pular, lâminas soltas no ar… Clique num item da aba <b>Verificação</b> para ver onde está.</p>
<h3>Testar e jogar</h3>
<ul>
<li><b>Testar fase</b> monta um cartucho só com esta fase (sem tela de título) e abre no emulador jzIntv.</li>
<li><b>Jogar aqui</b> faz o mesmo, mas joga dentro desta página (jzIntv em WebAssembly), sem instalar nada. <b>F5</b> e <b>Testar daqui</b> usam o último modo escolhido.</li>
<li>Botão direito → <b>Testar daqui</b> começa com o príncipe naquele ponto. <b>Ver no emulador</b> mostra a sala como ela fica no jogo.</li>
<li>Na aba <b>Campanha</b> monte a lista de fases do jogo completo, gere a ROM e jogue.</li>
</ul>
<h3>Intellivision ou CoCo</h3>
<p>O jogo existe em duas versões, com as mesmas fases. Escolha a máquina no alto da página: em <b>TRS-80 CoCo</b> o mapa aparece como no CoCo, <b>Testar fase</b> abre o XRoar e a campanha vira um programa <code>.bin</code>, um disco e uma fita. Os limites de cada fase são os mesmos, mas num jogo do CoCo cabem menos fases: umas 14 de 15 salas; ao gerar a campanha, o editor mostra quanto espaço sobra. O <b>Jogar aqui</b> é só do Intellivision. Precisa do XRoar e do asm6809 (veja <code>editor/README.md</code>).</p>
<p class="small">As suas fases ficam em <code>mylevels/</code>, as campanhas em <code>campaigns/</code>, as ROMs em <code>build/editor/</code>. Agentes de IA podem usar o mesmo editor pelo servidor MCP (<code>editor/mcp_server.py</code>).</p>`,
  },
  en: {
    "app.title": "Level Editor",
    "lv.mine": "My levels", "lv.official": "The game's levels",
    "unsaved": "(not saved)",
    "btn.new": "New", "btn.saveAs": "Save copy", "btn.save": "Save", "btn.delete": "Delete",
    "btn.undo": "Undo (Ctrl+Z)", "btn.redo": "Redo (Ctrl+Y)", "btn.test": "Test level",
    "btn.testTip": "Builds a cartridge with just this level and opens it in the emulator (F5)",
    "btn.testTip@coco": "Builds a program with just this level and opens it in the XRoar emulator (F5)",
    "btn.help": "Help", "btn.lang": "Change language", "level": "Level",
    "machine": "Machine", "machine.tip": "The version of the game: sets the look and the emulator (the level is the same)",
    "palette": "Pieces", "zoomIn": "Zoom in", "zoomOut": "Zoom out",
    "tool.pointer": "Pointer", "tool.pointerTip": "No piece chosen (Esc)",
    "tool.pointerNote": "No piece chosen: clicking the map changes nothing. Pick a piece to draw; Esc comes back to the pointer.",
    "msg.pickPiece": "Pick a piece on the left to draw.",
    "msg.pickAgain": "Ctrl+click the same tile again to pick: %1",
    "show.grid": "Grid", "show.ids": "Ids", "show.links": "Links", "show.reach": "Reach", "show.route": "Route",
    "show.reachTip": "Marks the places where the prince can stand",
    "show.routeTip": "Shows the shortest way to the exit",
    "show.linksTip": "Shows which gate each plate works (point at a plate or gate to highlight it)",
    "group.terrain": "Terrain", "group.traps": "Traps", "group.gates": "Gates and plates",
    "group.items": "Items", "group.deco": "Wall decoration", "group.actor": "Characters",
    "id.phase": "Blade phase",
    "gate.after": "Once a plate opens it", "gate.timed": "Shuts by itself", "gate.open": "Stays open",
    "gate.timedTip": "Stays open a few seconds, then shuts again (in the file: gates 0–7)",
    "gate.openTip": "Stays open once raised (in the file: gates 8–F)",
    "link.open": "Click the gate this plate opens · Esc: keep the link shown",
    "link.shut": "Click the gate this plate shuts · Esc: keep the link shown",
    "hover.timed": "shuts by itself", "hover.stays": "stays open", "hover.plates": "plates: %1",
    "hover.toGate": "gate in room %1", "hover.toExit": "exit door in room %1", "hover.noGate": "no gate",
    "menu.linkPlate": "Choose this plate's gate…",
    "menu.makeOpen": "Make the gate stay open", "menu.makeTimed": "Make the gate shut by itself",
    "msg.linked": "Plate linked to the gate in room %1.", "msg.linkedExit": "Plate linked to the exit door in room %1.",
    "msg.placeGate": "There is no gate yet. Put one down: the plate links to it by itself.",
    "msg.adopted": "Plates with no gate now work this one: %1.",
    "msg.noTimedGate": "There are already 8 gates that shut by themselves, the game's limit.",
    "msg.noOpenGate": "No room for another gate that stays open (8 at most, exit doors included).",
    "msg.tooManyGates": "The level already has 16 gates and doors, the game's limit.",
    "msg.sharedGates": "Some gates shared a number, which the game does not accept; %1 got a new one. Check their plates (right-click a plate → Choose this plate's gate).",
    "tab.level": "Level", "tab.check": "Check", "tab.campaign": "Campaign",
    "f.name": "Name (up to 20 letters)", "f.theme": "Theme", "f.guard": "Guard skill",
    "f.sword": "The prince starts with his sword", "f.sorc": "The strong guard is the sorcerer (final boss)",
    "f.notes": "Notes", "f.file": "File:",
    "sword.auto": "automatic (yes, unless the level has a sword to find)", "sword.yes": "yes", "sword.no": "no",
    "theme.dungeon": "Dungeon", "theme.palace": "Palace", "theme.tower": "Tower",
    "official.note": "This is one of the game's 12 levels. Use “Save copy” to make your own version.",
    "stat.rooms": "rooms", "stat.objects": "objects", "stat.gates": "gates", "stat.guards": "guards", "stat.words": "words",
    "stat.words@coco": "bytes",
    "room": "Room", "row": "row", "col": "column", "phase": "phase",
    "hover.ghost": "Click to make a room here",
    "val.checking": "Checking…", "val.ok": "Valid level ✓", "val.okWarn": "Valid level, %1 warning(s)",
    "val.bad": "%1 problem(s): the level is not valid", "val.invalid": "invalid",
    "val.facts": "Reachable places: %1 · gates that open: %2 · starts with sword: %3",
    "val.help": "The checker explores the level with the game's moves. Click an item to see where it is on the map.",
    "yes": "yes", "no": "no",
    "menu.testRight": "▶ Test from here (facing →)", "menu.testLeft": "▶ Test from here (facing ←)",
    "menu.snapshot": "📷 See it in the emulator", "menu.pick": "Pick this piece (Ctrl+click)",
    "menu.erase": "Erase %1", "menu.eraseNone": "Erase piece (the tile is already empty)",
    "menu.copyRoom": "Copy room", "menu.pasteOver": "Paste room here (replace)", "menu.deleteRoom": "Delete room",
    "menu.addRoom": "Make an empty room here", "menu.addRoomFloors": "Make a room with floor on all 3 rows", "menu.pasteRoom": "Paste room here",
    "confirm.deleteRoom": "Delete this room?", "confirm.discard": "There are unsaved changes. Discard them?",
    "confirm.official": "This is one of the game's own levels. Overwrite its file? (To make your own version, use “Save copy”.)",
    "confirm.deleteLevel": "Move level “%1” to the trash (mylevels/.trash)?",
    "confirm.invalidTest": "The checker found problems. Test anyway?",
    "confirm.deleteCamp": "Move this campaign to the trash (campaigns/.trash)?",
    "msg.noModHere": "This piece takes no decoration or character.",
    "msg.actorFloor": "Characters need a floor (not empty, not a wall).",
    "msg.decoCovered": "Walls and pillars cover decorations: the game does not draw them there.",
    "msg.decoBones": "The bones would cover that decoration; only a torch fits beside them.",
    "msg.patchTheme": "Wall patches do not exist in the Tower theme.",
    "msg.windowTheme": "Windows exist only in the Tower theme.",
    "msg.tooManyRooms": "At most %1 rooms per level.", "msg.lastRoom": "A level needs at least one room.",
    "msg.copied": "Room copied.", "msg.saved": "Saved as %1", "msg.created": "Level created: %1",
    "msg.deleted": "Level moved to mylevels/.trash", "msg.cantDelete": "Only levels under “My levels” can be deleted.",
    "msg.running": "Opening the emulator…", "msg.saveFirst": "Save the level first.",
    "msg.campSaved": "Campaign saved.",
    "msg.noServer": "Could not reach the editor's server. Is it running? (python editor/server.py)",
    "busy.loading": "Loading…", "busy.saving": "Saving…", "busy.building": "Building the cartridge…",
    "busy.building@coco": "Building the CoCo program…",
    "busy.snapshot": "Running the emulator…", "busy.checking": "Checking the levels…",
    "build.failed": "The cartridge could not be built", "build.failed@coco": "The CoCo program could not be built",
    "snap.title": "Room %1 in the emulator", "snap.alt": "The game's screen in the emulator",
    "new.title": "New level", "new.name": "Name", "new.theme": "Theme", "new.size": "Starting size (rooms)",
    "new.w": "width", "new.h": "height", "new.create": "Create", "new.defaultName": "MY LEVEL",
    "cancel": "Cancel", "close": "Close",
    "camp.title": "Campaign = the list of levels of the full game, in order.",
    "camp.original": "1001 Nights (original)", "camp.new": "New campaign", "camp.newName": "My adventure",
    "camp.name": "Campaign name", "camp.officialNote": "The original campaign cannot be changed: make a new one (it starts with the same levels).",
    "camp.add": "Add", "camp.addCur": "Add the open level", "camp.save": "Save campaign", "camp.delete": "Delete",
    "camp.check": "Check all", "camp.build": "Build ROM", "camp.play": "▶ Play",
    "camp.build@coco": "Build program, disk and tape",
    "btn.play": "Play here",
    "btn.playTip": "Build the cartridge and play it in this page, without opening jzIntv (F5 repeats the last test)",
    "camp.playHere": "▣ Play here",
    "play.title": "Play here", "play.restart": "Restart", "play.pause": "Pause", "play.resume": "Resume",
    "play.full": "Full screen",
    "play.starting": "Starting the emulator…",
    "play.running": "Playing: %1 · system ROMs: %2 · click the game if keys do nothing",
    "play.error": "The emulator stopped: %1",
    "play.noRom": "Could not find the built ROM.",
    "play.sound": "Click here or press a key to turn the sound on.",
    "play.keys": "Arrows or WASD: move · Z, Space or Shift: jump (top button) · X, C or Ctrl: action (lower buttons) · P: game pause · Esc: close",
    "play.bios": "System ROMs (EXEC and GROM)",
    "play.biosMini": "jzIntv's free mini EXEC/GROM (default; text letters look a little different)",
    "play.biosOwn": "My own Mattel exec.bin and grom.bin",
    "play.biosPick": "Choose exec.bin and grom.bin…",
    "play.biosForget": "Forget the files",
    "play.biosSaved": "Kept in this browser only.", "play.biosNone": "No files chosen.",
    "play.biosBad": "Choose both files: exec.bin (8192 bytes) and grom.bin (2048 bytes).",
    "play.biosOk": "Files kept in this browser.",
    "play.biosNote": "Mattel's files do not come with the editor. If you choose yours, they stay in this browser only (IndexedDB) and are never sent anywhere.",
    "play.biosMiniShort": "mini (free)", "play.biosOwnShort": "yours",
    "play.credit": "Emulator: jzIntv by Joe Zbiciak (GPL v2 license), compiled to WebAssembly.",
    "play.source": "Source code",
    "camp.open": "Open in the editor", "camp.up": "Move up", "camp.down": "Move down", "camp.remove": "Remove from campaign",
    "camp.someBad": "%1 level(s) with problems.", "camp.allOk": "All levels are valid.",
    "camp.saveFirst": "Save the campaign first.", "camp.romOk": "Cartridge ready:",
    "camp.romOk@coco": "Program ready (in the same folder: the disk nights.dsk and the tape nights.cas):",
    "camp.space@coco": "The CoCo's memory for levels",
    "camp.usage@coco": "Levels: %1 bytes · free space: %2 bytes",
    "camp.space": "Cartridge data space",
    "camp.usage": "Levels: %1 words · free space: %2 words", "camp.openFolder": "Open folder",
    "help.title": "How to use the editor", "help.ref": "Format reference (for editing the text)",
    "help.tools": "Tools found:",
    "help.html": `
<h3>Drawing</h3>
<ul>
<li>Pick a piece on the left and <b>click or drag</b> on the map (the mouse pointer shows the piece). <b>Esc</b> or the <b>Pointer</b> let go of it.</li>
<li><b>Shift + drag</b>: fill a rectangle. <b>Ctrl + click</b> (either Ctrl key, or the middle button): pick the piece from the map; again on the same tile, pick the decoration or character on it.</li>
<li><b>Decorations and characters</b> sit on top of a piece (a torch on a floor, a guard on a floor…).</li>
<li>Click a <b>“+”</b> next to a room to make a new, empty room (right-click the “+” for one with floors already in). <b>Right-click</b> a room: erase the piece (or just its decoration or character), copy, paste, delete the room, test from there.</li>
<li><b>Gates and plates:</b> put the gate down and choose under the palette whether it <b>shuts by itself</b> or <b>stays open</b> once a plate opens it. Then put the plate down and click the gate it opens (or shuts). Point at a plate or gate to see its link; right-click a plate to change its gate. The editor picks the gate numbers itself.</li>
<li>Keyboard: click the map and use the <b>arrows</b>; <b>Space</b> paints, <b>Delete</b> erases (again: the decoration left behind), <b>I</b> picks, <b>Shift+F10</b> opens the menu.</li>
<li><b>Ctrl+Z / Ctrl+Y</b> undo/redo · <b>Ctrl+S</b> save · <b>+ / −</b> or <b>Ctrl+wheel</b> zoom · <b>F5</b> test.</li>
</ul>
<h3>Checking</h3>
<p>After every change the game's checker explores the level with the prince's moves and tells whether the exit can be reached, whether there are soft-locks, loose floors that strand the player, gates that can be jumped over, blades hanging in the air… Click an item in the <b>Check</b> tab to see where it is.</p>
<h3>Testing and playing</h3>
<ul>
<li><b>Test level</b> builds a cartridge with only this level (no title screen) and opens it in the jzIntv emulator.</li>
<li><b>Play here</b> does the same but plays inside this page (jzIntv as WebAssembly), nothing to install. <b>F5</b> and <b>Test from here</b> use whichever of the two you chose last.</li>
<li>Right-click → <b>Test from here</b> starts with the prince on that spot. <b>See it in the emulator</b> shows the room as the game draws it.</li>
<li>In the <b>Campaign</b> tab, list the levels of the full game, build the ROM and play.</li>
</ul>
<h3>Intellivision or CoCo</h3>
<p>The game comes in two versions, with the same levels. Choose the machine at the top of the page: with <b>TRS-80 CoCo</b> the map looks as on the CoCo, <b>Test level</b> opens XRoar, and a campaign becomes a <code>.bin</code> program, a disk and a tape. A level has the same limits on both, but a CoCo game holds fewer levels: about 14 of 15 rooms; when it builds the campaign, the editor shows how much room is left. <b>Play here</b> is for the Intellivision only. It needs XRoar and asm6809 (see <code>editor/README.md</code>).</p>
<p class="small">Your levels are in <code>mylevels/</code>, campaigns in <code>campaigns/</code>, ROMs in <code>build/editor/</code>. AI agents can use the same editor through the MCP server (<code>editor/mcp_server.py</code>).</p>`,
  },
};

// Portuguese descriptions of the palette pieces (English ones come from the server)
const TIPS_PT = {
  "type.": "Nada onde pisar: o príncipe cai.", "type_": "Piso comum.", "type#": "Bloco sólido; bloqueia passagem e queda.",
  "type|": "Piso com pilar; o príncipe passa na frente/atrás.", "type~": "Cai quando alguém pisa nele.",
  "typer": "Piso com entulho.", "typek": "Piso com ossos de um esqueleto. Como decoração, só cabe a tocha.", "type^": "Matam quem cai em cima; passos cuidadosos (segure A) passam.",
  "typeC": "Precisa de uma parede em cima. O id é a fase (0–F) do movimento.",
  "typeG": "Uma placa o abre. Escolha abaixo se ele fecha sozinho depois ou fica aberto.",
  "typeg": "Começa aberto; uma placa que fecha o fecha. Escolha abaixo o que faz depois de reaberto.",
  "typeP": "Depois de pôr, clique no portão (ou porta de saída) que ela abre.",
  "typeD": "Depois de pôr, clique no portão que ela fecha.",
  "typeE": "Fica aberta depois que uma placa ligada a ela a abre.",
  "typeh": "Recupera um ponto de vida.", "typeL": "Um ponto de vida a mais, para sempre.",
  "typex": "Tira um ponto de vida.", "typef": "Quedas lentas e seguras por um tempo.",
  "types": "O príncipe pega a espada (como na fase 1).",
  "mod.": "Tira a decoração ou o personagem de uma peça.", "modt": "Em pisos.", "modb": "Só masmorra e palácio.", "modw": "Só torre.",
  "mod@": "Exatamente um por fase.", "moda": "Exatamente um por fase.",
  "mod>": "No máximo um guarda por sala.", "mod<": "No máximo um guarda por sala.",
  "mod}": "+2 pontos de vida.", "mod{": "+2 pontos de vida.",
};
// English ones the editor words differently from the server's (which speak of the file's numbers)
const TIPS_EN = {
  "typeG": "A plate opens it. Choose below whether it shuts again by itself or stays open.",
  "typeg": "Starts open; a drop plate shuts it. Choose below what it does once raised again.",
  "typeP": "After putting it down, click the gate (or exit door) it opens.",
  "typeD": "After putting it down, click the gate it shuts.",
  "typeE": "Stays open once a plate linked to it opens it.",
};

// "key@coco" is what a text says when the CoCo is the machine chosen
function tr(key, ...args) {
  const lang = (typeof S !== "undefined" && S.lang) || "en";
  if (typeof S !== "undefined" && S.machine === "coco" && I18N.en[key + "@coco"]) key += "@coco";
  let s = (I18N[lang] && I18N[lang][key]) || I18N.en[key] || key;
  args.forEach((a, i) => { s = s.split("%" + (i + 1)).join(String(a)); });
  return s;
}

// checker / converter messages (English, from tools/check.py and
// tools/levels.py) -> Portuguese
const MSG_PT = [
  [/^(\w+) not found at (.*) \(set it in editor\/config\.json\)$/, "$1 não encontrado em $2 (indique o caminho em editor/config.json)"],
  [/(\d+) levels, the CoCo has room for (\d+)/, "$1 fases; no CoCo cabem $2"],
  [/^the levels take (\d+) bytes, the CoCo has room for (\d+)$/, "as fases ocupam $1 bytes; no CoCo cabem $2"],
  [/^The levels do not fit in the CoCo's memory: remove levels or rooms\.$/, "As fases não cabem na memória do CoCo: tire fases ou salas."],
  [/^the CoCo has no letter for (.*): blank in the name$/, "o CoCo não tem letra para $1: fica em branco no nome"],
  [/^level (\d+) \((.*)\): /, "fase $1 ($2): "],
  [/room (\d+) r(\d) c(\d)/g, "sala $1 (linha $2, coluna $3)"],
  [/room (\d+) tile (\d+)/g, "sala $1, peça $2"],
  [/^the exit cannot be reached$/, "a saída não pode ser alcançada"],
  [/^route: (.*?)   guards in: (.*)$/, "rota pelas salas: $1   ·   guardas nas salas: $2"],
  [/^empty tile above a wall at (.*) \(put a floor there\)$/, "vazio sobre uma parede em $1 (coloque um piso)"],
  [/^blade at (.*) hangs in the air \(put a wall above it\)$/, "lâmina em $1 está solta no ar (coloque uma parede em cima)"],
  [/^gate (\w) at (.*) can be jumped over from above \(put a wall there\)$/, "o portão $1 em $2 pode ser pulado por cima (coloque uma parede acima)"],
  [/^guard in room (\d+) stands on nothing$/, "o guarda da sala $1 está sem chão"],
  [/^something can fall onto the gate\/exit at (.*)$/, "algo pode cair sobre o portão/saída em $1"],
  [/^SOFT-LOCK: stuck for good at (\d+) places: (.*)$/, "BECO SEM SAÍDA: o jogador fica preso para sempre em $1 lugares: $2"],
  [/^(.*)  \(gates open: (.*)\)$/, "$1  (portões abertos: $2)"],
  [/^hurt: (.*) -> (.*) \((\D+)(\d)\)$/, "dano: $1 → $2 (queda de $4 andar(es))"],
  [/^loose floor at (.*) can strand the player at (\d+) places, e\.g\. (.*)$/, "o piso solto em $1 pode deixar o jogador preso em $2 lugares, ex.: $3"],
  [/^loose floor of (.*) falls onto a plate$/, "o piso solto da $1 cai sobre uma placa"],
  [/^plate at (.*) -> gate (\w) at (.*): no path$/, "placa em $1 → portão $2 em $3: sem caminho"],
  [/^plate at (.*) -> gate (\w) at (.*): (\d+) moves$/, "placa em $1 → portão $2 em $3: $4 movimentos (longe; o portão fecha de novo)"],
  [/^unreachable plate at (.*)$/, "placa inalcançável em $1"],
  [/^unreachable potion at (.*)$/, "poção inalcançável em $1"],
  [/^unreachable sword at (.*)$/, "espada inalcançável em $1"],
  [/^guards in rooms (.*) but the prince has no sword and cannot find one.*$/, "há guardas nas salas $1, mas o príncipe não tem espada nem consegue achar uma (marque “começa com a espada” ou ponha uma espada na fase)"],
  [/no player start/, "falta o início do príncipe"],
  [/two player starts/, "há dois inícios do príncipe"],
  [/too many rooms \((\d+)\)/, "salas demais ($1; máximo 31)"],
  [/only one guard per room/, "só um guarda por sala"],
  [/actor needs a floor/, "personagem precisa de um piso"],
  [/gate id (\w) used twice/, "o id de portão $1 foi usado duas vezes"],
  [/plate in (.*) opens missing gate (\w)/, "a placa em $1 abre o portão $2, que não existe"],
  [/too many dynamic objects \((\d+) > 32\)/, "objetos demais ($1; máximo 32: pisos soltos, poções, espadas)"],
  [/loose floor (.*) lands on loose floor/, "o piso solto $1 cai sobre outro piso solto"],
  [/is not available in this theme.*$/, "não existe neste tema"],
  [/the name must be at most 20.*$/, "o nome pode ter no máximo 20 letras, números ou pontuação"],
  [/\broom (\d+)/g, "sala $1"],
];
function trMsg(s) {
  if (typeof S === "undefined" || S.lang !== "pt") return s;
  for (const [re, rep] of MSG_PT) s = s.replace(re, rep);
  return s;
}
