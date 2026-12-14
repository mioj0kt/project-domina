class_name BoardTileHoverView
extends Control

# Detecta o mouse sobre casas especiais do tabuleiro (bloqueadas por
# Fortificar, ou as 4 casas centrais quando Zona Sagrada/Casas de Poder
# estão ativas) e mostra um tooltip explicando o efeito e quem ele afeta
# (com o ícone da peça da cor certa).
#
# Usa polling em _process (em vez dos sinais de hover do Control) porque o
# tabuleiro é desenhado via _draw() em BoardRenderer, não são Controls
# individuais por casa — não há "mouse_entered" nativo por casa.

var host: Node2D
var tooltip: BoardTileTooltip
var _last_tile: Vector2i = Vector2i(-999, -999)
# O tooltip só abre depois do mouse parar um instante numa casa (passar o
# mouse por cima do tabuleiro não fica piscando tooltip).
const HOVER_DELAY: float = 0.35
var _rest: float = 0.0
var _shown_tile: Vector2i = Vector2i(-999, -999)
# Gelo Fino intacto cobre o miolo inteiro do tabuleiro: a explicação dele só
# aparece UMA vez por duelo. Depois só as casas trincadas mostram tooltip.
var _thin_ice_explained: bool = false
var _showing_thin_ice: bool = false

func setup(p_host: Node2D) -> void:
	host = p_host
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip = BoardTileTooltip.new()
	add_child(tooltip)
	set_process(true)

func _process(_delta: float) -> void:
	# sem dica de casa durante a passagem para "ele" (a tela inteira vira outra coisa)
	if host == null or host.board == null or (host.get("ele_mode") and host.get("is_starting_match")):
		tooltip.hide_tooltip()
		return

	var board: Board = host.board
	var mouse_pos = get_global_mouse_position()
	var local_pos = mouse_pos - host.board_offset
	var col = int(floor(local_pos.x / host.cell_size))
	var row = int(floor(local_pos.y / host.cell_size))

	if row < 0 or row >= board.rows or col < 0 or col >= board.cols:
		_last_tile = Vector2i(-999, -999)
		_shown_tile = Vector2i(-999, -999)
		tooltip.hide_tooltip()
		return

	var tile = Vector2i(col, row)
	if tile != _last_tile:
		_last_tile = tile
		_rest = 0.0
		_shown_tile = Vector2i(-999, -999)
		tooltip.hide_tooltip()
		return
	if _shown_tile == tile:
		return
	_rest += _delta
	if _rest < HOVER_DELAY:
		return
	_shown_tile = tile

	_showing_thin_ice = false
	var effects = _get_tile_effects(board, row, col)
	if effects.is_empty():
		tooltip.hide_tooltip()
	else:
		tooltip.show_effects(effects, mouse_pos, host.human_team, host.ai_team)
		if _showing_thin_ice:
			_thin_ice_explained = true

func _get_tile_effects(board: Board, row: int, col: int) -> Array:
	var pos = Vector2i(col, row)
	var effects: Array = []

	if board.crystal_tiles.has(pos) and board.scorched_tiles.has(pos):
		var cturns: int = board.scorched_tiles[pos]
		effects.append({
			"title": "CRISTAL ESPELHO",
			"desc": "Ninguém para nesta casa%s. Uma captura que pousaria aqui ricocheteia para a diagonal espelhada." % ("" if cturns > 500 else " por %d turno(s)" % cturns),
			"affects": "both",
			"title_color": Color(0.75, 0.65, 1.0)
		})
	elif board.scorched_tiles.has(pos) and board.water_tiles.has(pos):
		effects.append({
			"title": "GELO AFUNDADO",
			"desc": "O gelo cedeu aqui: nenhuma peça passa ou pousa até o fim do duelo.",
			"affects": "both",
			"title_color": Color(0.7, 0.9, 1.0)
		})
	elif board.scorched_tiles.has(pos) and board.flow_tiles.has(pos):
		effects.append({
			"title": "LAVA ESCORRENDO",
			"desc": "A língua de lava da Ferreira passou aqui: nenhuma peça passa ou pousa. Daqui a pouco ela esfria em basalto.",
			"affects": "both",
			"title_color": Color(1.0, 0.55, 0.25)
		})
	elif board.scorched_tiles.has(pos) and board.crust_tiles.has(pos):
		effects.append({
			"title": "BASALTO",
			"desc": "Lava esfriando: nenhuma peça passa ou pousa por mais um tempo.",
			"affects": "both",
			"title_color": Color(0.85, 0.6, 0.5)
		})
	elif board.scorched_tiles.has(pos) and board.lava_tiles.has(pos):
		effects.append({
			"title": "LAVA",
			"desc": "A ilha de basalto acaba aqui: nenhuma peça passa ou pousa até o fim do duelo.",
			"affects": "both",
			"title_color": Color(1.0, 0.55, 0.25)
		})
	elif board.scorched_tiles.has(pos) and board.ember_tiles.has(pos):
		effects.append({
			"title": "CASA EM BRASA",
			"desc": ("O caldeirão espirrou lava aqui" if IrmaoRotation.duel_of(host, DuelBossCaldeira) != null else "Uma bomba da erupção caiu aqui") + ": nenhuma peça passa ou pousa por %d rodada(s), até a brasa esfriar." % int(board.scorched_tiles[pos]),
			"affects": "both",
			"title_color": Color(1.0, 0.62, 0.32)
		})
	elif board.scorched_tiles.has(pos) and board.snow_tiles.has(pos):
		effects.append({
			"title": "MONTE DE NEVE",
			"desc": "A avalanche deixou neve aqui: nenhuma peça passa ou pousa por %d rodada(s)." % int(board.scorched_tiles[pos]),
			"affects": "both",
			"title_color": Color(0.85, 0.95, 1.0)
		})
	elif board.scorched_tiles.has(pos) and board.sand_tiles.has(pos):
		var sturns: int = board.scorched_tiles[pos]
		effects.append({
			"title": "AREIA SOTERRADA",
			"desc": "Casa coberta de areia %s — nenhuma peça pode passar ou pousar aqui." % ("para sempre" if sturns > 500 else "por %d turno(s)" % sturns),
			"affects": "both",
			"title_color": Color(0.9, 0.75, 0.45)
		})
	elif board.scorched_tiles.has(pos):
		var turns: int = board.scorched_tiles[pos]
		effects.append({
			"title": "FORTIFICAR",
			"desc": "Casa bloqueada por %d turno(s) — nenhuma peca pode passar ou pousar aqui." % turns,
			"affects": "both",
			"title_color": Color(1.0, 0.6, 0.2)
		})

	# Leis do Chefe do Cume.
	if board.thin_ice and row >= 1 and row <= board.rows - 2 and not board.water_tiles.has(pos):
		if board.cracked_tiles.has(pos):
			effects.append({
				"title": "GELO TRINCADO",
				"desc": "Uma peça já saiu daqui. A PRÓXIMA peça que sair desta casa afunda o gelo e a casa fica bloqueada até o fim do duelo (%d de %d buracos)." % [board.water_tiles.size(), board.thin_ice_hole_cap()],
				"affects": "both",
				"title_color": Color(0.7, 0.9, 1.0)
			})
		elif not _thin_ice_explained:
			_showing_thin_ice = true
			effects.append({
				"title": "GELO FINO",
				"desc": "A primeira peça que sair desta casa deixa o gelo trincado; a segunda afunda a casa.",
				"affects": "both",
				"title_color": Color(0.7, 0.9, 1.0)
			})
	if board.ice_tiles.has(pos):
		effects.append({
			"title": "GELO",
			"desc": "Quem PARA aqui com um movimento simples escorrega mais uma casa na mesma direção, se ela estiver livre (nunca até a fileira de coroação). Capturas não escorregam.",
			"affects": "both",
			"title_color": Color(0.7, 0.9, 1.0)
		})
	# Costa do Farol (maré + chefe) e Arquivo das Horas (mecanismo + chefe).
	_add_costa_arquivo_effects(board, pos, effects)
	# Leis do Chefe da Caldeira.
	if board.anvil_tiles.has(pos):
		var cool: int = int(board.anvil_tiles[pos])
		effects.append({
			"title": "BIGORNA" if cool == 0 else "BIGORNA ESFRIANDO",
			"desc": "Peça (sua ou do chefe) que começar a vez do dono aqui é martelada e vira Dama." if cool == 0 \
				else "Acabou de martelar: esquenta de novo em %d rodada(s)." % int(ceil(cool / 2.0)),
			"affects": "both",
			"title_color": Color(1.0, 0.75, 0.35)
		})
	if IrmaoRotation.duel_of(host, DuelBossCaldeira) != null:
		var cd: DuelBossCaldeira = IrmaoRotation.duel_of(host, DuelBossCaldeira)
		if cd.flow_next_tiles().has(pos):
			effects.append({
				"title": "A LAVA CHEGA AQUI",
				"desc": "A lava chega nesta casa no fim do próximo turno do chefe e destrói o que estiver nela. Saia da frente!",
				"affects": "both",
				"title_color": Color(1.0, 0.45, 0.25)
			})
		elif cd.flow_warn_col == col:
			effects.append({
				"title": "COLUNA DA ESCORRIDA",
				"desc": "A lava vai brotar no meio desta coluna e escorrer para cima e para baixo, uma casa por turno do chefe.",
				"affects": "both",
				"title_color": Color(1.0, 0.55, 0.25)
			})
		if cd.cauldron_targets.has(pos):
			effects.append({
				"title": "RESPINGO DO CALDEIRÃO",
				"desc": "No fim da rodada o caldeirão transborda aqui: o que estiver na casa é destruído e ela vira brasa por %d rodadas." % DuelBossCaldeira.CAULDRON_EMBER_ROUNDS,
				"affects": "both",
				"title_color": Color(1.0, 0.5, 0.2)
			})
		if cd.hammer_pos == pos:
			effects.append({
				"title": "MARCADA PELA MARTELADA",
				"desc": "O martelo segue esta peça e cai em %d rodada(s). Se ela estiver sem nenhuma aliada colada na diagonal na hora: Dama perde a coroa (e o chefe ganha uma), peça comum é esmagada. Fugir não adianta: encoste uma aliada." % cd._rounds_to(DuelBossCaldeira.HAMMER_INTERVAL_PLIES),
				"affects": "both",
				"title_color": Color(1.0, 0.45, 0.35)
			})
	var cp: BoardPiece = board.grid[row][col]
	if cp != Board.EMPTY and not cp.is_tree:
		var cdp = IrmaoRotation.duel_of(host, DuelBossCaldeira)
		if cdp is DuelBossCaldeira and cdp.law_id == DuelBossCaldeira.LAW_CROWN_PRICE and board.crown_price_team != 0 \
				and board.crown_price_victim(board.crown_price_team) == pos:
			effects.append({
				"title": "PREÇO DA COROA",
				"desc": "Sua peça mais atrasada. Na próxima vez que uma peça sua virar Dama, esta derrete na forja da Ferreira.",
				"affects": "both",
				"title_color": Color(1.0, 0.6, 0.3)
			})
		if cp.frozen:
			effects.append({
				"title": "CONGELADA",
				"desc": ("Não anda nem captura (mas pode ser capturada). Descongela daqui a %d turno(s) dela." % cp.freeze_turns) if cp.freeze_turns > 0
					else "Não anda nem captura (mas pode ser capturada). Descongela quando uma peça aliada parar colada nela na diagonal.",
				"affects": "both",
				"title_color": Color(0.7, 0.9, 1.0)
			})
		elif cp.frost > 0:
			effects.append({
				"title": "GEADA %d/%d" % [cp.frost, DuelBossCume.FROST_LIMIT],
				"desc": "Parada e sozinha: com %d turnos do dono assim, congela. Mexa a peça ou encoste uma aliada nela." % DuelBossCume.FROST_LIMIT,
				"affects": "both",
				"title_color": Color(0.7, 0.9, 1.0)
			})
		if cp.winded and cp.rooted_turns > 0:
			effects.append({
				"title": "SEM FÔLEGO",
				"desc": "Ficou sem fôlego: fica a próxima jogada parada, recuperando o ar.",
				"affects": "both",
				"title_color": Color(0.8, 0.92, 1.0)
			})
		if cp.polar_shield:
			effects.append({
				"title": "ESCUDO DA AURORA",
				"desc": "A próxima captura contra esta peça falha (quem pulou pousa, ela fica). Some no próximo turno do chefe.",
				"affects": "both",
				"title_color": Color(0.55, 1.0, 0.8)
			})
		for pair in board.rope_pairs:
			if pair.has(cp):
				effects.append({
					"title": "CORDADA",
					"desc": ("Amarrada a outra peça do chefe. Se uma for capturada, a outra é puxada para a casa dela (se estiver a até %d casas). O chefe troca as duplas a cada 4 turnos dele." % Board.ROPE_REACH) if cp.owner_team == board.ai_team_color
						else ("Amarrada a outra peça sua. Se uma for capturada, a outra é puxada para a casa dela (se estiver a até %d casas)." % Board.ROPE_REACH),
					"affects": "both",
					"title_color": Color(0.95, 0.8, 0.55)
				})
				break

	if board.fire_tiles.has(pos):
		effects.append({
			"title": "TERRA QUEIMADA",
			"desc": "Em chamas por %d turno(s) — qualquer peca que POUSE aqui e destruida." % board.fire_tiles[pos],
			"affects": "both",
			"title_color": Color(1.0, 0.5, 0.15)
		})

	if board.trap_tiles.has(pos) and int(board.trap_tiles[pos]["team"]) == board.human_team_color:
		effects.append({
			"title": "MÃO SOMBRIA",
			"desc": "Uma mão de sombra espreita por %d turno(s) — a primeira peça inimiga que pousar aqui é agarrada e perde a próxima jogada." % board.trap_tiles[pos]["turns"],
			"affects": "both",
			"title_color": Color(0.75, 0.55, 0.95)
		})

	if board.quicksand_tiles.has(pos):
		effects.append({
			"title": "AREIA MOVEDIÇA",
			"desc": "Quem POUSA aqui fica preso e perde a próxima jogada (peças suas e do chefe). Muda de lugar a cada 4 rodadas.",
			"affects": "both",
			"title_color": Color(0.85, 0.65, 0.35)
		})

	# Leis do Chefe da Floresta que vivem nas casas CLARAS.
	if board.vine_tiles.has(pos):
		effects.append({
			"title": "CIPÓ",
			"desc": "Peças ao lado do cipó podem atravessá-lo: andam 2 casas em linha reta até o outro lado, se a casa estiver livre. Recuar por ele só vale para quem pode andar para trás. Muda de lugar a cada 4 rodadas.",
			"affects": "both",
			"title_color": Color(0.45, 0.9, 0.4)
		})
	if board.bridge_tiles.has(pos):
		var br: Dictionary = board.bridge_tiles[pos]
		effects.append({
			"title": "PONTE %s" % ("VERTICAL" if br["vertical"] else "LATERAL"),
			"desc": "As pecas dos dois lados ao lado da ponte atravessam para o outro lado: andam 2 casas em linha reta (%s), se a casa de destino estiver livre. Some em %d rodada(s)." % ["cima/baixo" if br["vertical"] else "esquerda/direita", br["turns"]],
			"affects": "both",
			"title_color": Color(0.85, 0.63, 0.25)
		})
	if board.lit_tiles.has(pos):
		effects.append({
			"title": "CASA ACESA",
			"desc": "Acesa por %d turno(s): as pecas de quem a acendeu nas 4 casas de lado nao podem ser capturadas." % board.lit_tiles[pos]["turns"],
			"affects": "player",
			"title_color": Color(1.0, 0.9, 0.45)
		})
	if board.firefly_tiles.has(pos):
		effects.append({
			"title": "VAGA-LUME",
			"desc": "Peças ao lado desta luz (nos 4 lados) não podem ser capturadas. Ela voa 1 casa por rodada; o próximo passo aparece marcado.",
			"affects": "both",
			"title_color": Color(0.95, 1.0, 0.5)
		})
	if board.is_firefly_protected(pos) and board.grid[row][col] != Board.EMPTY and not board.grid[row][col].is_tree:
		effects.append({
			"title": "PROTEGIDA PELA LUZ",
			"desc": "Há uma luz ao lado (vaga-lume ou casa acesa): esta peça não pode ser capturada enquanto ela durar.",
			"affects": "both",
			"title_color": Color(0.95, 1.0, 0.5)
		})
	if board.hungry_roots_team == 0 and board.grid[row][col] != Board.EMPTY and board.grid[row][col].rooted_turns > 0 and not board.grid[row][col].is_tree:
		effects.append({
			"title": "PRESA",
			"desc": "Não pode se mover nem capturar por mais %d turno(s) do dono." % board.grid[row][col].rooted_turns,
			"affects": "both",
			"title_color": Color(0.7, 0.5, 0.9)
		})
	if board.hungry_roots_team != 0 and board.grid[row][col] != Board.EMPTY and board.grid[row][col].rooted_turns > 0:
		effects.append({
			"title": "ENRAIZADA",
			"desc": "Presa pelas Raízes Famintas: não pode se mover por mais %d turno(s)." % board.grid[row][col].rooted_turns,
			"affects": "player",
			"title_color": Color(0.45, 0.85, 0.35)
		})

	if board.is_center_tile(row, col) and board.rule_pipeline != null:
		if board.rule_pipeline.has_rule("sacred_zone"):
			effects.append({
				"title": "ZONA SAGRADA",
				"desc": "Pecas comuns sao promovidas a Dama ao entrar aqui.",
				"affects": _get_rule_affects(board, "sacred_zone"),
				"title_color": Color(0.85, 0.55, 1.0)
			})
		if board.rule_pipeline.has_rule("power_center"):
			effects.append({
				"title": "CASAS DE PODER",
				"desc": "Pecas paradas aqui nao podem ser capturadas por pecas comuns inimigas.",
				"affects": "player",
				"title_color": Color(1.0, 0.85, 0.3)
			})

	return effects

func _get_rule_affects(board: Board, rule_id: String) -> String:
	for r in board.rule_pipeline.active_rules:
		if r.id == rule_id:
			match r.scope:
				RuleCard.Scope.PLAYER_ONLY:
					return "player"
				RuleCard.Scope.AI_ONLY:
					return "enemy"
				RuleCard.Scope.BOTH:
					return "both"
	return "both"

func _fx(title: String, desc: String, col: Color, affects: String = "both") -> Dictionary:
	return {"title": title, "desc": desc, "affects": affects, "title_color": col}

func _add_costa_arquivo_effects(board: Board, pos: Vector2i, effects: Array) -> void:
	var duel = host.current_duel
	var p: BoardPiece = board.grid[pos.y][pos.x] if board.is_valid_pos(pos.y, pos.x) else Board.EMPTY
	var sea := Color(0.6, 0.88, 0.86)
	var brass := Color(0.96, 0.82, 0.44)
	if board.tide_water.has(pos):
		effects.append(_fx("MARÉ", "Casa alagada: peça comum aqui não captura (está nadando). A Dama nada normal. Peça comum que termina 2 jogadas do time na água é puxada pela correnteza para o meio.", sea))
	elif IrmaoRotation.mod_of(host, "tide") != null and IrmaoRotation.mod_of(host, "tide").warning_tiles().has(pos):
		effects.append(_fx("A MARÉ VEM AÍ", "A água chega aqui em %d jogada(s)." % IrmaoRotation.mod_of(host, "tide").plies_to_change(), sea))
	if board.tide_pools.has(pos):
		effects.append(_fx("CARTA NA GARRAFA", "Quem parar aqui pega a garrafa e ganha uma carta aleatória.", sea))
	var dpiece = board.grid[pos.y][pos.x]
	if dpiece != Board.EMPTY and dpiece.is_debris:
		effects.append(_fx("DESTROÇO À DERIVA", "Sobra de naufrágio boiando: bloqueia a casa e acompanha a maré (entra quando ela sobe, sai quando ela desce, e boia ao longo da beira). Pule por cima para quebrar (não é obrigatório).", Color(0.85, 0.75, 0.55)))
	duel = IrmaoRotation.duel_of(host, DuelBossCosta)
	if duel is DuelBossCosta and (duel as DuelBossCosta).law_id == DuelBossCosta.LAW_DEBRIS and pos == (duel as DuelBossCosta).debris_next:
		effects.append(_fx("CHEGA UM DESTROÇO", "A maré traz um destroço para esta casa na próxima chegada.", Color(0.85, 0.75, 0.55)))
	if board.beacon_col >= 0 and pos.x == board.beacon_col:
		effects.append(_fx("FACHO DO FAROL", "Coluna iluminada: só aqui as peças podem ser capturadas nesta rodada.", Color(1.0, 0.86, 0.45)))

	if board.refuge_col >= 0 and pos.x == board.refuge_col:
		effects.append(_fx("REFÚGIO DO FAROL", "O farol do mapa ilumina este duelo: nesta coluna nenhuma peça pode ser capturada (suas e do inimigo). O facho anda uma coluna por rodada.", Color(0.85, 0.95, 1.0)))
	if board.hourglass_tiles.has(pos):
		effects.append(_fx("AMPULHETA", "A primeira peça que parar aqui vira a ampulheta: a Morte Súbita fica parada por 2 rodadas (uma vez por duelo).", brass))
	if IrmaoRotation.mod_of(host, "gears") != null:
		var gm: GearMod = IrmaoRotation.mod_of(host, "gears")
		if gm.block.x >= 0 and pos.x >= gm.block.x and pos.x <= gm.block.x + 1 and pos.y >= gm.block.y and pos.y <= gm.block.y + 1:
			effects.append(_fx("ENGRENAGEM", "Daqui a %d jogada(s) este bloco dá meia-volta: as peças das duas casas escuras trocam de lugar." % gm.plies_to_turn(), brass))
	duel = IrmaoRotation.duel_of(host, DuelBossArquivo)
	if duel is DuelBossArquivo:
		var da: DuelBossArquivo = duel
		if da.law_id == DuelBossArquivo.LAW_PAGE_TURN and da.page_rows.has(pos.y):
			effects.append(_fx("PÁGINA MARCADA", "Esta fileira troca de lugar com a outra marcada daqui a %d jogada(s), com as peças em cima." % da.plies_to(DuelBossArquivo.PAGE_INTERVAL_PLIES), brass))
		if da.law_id == DuelBossArquivo.LAW_REWIND and da.rewind_piece != null and da.rewind_pos == pos:
			effects.append(_fx("MARCA-PÁGINA DO CRONISTA", "A peça do chefe que você capturou aqui volta para esta casa daqui a %d jogada(s), se ela estiver livre." % da.plies_to(DuelBossArquivo.REWIND_INTERVAL_PLIES), Color(0.95, 0.55, 0.5)))
		if da.law_id == DuelBossArquivo.LAW_CLOCK:
			var nb: int = (da.big_hand + 1) % 8
			if da.hand_tiles(nb, true).has(pos) or da.hand_tiles(da.small_hand, false).has(pos):
				effects.append(_fx("LINHA DO PONTEIRO", "No fim do turno do chefe um ponteiro passa aqui: peça sua nesta casa perde a próxima jogada.", brass))
	if p == Board.EMPTY:
		return
	if p.is_crab:
		effects.append(_fx("CARANGUEJO", "Anda de lado a cada rodada e bloqueia a casa. Colado na diagonal numa peça comum sua, belisca: ela perde a próxima jogada.", Color(1.0, 0.6, 0.45)))
	if p.is_shelf:
		effects.append(_fx("ESTANTE COM RODINHAS", "Bloqueia a casa e desliza 2 casas pela coluna a cada 2 rodadas, indo e voltando.", brass))
	if p.anchored:
		effects.append(_fx("ÂNCORA", "Presa: não anda nem captura até uma peça aliada parar colada nela na diagonal.", Color(0.7, 0.8, 0.95)))
	if p.pinched and p.rooted_turns > 0:
		effects.append(_fx("BELISCADA", "Perde a próxima jogada.", Color(1.0, 0.6, 0.45)))
	if p.clocked and p.rooted_turns > 0:
		effects.append(_fx("PERDEU A HORA", "O ponteiro passou por ela: perde a próxima jogada.", brass))
	if p.buoy_turns > 0:
		effects.append(_fx("BÓIA", "Imune à correnteza e captura mesmo na água (%d turno(s))." % p.buoy_turns, sea))
	if p.bookmark_turns > 0:
		effects.append(_fx("MARCA-PÁGINA", "Se for capturada nos próximos %d turno(s), volta para a casa marcada, se estiver livre." % p.bookmark_turns, Color(0.95, 0.55, 0.5)))

