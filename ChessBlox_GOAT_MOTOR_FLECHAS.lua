--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")

local lp = Players.LocalPlayer
local ChessFolder = ReplicatedStorage:FindFirstChild("Chess")
local ChessSharedFolder = ReplicatedStorage:FindFirstChild("ChessShared")
local ChessRemotesFolder = ReplicatedStorage:FindFirstChild("ChessRemotes")
local CkConnectionsFolder = ReplicatedStorage:FindFirstChild("Connections")
local CkModulesFolder = ReplicatedStorage:FindFirstChild("Modules")

-- Esta compilacion esta dedicada exclusivamente a ChessBlox.
local IS_ROCHESS = false
local IS_CHESSBLOX = ChessSharedFolder ~= nil
	and ChessRemotesFolder ~= nil
	and ChessSharedFolder:FindFirstChild("ChessEngine") ~= nil
local IS_CHESS_COOKIE = false
local IS_CHESSDUELS = false

assert(IS_CHESSBLOX, "[ChessBlox GOAT] Abre ChessBlox antes de ejecutar este script.")

local GAME_KEY = IS_ROCHESS and "rochess" or (IS_CHESSBLOX and "chessblox" or (IS_CHESS_COOKIE and "chesscookie" or "chessduels"))
local GAME_TITLE = IS_ROCHESS and "RoChess" or (IS_CHESSBLOX and "ChessBlox" or (IS_CHESS_COOKIE and "CHESS!" or "ChessDuels"))

local Engine: any = nil

local env = (type(getgenv) == "function" and getgenv()) or _G
if type(env.SonChessCleanup) == "function" then
	pcall(env.SonChessCleanup)
end

local App: any = nil
local RoConfig: any = nil
local RoCosmetics: any = nil
local RoBoardView: any = nil

local CdBot: any = nil
local CdProgression: any = nil
local CdLessons: any = nil
local CdCosmetics: any = nil
local CdTheme: any = nil
local CdBoardView: any = nil
local CdCollection: any = nil
local CdAction: any = nil

local CbEngine: any = nil
local CbRemotes: any = nil

local CK: any = { lastScan = 0 }

if IS_ROCHESS then
	local rc = ReplicatedStorage:WaitForChild("ChessClient")
	Engine = require((ChessFolder or ReplicatedStorage:WaitForChild("Chess")):WaitForChild("Engine"))
	App = require(rc:WaitForChild("App"))
	RoConfig = require((ChessFolder :: Instance):WaitForChild("Config"))
	RoCosmetics = require((ChessFolder :: Instance):WaitForChild("Cosmetics"))
	RoBoardView = require(rc:WaitForChild("BoardView"))
elseif IS_CHESSBLOX then
	-- Dependencia de ajedrez necesaria para validar movimientos.
	CbEngine = require((ChessSharedFolder :: Instance):WaitForChild("ChessEngine"))
	CbRemotes = ChessRemotesFolder
elseif IS_CHESS_COOKIE then
	CK.connections = CkConnectionsFolder
	CK.boardMod = require((CkModulesFolder :: Instance):WaitForChild("Board"))
	CK.assets = ReplicatedStorage:WaitForChild("Assets")
else
	local ps = lp:FindFirstChildOfClass("PlayerScripts") or lp:FindFirstChild("PlayerScripts") or lp:WaitForChild("PlayerScripts", 15)
	local cc = (ps :: Instance):WaitForChild("ChessClient")
	Engine = require((ChessFolder or ReplicatedStorage:WaitForChild("Chess")):WaitForChild("Engine"))
	CdBot = require((ChessFolder :: Instance):WaitForChild("Bot"))
	CdProgression = require((ChessFolder :: Instance):WaitForChild("Progression"))
	CdLessons = require((ChessFolder :: Instance):WaitForChild("Lessons"))
	CdCosmetics = require((ChessFolder :: Instance):WaitForChild("Cosmetics"))
	CdTheme = require((ChessFolder :: Instance):WaitForChild("Theme"))
	CdBoardView = require(cc:WaitForChild("BoardView"))
	CdCollection = require(cc:WaitForChild("Collection"))
	CdAction = ReplicatedStorage:WaitForChild("ChessRemotes"):WaitForChild("Action")
end

local CFG = {
	HintEnabled = true,
	LiveHint = true,
	ShowTop2Arrow = false,
	NotifyHints = false,

	AutoPlayEnabled = false,
	ApiProvider = "Offline AlphaBeta",
	Depth = 8,
	StrictEngine = true,
	MoveDelay = 0.4,
	HumanJitter = 0.1,
	PuzzleDelay = 0.35,

	QuestMatchMode = "Bot (Fast)",
	AutoQuestRunning = false,
	QuickFarmTarget = IS_ROCHESS and "Ranked 3+0 (Blitz)" or (IS_CHESSBLOX and "Bot Match (Auto)" or (IS_CHESS_COOKIE and "Bot Match (Solaris)" or "Ranked Blitz")),
	QuickFarmRunning = false,
	AutoPuzzleRunning = false,
	AutoMatchRunning = false,
	AutoLessonRunning = false,
	MatchDelay = 1.8,

	HideName = true,
	HintColor = Color3.fromRGB(255, 145, 0),
	FromColor = Color3.fromRGB(52, 211, 153),
	ToColor = Color3.fromRGB(255, 145, 0),
	Top2Color = Color3.fromRGB(56, 189, 248),
	DisplayName = "SonHub Hidden",
}

local alive = true
local connections: { RBXScriptConnection } = {}
local nameShieldConns: { RBXScriptConnection } = {}
local hintResizeConn: RBXScriptConnection? = nil

local BoardViewInstance: any = nil
local GameCtx: any = nil
local PuzzleViewInst: any = nil
local GameViewInst: any = nil
local LessonViewInst: any = nil
local lastGcScanAt = 0

local CbTablesMap: any = nil
local CbClientG: any = nil
local CbMySeat: any = nil
local CbRenderFn: any = nil
local CbBoard2DApi: BindableFunction? = nil
local CbPuzzleStartMode: any = nil
local CbPuzzleSubmit: any = nil
local CbPuzzleState: any = nil
local Cb3DHintFolder: Folder? = nil
local lastCbScanAt = 0
local cbCache: { [string]: any } = {}

local hintGui: Frame? = nil
local currentHintResult: any = nil

local evalCache: { [string]: any } = {}
local cacheOrder: { string } = {}
local pendingByFen: { [string]: { done: boolean, result: any } } = {}
local moveLensCooldownUntil = 0
local chessApiCooldownUntil = 0

local requestSeq = 0
local syncSeq = 0
local lastBoardKey: string? = nil
local lastHintFen: string? = nil
local lastAutoFen: string? = nil
local inFlightAutoFen: string? = nil
local inFlightHintFen: string? = nil
local puzzlesSolvedInSession = 0

local Window: any = nil
local HintStatusPara: any = nil
local QuestGoalsPara: any = nil
local QuestStatusPara: any = nil
local AutoPlayToggleCtrl: any = nil
local AutoQuestToggleCtrl: any = nil
local QuickFarmToggleCtrl: any = nil
local paraCache: { [any]: string } = {}

local PIECE_CODES = { [1] = "P", [2] = "N", [3] = "B", [4] = "R", [5] = "Q", [6] = "K" }
local PIECE_VALUES = { [1] = 100, [2] = 320, [3] = 330, [4] = 500, [5] = 900, [6] = 20000 }
local PROMO_TO_ID = { n = 2, b = 3, r = 4, q = 5 }
local ID_TO_PROMO = { [2] = "N", [3] = "B", [4] = "R", [5] = "Q" }

local ALLOWED_ROCHESS_KINDS: { [string]: boolean } = {
	online = true,
	bot = true,
	puzzle = true,
	rush = true,
}

local PST_KNIGHT = {
	-50,-40,-30,-30,-30,-30,-40,-50, -40,-20,  0,  0,  0,  0,-20,-40,
	-30,  0, 10, 15, 15, 10,  0,-30, -30,  5, 15, 20, 20, 15,  5,-30,
	-30,  0, 15, 20, 20, 15,  0,-30, -30,  5, 10, 15, 15, 10,  5,-30,
	-40,-20,  0,  5,  5,  0,-20,-40, -50,-40,-30,-30,-30,-30,-40,-50,
}

local PST_PAWN = {
	 0,  0,  0,  0,  0,  0,  0,  0,  50, 50, 50, 50, 50, 50, 50, 50,
	10, 10, 20, 30, 30, 20, 10, 10,   5,  5, 10, 25, 25, 10,  5,  5,
	 0,  0,  0, 20, 20,  0,  0,  0,   5, -5,-10,  0,  0,-10, -5,  5,
	 5, 10, 10,-20,-20, 10, 10,  5,   0,  0,  0,  0,  0,  0,  0,  0,
}

local httpRequest = (function()
	for _, fn in ipairs({
		env.request,
		request,
		http_request,
		type(syn) == "table" and syn.request or nil,
		type(http) == "table" and http.request or nil,
	}) do
		if type(fn) == "function" then
			return fn
		end
	end
	return nil
end)()

local setIdentityFn = env.setthreadidentity or setthreadidentity or env.setidentity or setidentity
local getUpvaluesFn = env.getupvalues or getupvalues or (type(debug) == "table" and debug.getupvalues or nil)
local getConnectionsFn = env.getconnections or getconnections
local fireSignalFn = env.firesignal or firesignal
local hookMetamethodFn = env.hookmetamethod or hookmetamethod
local newCClosureFn = env.newcclosure or newcclosure
local checkCallerFn = env.checkcaller or checkcaller
local getNamecallMethodFn = env.getnamecallmethod or getnamecallmethod
local writeFileFn = env.writefile or writefile
local readFileFn = env.readfile or readfile
local isFileFn = env.isfile or isfile
local queueOnTeleportFn = env.queue_on_teleport or queue_on_teleport or env.queueonteleport or queueonteleport
	or (type(syn) == "table" and syn.queue_on_teleport or nil)

local function elevateIdentity()
	if type(setIdentityFn) == "function" then
		pcall(setIdentityFn, 8)
	end
end

local function httpRequestJson(url: string, method: string?, bodyTable: any?, timeoutSec: number?): (boolean, any, number)
	if not httpRequest then
		return false, "no http", 0
	end
	local reqMethod = method or "GET"
	local reqData: { [string]: any } = {
		Url = url,
		Method = reqMethod,
		Headers = {
			["Accept"] = "application/json",
			["User-Agent"] = "SonChess/6.2",
		},
	}
	if bodyTable ~= nil then
		reqData.Headers["Content-Type"] = "application/json"
		reqData.Body = HttpService:JSONEncode(bodyTable)
	end

	local t0 = os.clock()
	local done = false
	local okReq, resData: any = false, nil

	task.spawn(function()
		local ok, res = pcall(httpRequest, reqData)
		okReq = ok
		resData = res
		done = true
	end)

	local limit = timeoutSec or 4.5
	local deadline = t0 + limit
	while not done and alive and os.clock() < deadline do
		task.wait(0.045)
	end
	local elapsed = os.clock() - t0
	if not done then
		return false, "timeout", elapsed
	end
	if not okReq or type(resData) ~= "table" then
		return false, "req failed", elapsed
	end
	local status = tonumber(resData.StatusCode or resData.Status or resData.status_code or resData.status) or 0
	local body = resData.Body or resData.body
	if status ~= 200 or type(body) ~= "string" or #body == 0 then
		return false, "http " .. tostring(status), elapsed
	end
	local decOk, data = pcall(HttpService.JSONDecode, HttpService, body)
	if not decOk or type(data) ~= "table" then
		return false, "bad json", elapsed
	end
	return true, data, elapsed
end

local function isGuiActuallyVisible(gui: Instance?): boolean
	local cur: Instance? = gui
	while cur do
		if cur:IsA("GuiObject") then
			if not cur.Visible then return false end
		elseif cur:IsA("LayerCollector") then
			return cur.Enabled
		end
		cur = cur.Parent
	end
	return false
end

local function sq64ToAlg(sq: number): string
	return string.char(97 + (sq - 1) % 8) .. tostring((sq - 1) // 8 + 1)
end

local function algToSq64(sqStr: string): number?
	if #sqStr ~= 2 then return nil end
	local f = string.byte(sqStr, 1) - 97
	local r = tonumber(string.sub(sqStr, 2, 2))
	if not r or f < 0 or f > 7 or r < 1 or r > 8 then return nil end
	return (r - 1) * 8 + f + 1
end

local function countPiecesAndKings64(board64: { number }): (number, number, number)
	local total, wk, bk = 0, 0, 0
	for i = 1, 64 do
		local p = board64[i] or 0
		if p ~= 0 then
			total += 1
			if p == 6 then wk += 1 elseif p == -6 then bk += 1 end
		end
	end
	return total, wk, bk
end

local function sanitizeFen64(fen: string?, board64: { number }?, turn: number?): string?
	if type(fen) ~= "string" or #fen == 0 then return nil end
	if not board64 then return fen end
	local parts = string.split(fen, " ")
	if #parts < 4 then return fen end

	local castle = parts[3] or "-"
	if castle ~= "-" then
		local out = ""
		if castle:find("K", 1, true) and board64[5] == 6 and board64[8] == 4 then out ..= "K" end
		if castle:find("Q", 1, true) and board64[5] == 6 and board64[1] == 4 then out ..= "Q" end
		if castle:find("k", 1, true) and board64[61] == -6 and board64[64] == -4 then out ..= "k" end
		if castle:find("q", 1, true) and board64[61] == -6 and board64[57] == -4 then out ..= "q" end
		parts[3] = (out ~= "") and out or "-"
	end

	local epStr = parts[4] or "-"
	if epStr ~= "-" then
		local epSq = algToSq64(epStr)
		local t = turn or (parts[2] == "b" and -1 or 1)
		local validEp = false
		if epSq then
			local epFile = (epSq - 1) % 8
			local rankSq = epSq - 8 * t
			for _, df in ipairs({ -1, 1 }) do
				local nf = epFile + df
				if nf >= 0 and nf <= 7 then
					local adj = rankSq + df
					if adj >= 1 and adj <= 64 and board64[adj] == t then
						validEp = true
						break
					end
				end
			end
		end
		if not validEp then parts[4] = "-" end
	end

	parts[5] = parts[5] or "0"
	parts[6] = parts[6] or "1"
	return table.concat(parts, " ")
end

local function cachePut(key: string, value: any)
	if not evalCache[key] then
		table.insert(cacheOrder, key)
		if #cacheOrder > 300 then
			local oldest = table.remove(cacheOrder, 1)
			if oldest then evalCache[oldest] = nil end
		end
	end
	evalCache[key] = value
end

local function formatCpEval(cp: number): string
	local pawns = cp / 100
	return (pawns >= 0) and string.format("+%.2f", pawns) or string.format("%.2f", pawns)
end

type NormMove = {
	uci: string,
	from64: number,
	to64: number,
	promo: number,
	san: string?,
	raw: any,
}

type StateSnapshot = {
	fen: string?,
	board64: { number },
	turn: number,
	legalMoves: { NormMove },
	bv: any,
}

local function isValidCdBoardView(bv: any): boolean
	return type(bv) == "table"
		and type(bv.cells) == "table"
		and typeof(bv.frame) == "Instance"
		and bv.frame.Parent ~= nil
		and type(bv.state) == "table"
		and type(bv.state.board) == "table"
end

local function scoreCdBoardView(bv: any): number
	if not isValidCdBoardView(bv) then return -1 end
	local score = 0
	if isGuiActuallyVisible(bv.frame) then score += 100 elseif bv.frame.Visible then score += 20 end
	if type(bv.onMove) == "function" then score += 30 end
	if type(bv.legal) == "table" and #bv.legal > 0 then score += 50 end
	if bv.side == 1 or bv.side == -1 then score += 40 end
	return score
end

local Engine64: any = (function()
	local KNIGHT_OFFS = { { -2, -1 }, { -2, 1 }, { -1, -2 }, { -1, 2 }, { 1, -2 }, { 1, 2 }, { 2, -1 }, { 2, 1 } }
	local KING_OFFS = { { -1, -1 }, { 0, -1 }, { 1, -1 }, { -1, 0 }, { 1, 0 }, { -1, 1 }, { 0, 1 }, { 1, 1 } }
	local ORTHO_DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
	local DIAG_DIRS = { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
	local ALL_DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
	local PROMO_LETTERS = { [2] = "n", [3] = "b", [4] = "r", [5] = "q" }

	local function parseFenMeta(fen: string?): (number, number)
		local castle, epSq = 0, 0
		if type(fen) ~= "string" then return 0, 0 end
		local parts = string.split(fen, " ")
		local c = parts[3]
		if c and c ~= "-" then
			if c:find("K", 1, true) then castle += 1 end
			if c:find("Q", 1, true) then castle += 2 end
			if c:find("k", 1, true) then castle += 4 end
			if c:find("q", 1, true) then castle += 8 end
		end
		local ep = parts[4]
		if ep and ep ~= "-" then epSq = algToSq64(ep) or 0 end
		return castle, epSq
	end

	local function findKing(b: { number }, side: number): number
		local target = side * 6
		for i = 1, 64 do
			if b[i] == target then return i end
		end
		return 0
	end

	local function isAttacked(b: { number }, sq: number, bySide: number): boolean
		if sq < 1 or sq > 64 then return false end
		local f, r = (sq - 1) % 8, (sq - 1) // 8
		local pRank = r - bySide
		if pRank >= 0 and pRank <= 7 then
			local pawn = bySide
			if f > 0 and b[pRank * 8 + f] == pawn then return true end
			if f < 7 and b[pRank * 8 + f + 2] == pawn then return true end
		end
		local kn = bySide * 2
		for _, d in ipairs(KNIGHT_OFFS) do
			local nf, nr = f + d[1], r + d[2]
			if nf >= 0 and nf <= 7 and nr >= 0 and nr <= 7 and b[nr * 8 + nf + 1] == kn then return true end
		end
		local kg = bySide * 6
		for _, d in ipairs(KING_OFFS) do
			local nf, nr = f + d[1], r + d[2]
			if nf >= 0 and nf <= 7 and nr >= 0 and nr <= 7 and b[nr * 8 + nf + 1] == kg then return true end
		end
		local rk, qn = bySide * 4, bySide * 5
		for _, d in ipairs(ORTHO_DIRS) do
			local nf, nr = f + d[1], r + d[2]
			while nf >= 0 and nf <= 7 and nr >= 0 and nr <= 7 do
				local p = b[nr * 8 + nf + 1]
				if p ~= 0 then
					if p == rk or p == qn then return true end
					break
				end
				nf += d[1]; nr += d[2]
			end
		end
		local bs = bySide * 3
		for _, d in ipairs(DIAG_DIRS) do
			local nf, nr = f + d[1], r + d[2]
			while nf >= 0 and nf <= 7 and nr >= 0 and nr <= 7 do
				local p = b[nr * 8 + nf + 1]
				if p ~= 0 then
					if p == bs or p == qn then return true end
					break
				end
				nf += d[1]; nr += d[2]
			end
		end
		return false
	end

	local function makeMove(b: { number }, castle: number, epSq: number, mv: any): (any, number, number)
		local f, t, promo = mv.from64, mv.to64, mv.promo or 0
		local moved = b[f] or 0
		local captured = b[t] or 0
		local epCapSq, rookFrom, rookTo, oldRook = 0, 0, 0, 0
		local turn = moved > 0 and 1 or -1

		if math.abs(moved) == 1 and t == epSq and captured == 0 then
			epCapSq = t - 8 * turn
			captured = b[epCapSq] or 0
			b[epCapSq] = 0
		elseif math.abs(moved) == 6 and math.abs(t - f) == 2 then
			if t > f then rookFrom, rookTo = t + 1, t - 1 else rookFrom, rookTo = t - 2, t + 1 end
			oldRook = b[rookFrom] or 0
			b[rookTo] = oldRook
			b[rookFrom] = 0
		end

		b[f] = 0
		b[t] = (promo ~= 0) and (turn * promo) or moved

		local newCastle = castle
		if newCastle ~= 0 then
			if f == 5 then newCastle = bit32.band(newCastle, 12)
			elseif f == 8 or t == 8 then newCastle = bit32.band(newCastle, 14)
			elseif f == 1 or t == 1 then newCastle = bit32.band(newCastle, 13) end
			if f == 61 then newCastle = bit32.band(newCastle, 3)
			elseif f == 64 or t == 64 then newCastle = bit32.band(newCastle, 11)
			elseif f == 57 or t == 57 then newCastle = bit32.band(newCastle, 7) end
		end
		local newEp = (math.abs(moved) == 1 and math.abs(t - f) == 16) and ((f + t) // 2) or 0
		return { f = f, t = t, m = moved, c = captured, ep = epCapSq, rf = rookFrom, rt = rookTo, rk = oldRook }, newCastle, newEp
	end

	local function unmakeMove(b: { number }, u: any)
		b[u.f] = u.m
		b[u.t] = (u.ep == 0) and u.c or 0
		if u.ep ~= 0 then b[u.ep] = u.c end
		if u.rf ~= 0 then b[u.rf] = u.rk; b[u.rt] = 0 end
	end

	local function legalMoves(b: { number }, turn: number, castle: number, epSq: number, skipUci: boolean?): { NormMove }
		local pseudo: { any } = {}
		local opp = -turn
		local promoRanks = { 5, 4, 3, 2 }

		local function addPseudo(f: number, t: number, pr: number)
			local uci = skipUci and "" or (sq64ToAlg(f) .. sq64ToAlg(t) .. (PROMO_LETTERS[pr] or ""))
			table.insert(pseudo, { uci = uci, from64 = f, to64 = t, promo = pr })
		end

		for sq = 1, 64 do
			local p = b[sq] or 0
			if p ~= 0 and (p > 0) == (turn > 0) then
				local ap = math.abs(p)
				local f, r = (sq - 1) % 8, (sq - 1) // 8
				if ap == 1 then
					local nr = r + turn
					if nr >= 0 and nr <= 7 then
						local fwd = nr * 8 + f + 1
						local isPromo = (nr == 7 or nr == 0)
						if b[fwd] == 0 then
							if isPromo then
								for _, pr in ipairs(promoRanks) do addPseudo(sq, fwd, pr) end
							else
								addPseudo(sq, fwd, 0)
								if (turn == 1 and r == 1) or (turn == -1 and r == 6) then
									local fwd2 = (nr + turn) * 8 + f + 1
									if b[fwd2] == 0 then addPseudo(sq, fwd2, 0) end
								end
							end
						end
						for _, df in ipairs({ -1, 1 }) do
							local nf = f + df
							if nf >= 0 and nf <= 7 then
								local capSq = nr * 8 + nf + 1
								local target = b[capSq] or 0
								if (target ~= 0 and (target > 0) ~= (turn > 0)) or (epSq ~= 0 and capSq == epSq) then
									if isPromo then
										for _, pr in ipairs(promoRanks) do addPseudo(sq, capSq, pr) end
									else
										addPseudo(sq, capSq, 0)
									end
								end
							end
						end
					end
				elseif ap == 2 or ap == 6 then
					for _, d in ipairs(ap == 2 and KNIGHT_OFFS or KING_OFFS) do
						local nf, nr = f + d[1], r + d[2]
						if nf >= 0 and nf <= 7 and nr >= 0 and nr <= 7 then
							local tSq = nr * 8 + nf + 1
							local target = b[tSq] or 0
							if target == 0 or (target > 0) ~= (turn > 0) then
								addPseudo(sq, tSq, 0)
							end
						end
					end
					if ap == 6 then
						if turn == 1 and sq == 5 then
							if bit32.band(castle, 1) ~= 0 and b[6] == 0 and b[7] == 0 and b[8] == 4
								and not isAttacked(b, 5, opp) and not isAttacked(b, 6, opp) and not isAttacked(b, 7, opp) then
								addPseudo(5, 7, 0)
							end
							if bit32.band(castle, 2) ~= 0 and b[4] == 0 and b[3] == 0 and b[2] == 0 and b[1] == 4
								and not isAttacked(b, 5, opp) and not isAttacked(b, 4, opp) and not isAttacked(b, 3, opp) then
								addPseudo(5, 3, 0)
							end
						elseif turn == -1 and sq == 61 then
							if bit32.band(castle, 4) ~= 0 and b[62] == 0 and b[63] == 0 and b[64] == -4
								and not isAttacked(b, 61, opp) and not isAttacked(b, 62, opp) and not isAttacked(b, 63, opp) then
								addPseudo(61, 63, 0)
							end
							if bit32.band(castle, 8) ~= 0 and b[60] == 0 and b[59] == 0 and b[58] == 0 and b[57] == -4
								and not isAttacked(b, 61, opp) and not isAttacked(b, 60, opp) and not isAttacked(b, 59, opp) then
								addPseudo(61, 59, 0)
							end
						end
					end
				else
					local dirs = (ap == 3 and DIAG_DIRS) or (ap == 4 and ORTHO_DIRS) or ALL_DIRS
					for _, d in ipairs(dirs) do
						local nf, nr = f + d[1], r + d[2]
						while nf >= 0 and nf <= 7 and nr >= 0 and nr <= 7 do
							local tSq = nr * 8 + nf + 1
							local target = b[tSq] or 0
							if target == 0 then
								addPseudo(sq, tSq, 0)
							else
								if (target > 0) ~= (turn > 0) then addPseudo(sq, tSq, 0) end
								break
							end
							nf += d[1]; nr += d[2]
						end
					end
				end
			end
		end

		local out: { NormMove } = {}
		for _, mv in ipairs(pseudo) do
			local u = makeMove(b, castle, epSq, mv)
			local kSq = findKing(b, turn)
			local safe = (kSq == 0) or not isAttacked(b, kSq, opp)
			unmakeMove(b, u)
			if safe then table.insert(out, mv) end
		end
		return out
	end

	local function seeMove(b: { number }, fromSq: number, toSq: number, promo: number?): number
		local mover = b[fromSq] or 0
		if mover == 0 then return 0 end
		local side = mover > 0 and 1 or -1
		local pr = promo or 0
		local victim = math.abs(b[toSq] or 0)
		local epCap = 0
		if victim == 0 and math.abs(mover) == 1 and ((fromSq - toSq) % 8 ~= 0) then
			victim = 1
			local cand = toSq - 8 * side
			if cand >= 1 and cand <= 64 and b[cand] ~= 0 then epCap = cand end
		end
		local onSqType = (pr ~= 0) and pr or math.abs(mover)
		local gain = table.create(16, 0)
		local cSq = table.create(16, 0)
		local cVal = table.create(16, 0)
		local cN = 0

		local function clearSq(sq: number)
			cN += 1
			cSq[cN] = sq
			cVal[cN] = b[sq]
			b[sq] = 0
		end

		local d = 1
		gain[1] = (PIECE_VALUES[victim] or 0) + ((pr ~= 0) and ((PIECE_VALUES[pr] or 900) - 100) or 0)
		clearSq(fromSq)
		if epCap ~= 0 then clearSq(epCap) end

		local f0, r0 = (toSq - 1) % 8, (toSq - 1) // 8
		local curSide = -side
		local curVal = PIECE_VALUES[onSqType] or 100

		local function leastAttacker(attSide: number): (number, number)
			local pRank = r0 - attSide
			if pRank >= 0 and pRank <= 7 then
				for _, df in ipairs({ -1, 1 }) do
					local nf = f0 + df
					if nf >= 0 and nf <= 7 then
						local sq = pRank * 8 + nf + 1
						if b[sq] == attSide then return sq, 1 end
					end
				end
			end
			for _, off in ipairs(KNIGHT_OFFS) do
				local nf, nr = f0 + off[1], r0 + off[2]
				if nf >= 0 and nf <= 7 and nr >= 0 and nr <= 7 then
					local sq = nr * 8 + nf + 1
					if b[sq] == attSide * 2 then return sq, 2 end
				end
			end
			local bestSq, bestType = 0, 99
			for _, off in ipairs(DIAG_DIRS) do
				local nf, nr = f0 + off[1], r0 + off[2]
				while nf >= 0 and nf <= 7 and nr >= 0 and nr <= 7 do
					local sq = nr * 8 + nf + 1
					local p = b[sq] or 0
					if p ~= 0 then
						if (p == attSide * 3 or p == attSide * 5) and math.abs(p) < bestType then
							bestSq, bestType = sq, math.abs(p)
						end
						break
					end
					nf += off[1]; nr += off[2]
				end
			end
			for _, off in ipairs(ORTHO_DIRS) do
				local nf, nr = f0 + off[1], r0 + off[2]
				while nf >= 0 and nf <= 7 and nr >= 0 and nr <= 7 do
					local sq = nr * 8 + nf + 1
					local p = b[sq] or 0
					if p ~= 0 then
						if (p == attSide * 4 or p == attSide * 5) and math.abs(p) < bestType then
							bestSq, bestType = sq, math.abs(p)
						end
						break
					end
					nf += off[1]; nr += off[2]
				end
			end
			if bestSq ~= 0 then return bestSq, bestType end
			for _, off in ipairs(KING_OFFS) do
				local nf, nr = f0 + off[1], r0 + off[2]
				if nf >= 0 and nf <= 7 and nr >= 0 and nr <= 7 then
					local sq = nr * 8 + nf + 1
					if b[sq] == attSide * 6 then return sq, 6 end
				end
			end
			return 0, 0
		end

		while d < 14 do
			local attSq, attType = leastAttacker(curSide)
			if attSq == 0 then break end
			d += 1
			gain[d] = curVal - gain[d - 1]
			if math.max(-gain[d - 1], gain[d]) < 0 then break end
			clearSq(attSq)
			curVal = PIECE_VALUES[attType] or 0
			curSide = -curSide
		end
		for i = cN, 1, -1 do
			b[cSq[i]] = cVal[i]
		end
		for i = d - 1, 1, -1 do
			gain[i] = -math.max(-gain[i], gain[i + 1])
		end
		return gain[1]
	end

	local function evalStatic(b: { number }, sideToMove: number): number
		local score = 0
		for sq = 1, 64 do
			local p = b[sq] or 0
			if p ~= 0 then
				local absP = math.abs(p)
				local val = PIECE_VALUES[absP] or 0
				local f = (sq - 1) % 8
				local r = (sq - 1) // 8
				local pstIdx = (p > 0) and ((7 - r) * 8 + f + 1) or (r * 8 + f + 1)
				if absP == 1 then
					val += PST_PAWN[pstIdx] or 0
				elseif absP == 2 then
					val += PST_KNIGHT[pstIdx] or 0
				elseif absP == 3 or absP == 5 then
					val += ((3.5 - math.abs(f - 3.5)) + (3.5 - math.abs(r - 3.5))) * 3
				end
				score += (p > 0) and val or -val
			end
		end
		return score * sideToMove
	end

	local function hasLegalMove(b: { number }, turn: number, castle: number, epSq: number): boolean
		local opp = -turn
		local function tryMove(f: number, t: number, pr: number): boolean
			local u = makeMove(b, castle, epSq, { from64 = f, to64 = t, promo = pr })
			local kSq = findKing(b, turn)
			local safe = (kSq == 0) or not isAttacked(b, kSq, opp)
			unmakeMove(b, u)
			return safe
		end
		for sq = 1, 64 do
			local p = b[sq] or 0
			if p ~= 0 and (p > 0) == (turn > 0) then
				local ap = math.abs(p)
				local f, r = (sq - 1) % 8, (sq - 1) // 8
				if ap == 1 then
					local nr = r + turn
					if nr >= 0 and nr <= 7 then
						local fwd = nr * 8 + f + 1
						local pr = (nr == 7 or nr == 0) and 5 or 0
						if b[fwd] == 0 and tryMove(sq, fwd, pr) then return true end
						for _, df in ipairs({ -1, 1 }) do
							local nf = f + df
							if nf >= 0 and nf <= 7 then
								local capSq = nr * 8 + nf + 1
								local target = b[capSq] or 0
								if ((target ~= 0 and (target > 0) ~= (turn > 0)) or (epSq ~= 0 and capSq == epSq)) and tryMove(sq, capSq, pr) then
									return true
								end
							end
						end
					end
				elseif ap == 2 or ap == 6 then
					for _, d in ipairs(ap == 2 and KNIGHT_OFFS or KING_OFFS) do
						local nf, nr = f + d[1], r + d[2]
						if nf >= 0 and nf <= 7 and nr >= 0 and nr <= 7 then
							local tSq = nr * 8 + nf + 1
							local target = b[tSq] or 0
							if (target == 0 or (target > 0) ~= (turn > 0)) and tryMove(sq, tSq, 0) then return true end
						end
					end
				else
					local dirs = (ap == 3 and DIAG_DIRS) or (ap == 4 and ORTHO_DIRS) or ALL_DIRS
					for _, d in ipairs(dirs) do
						local nf, nr = f + d[1], r + d[2]
						while nf >= 0 and nf <= 7 and nr >= 0 and nr <= 7 do
							local tSq = nr * 8 + nf + 1
							local target = b[tSq] or 0
							if target == 0 then
								if tryMove(sq, tSq, 0) then return true end
							else
								if (target > 0) ~= (turn > 0) and tryMove(sq, tSq, 0) then return true end
								break
							end
							nf += d[1]; nr += d[2]
						end
					end
				end
			end
		end
		return false
	end

	local function findMateInOne(b: { number }, turn: number, castle: number, epSq: number, legals: { NormMove }): NormMove?
		local opp = -turn
		local oppK = findKing(b, opp)
		if oppK == 0 then return nil end
		for _, mv in ipairs(legals) do
			local u, nc, nep = makeMove(b, castle, epSq, mv)
			local isMate = isAttacked(b, oppK, turn) and not hasLegalMove(b, opp, nc, nep)
			unmakeMove(b, u)
			if isMate then return mv end
		end
		return nil
	end

	local function search(boardIn: { number }, turn: number, fen: string?, legals: { NormMove }, maxDepth: number, timeBudgetSec: number): (NormMove, number)
		local castle, epSq = parseFenMeta(fen)
		local b = table.clone(boardIn)
		local deadline = os.clock() + math.min(timeBudgetSec, 0.35)
		local sliceStart = os.clock()
		local nodes = 0
		local aborted = false

		local function checkBudget(): boolean
			nodes += 1
			local now = os.clock()
			if now > deadline then aborted = true; return true end
			if nodes % 4 == 0 and (now - sliceStart) >= 0.0018 then
				task.wait()
				sliceStart = os.clock()
				if os.clock() > deadline or not alive then aborted = true; return true end
			end
			return false
		end

		local function orderMoves(mvs: { NormMove }, onlyTactical: boolean, ply: number?): { NormMove }
			local scored = {}
			local isRoot = (ply == 0)
			for _, m in ipairs(mvs) do
				local cap = math.abs(b[m.to64] or 0)
				local promo = m.promo or 0
				if not onlyTactical or cap > 0 or promo > 0 then
					local att = math.abs(b[m.from64] or 0)
					local sc = (cap > 0 and (10000 + cap * 100 - att) or 0) + (promo * 500)
					if cap > 0 or (isRoot and att >= 2) then
						local see = seeMove(b, m.from64, m.to64, promo)
						sc += (see >= 0) and (2000 + see) or (see - 15000)
					end
					table.insert(scored, { m = m, s = sc })
				end
			end
			table.sort(scored, function(x, y) return x.s > y.s end)
			local out = table.create(#scored)
			for i, e in ipairs(scored) do out[i] = e.m end
			return out
		end

		local function quiesce(cSide: number, cCastle: number, cEp: number, alpha: number, beta: number, qply: number): number
			if checkBudget() then return alpha end
			local stand = evalStatic(b, cSide)
			if stand >= beta then return beta end
			if stand > alpha then alpha = stand end
			if qply >= 4 then return alpha end

			local tacs = orderMoves(legalMoves(b, cSide, cCastle, cEp, true), true, 1)
			for i = 1, math.min(10, #tacs) do
				local m = tacs[i]
				if seeMove(b, m.from64, m.to64, m.promo) >= -40 then
					local u, nc, nep = makeMove(b, cCastle, cEp, m)
					local sc = -quiesce(-cSide, nc, nep, -beta, -alpha, qply + 1)
					unmakeMove(b, u)
					if aborted then return alpha end
					if sc >= beta then return beta end
					if sc > alpha then alpha = sc end
				end
			end
			return alpha
		end

		local function ab(cSide: number, cCastle: number, cEp: number, depth: number, alpha: number, beta: number, ply: number, preLegals: { NormMove }?): (number, NormMove?)
			if checkBudget() then return alpha, nil end
			local mvs = preLegals or legalMoves(b, cSide, cCastle, cEp, true)
			if #mvs == 0 then
				local kSq = findKing(b, cSide)
				return (kSq ~= 0 and isAttacked(b, kSq, -cSide)) and (-90000 + ply) or 0, nil
			end
			if depth <= 0 then
				return quiesce(cSide, cCastle, cEp, alpha, beta, 0), nil
			end
			local bestMv: NormMove? = nil
			local ordered = orderMoves(mvs, false, ply)
			local branchCap = (ply == 0) and #ordered or math.min(26, #ordered)
			for i = 1, branchCap do
				local m = ordered[i]
				local u, nc, nep = makeMove(b, cCastle, cEp, m)
				local sc = -ab(-cSide, nc, nep, depth - 1, -beta, -alpha, ply + 1, nil)
				unmakeMove(b, u)
				if aborted then return alpha, bestMv end
				if sc > alpha then alpha = sc; bestMv = m end
				if alpha >= beta then break end
			end
			return alpha, bestMv
		end

		local rootLegals = (#legals > 0) and legals or legalMoves(b, turn, castle, epSq)
		local bestMv: NormMove? = nil
		local bestScore = 0
		for d = 1, maxDepth do
			aborted = false
			local sc, mv = ab(turn, castle, epSq, d, -100000, 100000, 0, rootLegals)
			if aborted then break end
			if mv then bestMv = mv; bestScore = sc end
		end
		if bestMv then return bestMv, bestScore end

		local safeBest, safeScore = rootLegals[1], -999999
		for _, m in ipairs(rootLegals) do
			local see = seeMove(b, m.from64, m.to64, m.promo)
			local u = makeMove(b, castle, epSq, m)
			local kOpp = findKing(b, -turn)
			local bonus = (kOpp ~= 0 and isAttacked(b, kOpp, turn)) and 35 or 0
			local s = evalStatic(b, turn) + see + bonus
			unmakeMove(b, u)
			if s > safeScore then safeScore = s; safeBest = m end
		end
		return safeBest, safeScore
	end

	return {
		parseFenMeta = parseFenMeta,
		findKing = findKing,
		isAttacked = isAttacked,
		makeMove = makeMove,
		unmakeMove = unmakeMove,
		legalMoves = legalMoves,
		seeMove = seeMove,
		evalStatic = evalStatic,
		findMateInOne = findMateInOne,
		search = search,
	}
end)()

local function scanCbControllers(force: boolean?)
	local now = os.clock()
	if not force and CbTablesMap and CbMySeat and CbBoard2DApi then
		local pgNow = lp:FindFirstChild("PlayerGui")
		local phNow = pgNow and pgNow:FindFirstChild("PuzzleHub")
		local needPuzzle = phNow and phNow:IsA("ScreenGui") and phNow.Enabled and not (CbPuzzleStartMode and CbPuzzleSubmit and CbPuzzleState)
		if not needPuzzle and (now - lastCbScanAt) < 1.5 then
			return
		end
		if not needPuzzle then
			return
		end
	end
	if not force and (now - lastCbScanAt) < 1.5 then
		return
	end
	lastCbScanAt = now

	local pg = lp:FindFirstChild("PlayerGui")
	if pg and not CbBoard2DApi then
		local api = pg:FindFirstChild("Board2DApi")
		if api and api:IsA("BindableFunction") then
			CbBoard2DApi = api
		end
	end

	if type(getConnectionsFn) == "function" and type(getUpvaluesFn) == "function" then
		if (not CbTablesMap or not CbMySeat) and CbRemotes then
			local ts = CbRemotes:FindFirstChild("TableState")
			if ts and ts:IsA("RemoteEvent") then
				local okC, conns = pcall(getConnectionsFn, ts.OnClientEvent)
				if okC and type(conns) == "table" then
					for _, conn in ipairs(conns) do
						local fn = conn.Function
						if type(fn) == "function" then
							local src = type(debug) == "table" and type(debug.info) == "function" and debug.info(fn, "s") or ""
							if src:find("ChessClient", 1, true) then
								local okU, ups = pcall(getUpvaluesFn, fn)
								if okU and type(ups) == "table" then
									if type(ups[1]) == "table" then CbTablesMap = ups[1] end
									if type(ups[2]) == "table" then CbClientG = ups[2] end
									if type(ups[3]) == "table" then CbMySeat = ups[3] end
									if type(ups[12]) == "function" then CbRenderFn = ups[12] end
									break
								end
							end
						end
					end
				end
			end
		end

		if pg and (not CbPuzzleStartMode or not CbPuzzleSubmit or not CbPuzzleState) then
			local ph = pg:FindFirstChild("PuzzleHub")
			if ph and ph:IsA("ScreenGui") and (ph.Enabled or force) and (force or not cbCache.puzzleScanned) then
				cbCache.puzzleScanned = true
				local checked = 0
				for _, d in ipairs(ph:GetDescendants()) do
					if d:IsA("TextButton") then
						checked += 1
						local okC, conns = pcall(getConnectionsFn, d.Activated)
						if okC and type(conns) == "table" then
							for _, conn in ipairs(conns) do
								local fn = conn.Function
								if type(fn) == "function" then
									local okU, ups = pcall(getUpvaluesFn, fn)
									if okU and type(ups) == "table" then
										for _, u in pairs(ups) do
											if type(u) == "function" and type(debug) == "table" and type(debug.info) == "function" then
												local uname = debug.info(u, "n")
												if uname == "startMode" and not CbPuzzleStartMode then
													CbPuzzleStartMode = u
													local okSU, su = pcall(getUpvaluesFn, u)
													if okSU and type(su) == "table" and type(su[14]) == "function" then
														local okPU, pu = pcall(getUpvaluesFn, su[14])
														if okPU and type(pu) == "table" and type(pu[11]) == "table" then
															CbPuzzleState = pu[11]
														end
													end
												elseif uname == "submit" and not CbPuzzleSubmit then
													CbPuzzleSubmit = u
													local okSU, su = pcall(getUpvaluesFn, u)
													if okSU and type(su) == "table" and type(su[1]) == "table" and not CbPuzzleState then
														CbPuzzleState = su[1]
													end
												end
											end
										end
									end
								end
							end
						end
						if (CbPuzzleStartMode and CbPuzzleSubmit and CbPuzzleState) or checked >= 20 then break end
					end
				end
			end
		end

	end
end

local CK_PIECE_IDS = { Pawn = 1, Knight = 2, Bishop = 3, Rook = 4, Queen = 5, King = 6 }

function CK.scan(force: boolean?)
	local now = os.clock()
	if not force and CK.matchClient and CK.clientUi and (now - (CK.lastScan or 0)) < 1.5 then
		return
	end
	if not force and (now - (CK.lastScan or 0)) < 1.5 then
		return
	end
	CK.lastScan = now

	local pg = lp:FindFirstChild("PlayerGui")
	if not pg then return end
	if not CK.matchClient then
		local cli = pg:FindFirstChild("Client")
		local mc = cli and cli:FindFirstChild("MatchClient")
		if mc and mc:IsA("ModuleScript") then
			local ok, mod = pcall(require, mc)
			if ok and type(mod) == "table" then CK.matchClient = mod end
		end
	end
	if not CK.clientUi then
		local menu = pg:FindFirstChild("Menu")
		local cui = menu and menu:FindFirstChild("ClientUi")
		if cui and cui:IsA("ModuleScript") then
			local ok, mod = pcall(require, cui)
			if ok and type(mod) == "table" then CK.clientUi = mod end
		end
	end
	if CK.clientUi then
		CK.shopMod = CK.shopMod or CK.clientUi.ShopScript
		CK.invMod = CK.invMod or CK.clientUi.ShopModule
	end
end

function CK.toSq64(x: number, y: number): number
	return (y - 1) * 8 + (9 - x)
end

function CK.fromSq64(sq64: number): (number, number)
	return 9 - ((sq64 - 1) % 8 + 1), (sq64 - 1) // 8 + 1
end

function CK.getMatch(): any
	local mc = CK.matchClient
	if not mc or type(mc.isInMatch) ~= "function" then return nil end
	local ok, inM = pcall(mc.isInMatch)
	if not ok or not inM then return nil end
	local cm = mc.currentMatch
	if type(cm) ~= "table" or not cm.boardExists or cm.gameEnded then return nil end
	return cm
end

function CK.getMyTeam(cm: any): boolean?
	if type(cm) ~= "table" then return nil end
	if type(cm.players) == "table" then
		if cm.players[true] == lp then return true end
		if cm.players[false] == lp then return false end
	end
	if cm.mode == "sunfish" and type(cm.botInfo) == "table" and cm.botInfo.team ~= nil then
		return not cm.botInfo.team
	end
	return nil
end

function CK.readBoard64(cm: any): { number }
	local b = table.create(64, 0)
	local contents = cm.contents and cm.contents[1]
	local found = 0
	if type(contents) == "table" then
		for x = 1, 8 do
			local col = contents[x]
			if type(col) == "table" then
				for y = 1, 8 do
					local p = col[y]
					if type(p) == "table" then
						local pName = (typeof(p.object) == "Instance" and p.object.Name) or tostring(p.object or "")
						local id = CK_PIECE_IDS[pName]
						if id then
							b[CK.toSq64(x, y)] = (p.team == false) and -id or id
							found += 1
						end
					end
				end
			end
		end
	end
	if found == 0 then
		for _, list in ipairs({ cm.whitePieces, cm.blackPieces }) do
			if type(list) == "table" then
				for _, p in ipairs(list) do
					if type(p) == "table" and not p.captured and type(p.position) == "table" then
						local x, y = p.position[1], p.position[2]
						local pName = (typeof(p.object) == "Instance" and p.object.Name) or tostring(p.object or "")
						local id = CK_PIECE_IDS[pName]
						if id and x and y then
							b[CK.toSq64(x, y)] = (p.team == false) and -id or id
						end
					end
				end
			end
		end
	end
	return b
end

local function scanControllers(force: boolean?)
	if IS_ROCHESS then
		if App and App.board then
			BoardViewInstance = App.board
			env.SonChessBoardView = App.board
		end
		return
	end
	if IS_CHESSBLOX then
		scanCbControllers(force)
		return
	end
	if IS_CHESS_COOKIE then
		CK.scan(force)
		return
	end

	if not force and isValidCdBoardView(BoardViewInstance) and GameCtx and GameViewInst and PuzzleViewInst and LessonViewInst then
		return
	end
	local now = os.clock()
	if not force and (now - lastGcScanAt) < 2.0 then
		return
	end
	lastGcScanAt = now

	if type(getgc) ~= "function" then return end
	local bestBv: any = isValidCdBoardView(BoardViewInstance) and BoardViewInstance or nil
	local bestScore = bestBv and scoreCdBoardView(bestBv) or 0

	local ok, gcList = pcall(getgc, true)
	if not ok or type(gcList) ~= "table" then return end
	for _, obj in ipairs(gcList) do
		if type(obj) == "table" then
			if rawget(obj, "cells") and rawget(obj, "arrowLayer") and rawget(obj, "state") and getmetatable(obj) == CdBoardView then
				local sc = scoreCdBoardView(obj)
				if sc > bestScore then
					bestScore = sc
					bestBv = obj
				end
			elseif rawget(obj, "profile") and rawget(obj, "board") and rawget(obj, "Action") and type(rawget(obj, "mode")) == "function" then
				GameCtx = obj
			elseif rawget(obj, "start") and rawget(obj, "endRush") and rawget(obj, "next") and rawget(obj, "hint") then
				PuzzleViewInst = obj
			elseif rawget(obj, "newGame") and rawget(obj, "play") and rawget(obj, "onReward") and rawget(obj, "current") then
				GameViewInst = obj
			elseif rawget(obj, "loadStep") and rawget(obj, "nextLesson") and rawget(obj, "start") then
				LessonViewInst = obj
			end
		end
	end

	if bestBv then
		BoardViewInstance = bestBv
		env.SonChessBoardView = bestBv
		env.SonChessBoard = bestBv.state
	end
end

local function getCbActiveTable(): (any, number)
	if not IS_CHESSBLOX or not CbTablesMap or not CbMySeat then return nil, 0 end
	local tid = tonumber(CbMySeat.tableId) or 0
	if tid <= 0 then return nil, 0 end
	local tbl = CbTablesMap[tid] or CbTablesMap[tostring(tid)]
	local myColor = tonumber(CbMySeat.color) or 0
	return tbl, myColor
end

local function getCbBoard2DState(): any
	if not IS_CHESSBLOX or not CbBoard2DApi then return nil end
	local ok, st = pcall(CbBoard2DApi.Invoke, CbBoard2DApi, "state")
	return (ok and type(st) == "table") and st or nil
end

local function isCbPuzzleActive(): boolean
	if not IS_CHESSBLOX then return false end
	local pg = lp:FindFirstChild("PlayerGui")
	local ph = pg and pg:FindFirstChild("PuzzleHub")
	if not (ph and ph:IsA("ScreenGui") and ph.Enabled) then return false end
	if type(CbPuzzleState) ~= "table" or type(CbPuzzleState.board) ~= "table" then return false end
	local m = CbPuzzleState.mode
	return (m == "rated" or m == "rush" or m == "solve") and not CbPuzzleState.done
end

local function findCbPuzzleBoardFrame(): GuiObject?
	local pg = lp:FindFirstChild("PlayerGui")
	local ph = pg and pg:FindFirstChild("PuzzleHub")
	if not (ph and ph:IsA("ScreenGui") and ph.Enabled) then return nil end
	local best: GuiObject? = nil
	local bestArea = 0
	for _, d in ipairs(ph:GetDescendants()) do
		if d:IsA("GuiObject") and d.Visible and d.AbsoluteSize.X >= 180 and math.abs(d.AbsoluteSize.X - d.AbsoluteSize.Y) <= 12 then
			local area = d.AbsoluteSize.X * d.AbsoluteSize.Y
			if area > bestArea then
				local btnCount = 0
				for _, c in ipairs(d:GetChildren()) do
					if c:IsA("GuiObject") then btnCount += 1 end
				end
				if btnCount >= 64 then
					bestArea = area
					best = d
				end
			end
		end
	end
	return best
end

local function buildCbEngineState(board64: { number }, turn: number): any
	if not CbEngine then return nil end
	local wk, bk = nil, nil
	local cloned = table.create(64, 0)
	for i = 1, 64 do
		local p = board64[i] or 0
		cloned[i] = p
		if p == 6 then wk = i elseif p == -6 then bk = i end
	end
	if not wk or not bk then return nil end
	local st = CbEngine.new()
	st.board = cloned
	st.turn = (turn == -1) and -1 or 1
	st.castle = 0
	if cloned[5] == 6 then
		if cloned[8] == 4 then st.castle += 1 end
		if cloned[1] == 4 then st.castle += 2 end
	end
	if cloned[61] == -6 then
		if cloned[64] == -4 then st.castle += 4 end
		if cloned[57] == -4 then st.castle += 8 end
	end
	st.kingSq = { [1] = wk, [-1] = bk }
	st.ep = nil
	st.halfmove = 0
	st.fullmove = 1
	return st
end

local function buildCbFen(board64: { number }, turn: number, d: any?): string
	local rows = {}
	for r = 8, 1, -1 do
		local empty = 0
		local row = ""
		for f = 1, 8 do
			local sq = (r - 1) * 8 + f
			local p = board64[sq] or 0
			if p == 0 then
				empty += 1
			else
				if empty > 0 then row ..= tostring(empty); empty = 0 end
				local ch = PIECE_CODES[math.abs(p)] or "P"
				row ..= (p > 0) and ch or string.lower(ch)
			end
		end
		if empty > 0 then row ..= tostring(empty) end
		table.insert(rows, row)
	end

	local castle = ""
	if board64[5] == 6 then
		if board64[8] == 4 then castle ..= "K" end
		if board64[1] == 4 then castle ..= "Q" end
	end
	if board64[61] == -6 then
		if board64[64] == -4 then castle ..= "k" end
		if board64[57] == -4 then castle ..= "q" end
	end
	if type(d) == "table" and type(d.record) == "table" and #d.record > 0 and castle ~= "" then
		local moved = {}
		for _, rec in ipairs(d.record) do
			if type(rec) == "table" and type(rec.from) == "number" then
				moved[rec.from] = true
			elseif type(rec) == "number" then
				moved[rec // 100] = true
			end
		end
		local filtered = ""
		if castle:find("K", 1, true) and not moved[5] and not moved[8] then filtered ..= "K" end
		if castle:find("Q", 1, true) and not moved[5] and not moved[1] then filtered ..= "Q" end
		if castle:find("k", 1, true) and not moved[61] and not moved[64] then filtered ..= "k" end
		if castle:find("q", 1, true) and not moved[61] and not moved[57] then filtered ..= "q" end
		castle = filtered
	end
	if castle == "" then castle = "-" end

	local epStr = "-"
	if type(d) == "table" and type(d.last) == "table" and d.last.kind == "double"
		and type(d.last.from) == "number" and type(d.last.to) == "number"
	then
		local epSq = (d.last.from + d.last.to) // 2
		if epSq >= 1 and epSq <= 64 then epStr = sq64ToAlg(epSq) end
	end

	local ply = (type(d) == "table" and tonumber(d.ply)) or 0
	local fullmove = math.max(1, math.floor(ply / 2) + 1)
	local rawFen = string.format("%s %s %s %s 0 %d", table.concat(rows, "/"), (turn == -1) and "b" or "w", castle, epStr, fullmove)
	return sanitizeFen64(rawFen, board64, turn) or rawFen
end

local function decodeCbLegalMoves(rawLegals: any, board64: { number }, turn: number): { NormMove }
	local out: { NormMove } = {}
	local seen: { [string]: boolean } = {}
	local promoLetters = { [2] = "n", [3] = "b", [4] = "r", [5] = "q" }

	local function pushMove(from64: number, to64: number, promo: number, raw: any)
		if from64 < 1 or from64 > 64 or to64 < 1 or to64 > 64 then return end
		local uci = sq64ToAlg(from64) .. sq64ToAlg(to64) .. (promoLetters[promo] or "")
		if seen[uci] then return end
		seen[uci] = true
		table.insert(out, { uci = uci, from64 = from64, to64 = to64, promo = promo, san = nil, raw = raw })
	end

	if type(rawLegals) == "table" and #rawLegals > 0 then
		for _, entry in ipairs(rawLegals) do
			if type(entry) == "table" and type(entry.from) == "number" and type(entry.to) == "number" then
				pushMove(entry.from, entry.to, tonumber(entry.promo) or 0, entry)
			elseif type(entry) == "number" then
				local from64, to64, promo = 0, 0, 0
				if entry >= 10000 then
					local hi = entry // 10000
					local lo = entry % 10000
					if hi >= 2 and hi <= 5 and (lo // 100) >= 1 and (lo // 100) <= 64 and (lo % 100) >= 1 and (lo % 100) <= 64 then
						promo, from64, to64 = hi, lo // 100, lo % 100
					else
						from64, to64, promo = hi, lo // 100, lo % 100
					end
				else
					from64, to64 = entry // 100, entry % 100
				end
				if promo == 0 and math.abs(board64[from64] or 0) == 1 and (to64 <= 8 or to64 >= 57) then
					for _, pr in ipairs({ 5, 4, 3, 2 }) do
						pushMove(from64, to64, pr, { from = from64, to = to64, promo = pr })
					end
				else
					pushMove(from64, to64, promo, { from = from64, to = to64, promo = promo })
				end
			end
		end
		return out
	end

	local engSt = buildCbEngineState(board64, turn)
	if engSt and CbEngine then
		local okM, mvs = pcall(CbEngine.legalMoves, engSt)
		if okM and type(mvs) == "table" then
			for _, mv in ipairs(mvs) do
				pushMove(mv.from, mv.to, tonumber(mv.promo) or 0, mv)
			end
		end
	end
	return out
end

local function getCurrentMode(): string
	if IS_ROCHESS then
		local s = App and App.session
		return s and s.kind or "idle"
	end
	if IS_CHESSBLOX then
		if isCbPuzzleActive() then
			return (CbPuzzleState.mode == "rush") and "rush" or "puzzle"
		end
		local tbl = getCbActiveTable()
		local d = tbl and tbl.data
		if type(d) == "table" and d.status == "playing" then
			return d.mode or "online"
		end
		return "idle"
	end
	if IS_CHESS_COOKIE then
		local cm = CK.getMatch()
		if cm then
			if cm.mode == "sunfish" then return "bot" end
			return tostring(cm.mode or "online")
		end
		return "idle"
	end
	if GameCtx and type(GameCtx.mode) == "function" then
		local ok, m = pcall(GameCtx.mode)
		if ok and type(m) == "string" then return m end
	end
	return "unknown"
end

local function isBoardVisible(): boolean
	if IS_CHESSBLOX then
		if isCbPuzzleActive() then return true end
		local tbl = getCbActiveTable()
		if type(tbl) == "table" and type(tbl.data) == "table" and tbl.data.status == "playing" then
			return true
		end
		local pg = lp:FindFirstChild("PlayerGui")
		local b2d = pg and pg:FindFirstChild("Board2D")
		return b2d ~= nil and b2d:IsA("ScreenGui") and b2d.Enabled and b2d:FindFirstChild("Board") ~= nil and b2d.Board.Visible
	end
	if IS_CHESS_COOKIE then
		return CK.getMatch() ~= nil and workspace:FindFirstChild("Board") ~= nil
	end
	local bv = BoardViewInstance
	return type(bv) == "table" and typeof(bv.frame) == "Instance" and bv.frame.Parent ~= nil and isGuiActuallyVisible(bv.frame)
end

local function getActiveBoardKey(): string?
	if IS_ROCHESS then
		local s = App and App.session
		if not s then return nil end
		return tostring(s.id or s.kind) .. ":" .. tostring(s.ucis and #s.ucis or 0) .. ":" .. tostring(s.version or 0) .. ":" .. tostring(s.engine and s.engine.side or 0)
	end
	if IS_CHESSBLOX then
		if isCbPuzzleActive() then
			return "cbpuz:" .. tostring(CbPuzzleState.mode) .. ":" .. tostring(CbPuzzleState.turn) .. ":" .. tostring(CbPuzzleState.fen or "")
		end
		local tbl = getCbActiveTable()
		local d = tbl and tbl.data
		if type(d) ~= "table" then return nil end
		return tostring(d.id or 0) .. ":" .. tostring(d.ply or 0) .. ":" .. tostring(d.turn or 0) .. ":" .. tostring(type(d.legal) == "table" and #d.legal or 0)
	end
	if IS_CHESS_COOKIE then
		local cm = CK.getMatch()
		if not cm then return nil end
		return "ck:" .. tostring(cm.id or 0) .. ":" .. tostring(cm.round or 0) .. ":" .. tostring(cm.activeTeam)
	end
	local bv = BoardViewInstance
	if not isValidCdBoardView(bv) then return nil end
	local st = bv.state
	return tostring(st.turn or 0) .. ":" .. tostring(st.ply or 0) .. ":" .. tostring(type(bv.legal) == "table" and #bv.legal or 0) .. ":" .. tostring(bv.side or 0)
end

local function isMyTurn(): boolean
	if IS_ROCHESS then
		if App and App.board then BoardViewInstance = App.board end
		if not isBoardVisible() then return false end
		local s = App and App.session
		if not s or not ALLOWED_ROCHESS_KINDS[s.kind] or s.over then return false end
		if type(s.status) == "function" then
			local stOk, stVal = pcall(s.status, s)
			if stOk and stVal ~= "ongoing" then return false end
		end
		if s.viewPly ~= nil and s.ucis and s.viewPly ~= #s.ucis then return false end
		local pz = s.pz
		if (s.kind == "puzzle" or s.kind == "rush") and pz then
			if pz.busy or pz.done or pz.wrong then return false end
		end
		if s.myColor ~= 1 and s.myColor ~= -1 then return false end
		if not s.engine or s.engine.side ~= s.myColor then return false end
		return true
	end

	if IS_CHESSBLOX then
		scanCbControllers(false)
		if isCbPuzzleActive() then
			if CbPuzzleState.solved or CbPuzzleState.busy then return false end
			local you = tonumber(CbPuzzleState.you)
			local turn = tonumber(CbPuzzleState.turn)
			return (you == 1 or you == -1) and turn == you
		end
		local tbl, myColor = getCbActiveTable()
		local d = tbl and tbl.data
		if type(d) ~= "table" or d.status ~= "playing" then return false end
		if myColor ~= 1 and myColor ~= -1 then return false end
		if d.turn ~= myColor then return false end
		if type(d.legal) ~= "table" or #d.legal == 0 then return false end
		if CbClientG and CbClientG.handTask ~= nil then return false end
		return true
	end

	if IS_CHESS_COOKIE then
		CK.scan(false)
		local cm = CK.getMatch()
		if not cm then return false end
		local myTeam = CK.getMyTeam(cm)
		return myTeam ~= nil and cm.activeTeam == myTeam
	end

	scanControllers(false)
	if not isBoardVisible() then return false end
	local bv = BoardViewInstance
	if not isValidCdBoardView(bv) then return false end
	if type(bv.onMove) ~= "function" or type(bv.legal) ~= "table" or #bv.legal == 0 then return false end

	local mode = getCurrentMode()
	if mode == "home" or mode == "queue" or mode == "analysis" or mode == "review" or mode == "watch" or mode == "spectate" then
		return false
	end
	if mode == "game" and GameViewInst and type(GameViewInst.current) == "function" then
		local okG, curG = pcall(GameViewInst.current)
		if okG and type(curG) == "table" and (curG.over or curG.past or curG.you == 0) then
			return false
		end
	end

	local side = bv.side
	if mode == "puzzle" or mode == "lesson" then
		if side ~= nil and side ~= 0 and bv.state.turn ~= side then return false end
		return true
	end
	return (side == 1 or side == -1) and bv.state.turn == side
end

local function getStateSnapshot(): StateSnapshot?
	scanControllers(false)

	if IS_ROCHESS then
		local bv = BoardViewInstance
		if not bv then return nil end
		local s = App and App.session
		local eng = s and ALLOWED_ROCHESS_KINDS[s.kind] and s.engine or nil
		if not eng then return nil end
		local board64 = eng:boardArray()
		local rawFen = eng:getFen()
		local turn = eng.side or 1
		local fen = sanitizeFen64(rawFen, board64, turn)

		local legalMoves: { NormMove } = {}
		for _, rawMv in ipairs(eng:legalMoves() or {}) do
			local f64, t64 = Engine.moveSquares64(rawMv)
			local promo = Engine.movePromo(rawMv) or 0
			table.insert(legalMoves, {
				uci = eng:moveToUci(rawMv),
				from64 = f64,
				to64 = t64,
				promo = promo,
				san = nil,
				raw = rawMv,
			})
		end
		return { fen = fen, board64 = board64, turn = turn, legalMoves = legalMoves, bv = bv }
	end

	if IS_CHESSBLOX then
		if isCbPuzzleActive() then
			local board64 = CbPuzzleState.board
			local turn = tonumber(CbPuzzleState.turn) or 1
			local fen = type(CbPuzzleState.fen) == "string" and sanitizeFen64(CbPuzzleState.fen, board64, turn)
				or buildCbFen(board64, turn, nil)
			local legalMoves = decodeCbLegalMoves(CbPuzzleState.legal, board64, turn)
			local you = tonumber(CbPuzzleState.you) or turn
			return {
				fen = fen,
				board64 = board64,
				turn = turn,
				legalMoves = legalMoves,
				bv = { flipped = (you == -1), isPuzzle = true, frame = findCbPuzzleBoardFrame() },
			}
		end

		local tbl, myColor = getCbActiveTable()
		local d = tbl and tbl.data
		if type(d) ~= "table" or type(d.board) ~= "table" then return nil end
		local turn = tonumber(d.turn) or 1
		local board64 = d.board
		local fen = buildCbFen(board64, turn, d)
		local legalMoves = decodeCbLegalMoves(d.legal, board64, turn)
		return {
			fen = fen,
			board64 = board64,
			turn = turn,
			legalMoves = legalMoves,
			bv = { flipped = (myColor == -1), tableRef = tbl, data = d },
		}
	end

	if IS_CHESS_COOKIE then
		local cm = CK.getMatch()
		if not cm then return nil end
		local board64 = CK.readBoard64(cm)
		local turn = (cm.activeTeam == false) and -1 or 1
		local rawFen: string? = nil
		if CK.boardMod and type(CK.boardMod.createFENLine) == "function" then
			local okF, f = pcall(CK.boardMod.createFENLine, cm)
			if okF and type(f) == "string" then rawFen = f end
		end
		local fen = (rawFen and (sanitizeFen64(rawFen, board64, turn) or rawFen)) or buildCbFen(board64, turn, nil)
		local castle, epSq = Engine64.parseFenMeta(fen)
		local legalMoves = Engine64.legalMoves(board64, turn, castle, epSq)
		local myTeam = CK.getMyTeam(cm)
		return {
			fen = fen,
			board64 = board64,
			turn = turn,
			legalMoves = legalMoves,
			bv = { flipped = (myTeam == false), cm = cm },
		}
	end

	local bv = BoardViewInstance
	if not bv or not isValidCdBoardView(bv) then return nil end
	local st = bv.state
	local rawLegals = (type(bv.legal) == "table" and #bv.legal > 0) and bv.legal or (Engine.legalMoves(st) or {})
	local legalMoves: { NormMove } = {}
	for _, rawMv in ipairs(rawLegals) do
		table.insert(legalMoves, {
			uci = Engine.uci(rawMv),
			from64 = rawMv.from,
			to64 = rawMv.to,
			promo = rawMv.promo or 0,
			san = nil,
			raw = rawMv,
		})
	end
	local okFen, rawFen = pcall(Engine.toFEN, st)
	local fen = okFen and sanitizeFen64(rawFen, st.board, st.turn) or nil
	return { fen = fen, board64 = st.board, turn = st.turn, legalMoves = legalMoves, bv = bv }
end

local function computeSanForMove(snap: StateSnapshot, mv: NormMove): string
	if mv.san then return mv.san end
	if IS_ROCHESS then
		local eng = App and App.session and App.session.engine
		if eng then
			local ok, s = pcall(eng.moveToSan, eng, mv.raw)
			if ok and type(s) == "string" then
				mv.san = s
				return s
			end
		end
		return mv.uci
	end
	if IS_CHESSBLOX or IS_CHESS_COOKIE then
		local promoTag = (mv.promo ~= 0) and ("=" .. (ID_TO_PROMO[mv.promo] or "Q")) or ""
		mv.san = sq64ToAlg(mv.from64) .. sq64ToAlg(mv.to64) .. string.lower(promoTag)
		return mv.san :: string
	end
	local ok, s = pcall(Engine.san, Engine.clone(snap.bv.state), mv.raw)
	mv.san = (ok and type(s) == "string") and s or mv.uci
	return mv.san :: string
end

local function formatMoveLabel(snap: StateSnapshot, mv: NormMove): string
	local piece = math.abs(snap.board64[mv.from64] or 0)
	local pCode = PIECE_CODES[piece] or "?"
	local promoTag = (mv.promo ~= 0) and ("=" .. (ID_TO_PROMO[mv.promo] or "Q")) or ""
	return string.format("[%s] %s -> %s%s (%s)", pCode, sq64ToAlg(mv.from64), sq64ToAlg(mv.to64), promoTag, computeSanForMove(snap, mv))
end

local function resolveLegalMove(legalMoves: { NormMove }, uci: string): NormMove?
	if type(uci) ~= "string" or #uci < 4 then return nil end
	uci = string.lower(uci)
	local fromSq = algToSq64(string.sub(uci, 1, 2))
	local toSq = algToSq64(string.sub(uci, 3, 4))
	if not fromSq or not toSq then return nil end
	local promoChar = #uci >= 5 and string.sub(uci, 5, 5) or nil
	local promoId = promoChar and PROMO_TO_ID[promoChar] or nil

	local fallback: NormMove? = nil
	for _, mv in ipairs(legalMoves) do
		if mv.from64 == fromSq and mv.to64 == toSq then
			if promoId then
				if mv.promo == promoId then return mv end
			elseif mv.promo == 0 or mv.promo == 5 then
				return mv
			end
			fallback = fallback or mv
		end
	end
	return fallback
end

local function executeMoveOnBoard(snap: StateSnapshot, mv: NormMove): boolean
	local bv = snap.bv
	if not bv then return false end
	if IS_ROCHESS then
		if type(bv.commit) == "function" then
			local ok = pcall(bv.commit, bv, mv.from64, mv.to64, mv.promo or 0, false)
			if ok then return true end
		end
		return false
	end
	if IS_CHESSBLOX then
		local promoArg = (mv.promo ~= 0) and mv.promo or nil
		if bv.isPuzzle and type(CbPuzzleSubmit) == "function" then
			local ok = pcall(CbPuzzleSubmit, mv.from64, mv.to64, promoArg)
			if ok then return true end
		end
		if CbBoard2DApi then
			local ok, res = pcall(CbBoard2DApi.Invoke, CbBoard2DApi, "move", mv.from64, mv.to64, promoArg)
			if ok and res ~= false then return true end
		end
		return false
	end
	if IS_CHESS_COOKIE then
		local mc = CK.matchClient
		if not mc or type(mc.clickOnTile) ~= "function" then return false end
		local x1, y1 = CK.fromSq64(mv.from64)
		local x2, y2 = CK.fromSq64(mv.to64)
		local ok1 = pcall(mc.clickOnTile, mc, x1, y1)
		task.wait(0.05)
		local ok2 = pcall(mc.clickOnTile, mc, x2, y2)
		if mv.promo ~= 0 then
			local wantName = ({ [2] = "Knight", [3] = "Bishop", [4] = "Rook", [5] = "Queen" })[mv.promo] or "Queen"
			local wantLow = string.lower(wantName)
			local pg = lp:FindFirstChild("PlayerGui")
			local deadline = os.clock() + 0.55
			while pg and os.clock() < deadline do
				local clicked = false
				for _, guiName in ipairs({ "GameStatus", "Client", "TileInfo", "ScreenGui" }) do
					local g = pg:FindFirstChild(guiName)
					if g then
						for _, d in ipairs(g:GetDescendants()) do
							if d:IsA("GuiButton") and isGuiActuallyVisible(d) then
								local nLow = string.lower(d.Name)
								local tLow = d:IsA("TextButton") and string.lower(d.Text) or ""
								if nLow == wantLow or tLow == wantLow or nLow:find(wantLow, 1, true) then
									if type(fireSignalFn) == "function" then pcall(fireSignalFn, d.Activated) end
									if type(getConnectionsFn) == "function" then
										local okC, conns = pcall(getConnectionsFn, d.Activated)
										if okC and type(conns) == "table" then
											for _, c in ipairs(conns) do
												if c.Function then pcall(c.Function) end
											end
										end
									end
									clicked = true
									break
								end
							end
						end
					end
					if clicked then break end
				end
				if clicked then break end
				task.wait(0.03)
			end
		end
		return ok1 and ok2
	end
	if type(bv.commit) == "function" then
		local ok = pcall(bv.commit, bv, mv.raw, true, true)
		if ok then return true end
	end
	if type(bv.onMove) == "function" then
		local ok = pcall(bv.onMove, mv.raw, true)
		if ok then return true end
	end
	CdAction:FireServer("move", { from = mv.from64, to = mv.to64, promo = mv.promo or 0 })
	return true
end

local function getCdPuzzleState(): (any, number?)
	if not IS_CHESSDUELS or not PuzzleViewInst or type(getUpvaluesFn) ~= "function" or type(PuzzleViewInst.hint) ~= "function" then
		return nil, nil
	end
	local ok, ups = pcall(getUpvaluesFn, PuzzleViewInst.hint)
	if not ok or type(ups) ~= "table" then return nil, nil end

	local puzzleObj: any = nil
	local evenNums: { number } = {}
	local otherNums: { number } = {}
	for _, v in pairs(ups) do
		if type(v) == "table" and type(v.moves) == "table" and type(v.fen) == "string" then
			puzzleObj = v
		elseif type(v) == "number" and v >= 1 and v % 1 == 0 then
			if v >= 2 and v % 2 == 0 then
				table.insert(evenNums, v)
			else
				table.insert(otherNums, v)
			end
		end
	end
	if not puzzleObj then return nil, nil end
	table.sort(evenNums)
	table.sort(otherNums)
	return puzzleObj, evenNums[1] or otherNums[1]
end

local function tryGetPuzzleSolution(snap: StateSnapshot): any
	local mode = getCurrentMode()
	if mode ~= "puzzle" and mode ~= "rush" then return nil end

	if IS_ROCHESS then
		local pz = App and App.session and App.session.pz
		if type(pz) == "table" and type(pz.sol) == "table" and type(pz.step) == "number" then
			local uci = pz.sol[pz.step]
			if type(uci) == "string" then
				local mv = resolveLegalMove(snap.legalMoves, uci)
				if mv then
					return { move = mv, evalText = "R:" .. tostring(pz.data and pz.data.rating or "?"), source = "Puzzle", fen = snap.fen, depth = 99, trusted = true }
				end
			end
		end
		return nil
	end

	if IS_CHESSBLOX then
		if type(CbPuzzleState) == "table" then
			local solLine = CbPuzzleState.line or CbPuzzleState.sol
			local step = tonumber(CbPuzzleState.index) or tonumber(CbPuzzleState.step) or 1
			if type(solLine) == "table" and type(solLine[step]) == "string" then
				local mv = resolveLegalMove(snap.legalMoves, solLine[step])
				if mv then
					return { move = mv, evalText = "R:" .. tostring(CbPuzzleState.rating or "?"), source = "Puzzle", fen = snap.fen, depth = 99, trusted = true }
				end
			end
		end
		return nil
	end

	local puzzleObj, stepIdx = getCdPuzzleState()
	if not puzzleObj then return nil end

	local uci = stepIdx and puzzleObj.moves[stepIdx] or nil
	if type(uci) == "string" then
		local mv = resolveLegalMove(snap.legalMoves, uci)
		if mv then
			return { move = mv, evalText = "R:" .. tostring(puzzleObj.rating or "?"), source = "Puzzle", fen = snap.fen, depth = 99, trusted = true }
		end
	end
	for i = 2, #puzzleObj.moves, 2 do
		local cand = puzzleObj.moves[i]
		if type(cand) == "string" then
			local mv = resolveLegalMove(snap.legalMoves, cand)
			if mv then
				return { move = mv, evalText = "R:" .. tostring(puzzleObj.rating or "?"), source = "Puzzle", fen = snap.fen, depth = 99, trusted = true }
			end
		end
	end
	return nil
end

local function getCurrentLessonGoal(): string?
	if not IS_CHESSDUELS or not LessonViewInst or type(LessonViewInst.loadStep) ~= "function" or type(getUpvaluesFn) ~= "function" then
		return nil
	end
	local ok, ups = pcall(getUpvaluesFn, LessonViewInst.loadStep)
	if not ok or type(ups) ~= "table" then return nil end
	for _, v in pairs(ups) do
		if type(v) == "table" and type(v.goal) == "string" and type(v.fen) == "string" then
			return v.goal
		end
	end
	return nil
end

local function bfsCdLessonMove(state: any, legalMoves: { NormMove }, predicate: (any, number) -> boolean): NormMove?
	local startSq: number? = nil
	for i = 1, 64 do
		if state.board[i] > 0 then startSq = i; break end
	end
	if not startSq then return nil end

	local queue: { { state: any, firstUci: string? } } = { { state = Engine.clone(state), firstUci = nil } }
	local visited: { [number]: boolean } = { [startSq] = true }
	local head = 1

	while head <= #queue and head <= 160 do
		local node = queue[head]
		head += 1
		if head == 2 then
			for _, mv in ipairs(legalMoves) do
				if not visited[mv.to64] then
					visited[mv.to64] = true
					if predicate(node.state, mv.to64) then return mv end
					local nextSt = Engine.clone(node.state)
					Engine.makeMove(nextSt, mv.raw)
					nextSt.turn = 1
					nextSt.ep = 0
					table.insert(queue, { state = nextSt, firstUci = mv.uci })
				end
			end
		else
			for _, rawMv in ipairs(Engine.pseudoMoves(node.state)) do
				if not visited[rawMv.to] then
					visited[rawMv.to] = true
					if predicate(node.state, rawMv.to) then
						local verified = node.firstUci and resolveLegalMove(legalMoves, node.firstUci)
						if verified then return verified end
					end
					local nextSt = Engine.clone(node.state)
					Engine.makeMove(nextSt, rawMv)
					nextSt.turn = 1
					nextSt.ep = 0
					table.insert(queue, { state = nextSt, firstUci = node.firstUci })
				end
			end
		end
	end
	return nil
end

local function trySolveLesson(snap: StateSnapshot): any
	if not IS_CHESSDUELS or getCurrentMode() ~= "lesson" then return nil end
	local bv = snap.bv
	local state = bv.state
	local legalMoves = snap.legalMoves
	local lessonGoal = getCurrentLessonGoal()
	local pieceCount, wk, bk = countPiecesAndKings64(snap.board64)

	if wk == 1 and bk == 1 then
		if lessonGoal == "castle" or (not lessonGoal and pieceCount <= 6) then
			for _, mv in ipairs(legalMoves) do
				if mv.raw.kind == Engine.CASTLE_K or mv.raw.kind == Engine.CASTLE_Q then
					return { move = mv, evalText = "Castle", source = "Lesson", fen = snap.fen, depth = 99, trusted = true }
				end
			end
		end
		if lessonGoal == "check" then
			local clone = Engine.clone(state)
			for _, mv in ipairs(legalMoves) do
				local undo = Engine.makeMove(clone, mv.raw)
				local gaveCheck = Engine.inCheck(clone)
				Engine.unmakeMove(clone, undo)
				if gaveCheck then
					return { move = mv, evalText = "Check+", source = "Lesson", fen = snap.fen, depth = 99, trusted = true }
				end
			end
		end
		if lessonGoal == "mate" then
			local clone = Engine.clone(state)
			for _, mv in ipairs(legalMoves) do
				local undo = Engine.makeMove(clone, mv.raw)
				local opp = Engine.inCheck(clone) and Engine.legalMoves(clone) or nil
				Engine.unmakeMove(clone, undo)
				if opp and #opp == 0 then
					return { move = mv, evalText = "Mate#", source = "Lesson", fen = snap.fen, depth = 99, trusted = true }
				end
			end
		end
	end

	if type(bv.stars) == "table" and next(bv.stars) ~= nil then
		for _, mv in ipairs(legalMoves) do
			if bv.stars[mv.to64] then
				return { move = mv, evalText = "Star", source = "Lesson BFS", fen = snap.fen, depth = 99, trusted = true }
			end
		end
		local bfsMv = bfsCdLessonMove(state, legalMoves, function(_, sq) return bv.stars[sq] == true end)
		if bfsMv then
			return { move = bfsMv, evalText = "Star", source = "Lesson BFS", fen = snap.fen, depth = 99, trusted = true }
		end
	end

	if wk == 0 or bk == 0 then
		for _, mv in ipairs(legalMoves) do
			if (snap.board64[mv.to64] or 0) < 0 then
				return { move = mv, evalText = "Capture", source = "Lesson", fen = snap.fen, depth = 99, trusted = true }
			end
		end
		local bfsMv = bfsCdLessonMove(state, legalMoves, function(st, sq) return (st.board[sq] or 0) < 0 end)
		if bfsMv then
			return { move = bfsMv, evalText = "Capture", source = "Lesson BFS", fen = snap.fen, depth = 99, trusted = true }
		end
	end

	return nil
end

local function findMateInOne(snap: StateSnapshot): NormMove?
	local castle, epSq = Engine64.parseFenMeta(snap.fen)
	return Engine64.findMateInOne(snap.board64, snap.turn, castle, epSq, snap.legalMoves)
end

local function localAlphaBetaFallback(snap: StateSnapshot, maxDepth: number, timeBudgetSec: number): (NormMove, number)
	return Engine64.search(snap.board64, snap.turn, snap.fen, snap.legalMoves, maxDepth, timeBudgetSec)
end

local function guardEngineMove(snap: StateSnapshot, res: any): any
	if not res or not res.move or #snap.legalMoves <= 1 then return res end
	local _, wk, bk = countPiecesAndKings64(snap.board64)
	if wk ~= 1 or bk ~= 1 then return res end

	local src = tostring(res.source or "")
	local depth = tonumber(res.depth) or 0
	local isUncheckedBook = src:find("Masters", 1, true) ~= nil
	local isWeakEngine = (not res.trusted) or depth < 12 or isUncheckedBook
	if not isWeakEngine or res.isMate then return res end

	local mv = res.move
	local see = Engine64.seeMove(snap.board64, mv.from64, mv.to64, mv.promo)
	if see > -180 then return res end

	local safeMv, safeScore = Engine64.search(snap.board64, snap.turn, snap.fen, snap.legalMoves, 4, 0.45)
	if safeMv and safeMv.uci ~= mv.uci then
		local safeSee = Engine64.seeMove(snap.board64, safeMv.from64, safeMv.to64, safeMv.promo)
		if safeSee > -80 and (safeSee - see) >= 150 then
			local out = table.clone(res)
			out.move = safeMv
			out.source = src .. " + Guard"
			out.evalText = res.trusted and formatCpEval(safeScore) or "Safe"
			return out
		end
	end
	return res
end

-- Sin motores web ni servicios externos: solo busqueda local.
local EngineApi: any = {}

local function solveBestMoveInternal(snap: StateSnapshot): any
	local legalMoves = snap.legalMoves
	if #legalMoves == 0 then return nil end

	local puzzleRes = tryGetPuzzleSolution(snap)
	if puzzleRes then return puzzleRes end

	local lessonRes = trySolveLesson(snap)
	if lessonRes then return lessonRes end

	if #legalMoves == 1 then
		return { move = legalMoves[1], evalText = "Forced", source = "Instant", depth = 99, fen = snap.fen, trusted = true }
	end

	local pieceCount, wk, bk = countPiecesAndKings64(snap.board64)
	local isStandard = (wk == 1 and bk == 1)

	if isStandard then
		local mateMv = findMateInOne(snap)
		if mateMv then
			return { move = mateMv, evalText = "M#1", source = "Mate Scan", depth = 99, fen = snap.fen, isMate = true, trusted = true }
		end
	end

	local fen = snap.fen
	local provider = CFG.ApiProvider
	local cacheKey = fen and (fen .. "|" .. provider .. "|d" .. tostring(CFG.Depth)) or nil
	if cacheKey and evalCache[cacheKey] then
		local cached = evalCache[cacheKey]
		local verified = resolveLegalMove(legalMoves, cached.move.uci)
		if verified then
			local copy = table.clone(cached)
			copy.move = verified
			if cached.secondMove then
				copy.secondMove = resolveLegalMove(legalMoves, cached.secondMove.uci)
			end
			return copy
		end
	end

	local function finish(res: any)
		res = guardEngineMove(snap, res)
		res.fen = fen
		if cacheKey then cachePut(cacheKey, res) end
		return res
	end


	local abMove, abScore = localAlphaBetaFallback(snap, 8, 1.10)
	return guardEngineMove(snap, {
		move = abMove,
		evalText = abScore and formatCpEval(abScore) or "Offline",
		source = "Engine64 OFFLINE d8",
		depth = 8,
		fen = fen,
		trusted = false,
	})
end

local function solveBestMove(snap: StateSnapshot): any
	local fen = snap.fen
	local dedupKey = fen and (fen .. "|" .. CFG.ApiProvider .. "|" .. tostring(CFG.Depth)) or nil
	if dedupKey and pendingByFen[dedupKey] then
		local entry = pendingByFen[dedupKey]
		while alive and not entry.done do task.wait(0.03) end
		if entry.result and entry.result.move then
			local verified = resolveLegalMove(snap.legalMoves, entry.result.move.uci)
			if verified then
				local copy = table.clone(entry.result)
				copy.move = verified
				return copy
			end
		end
	end

	local entry = { done = false, result = nil }
	if dedupKey then pendingByFen[dedupKey] = entry end
	local ok, res = pcall(solveBestMoveInternal, snap)
	entry.result = ok and res or nil
	entry.done = true
	if dedupKey and pendingByFen[dedupKey] == entry then pendingByFen[dedupKey] = nil end
	return entry.result
end

local clearHint, drawHint = (function()
local drawHint

local function findBoardFrame(): GuiObject?
	if IS_CHESS_COOKIE then
		return nil
	end
	if IS_CHESSBLOX then
		if isCbPuzzleActive() then
			return findCbPuzzleBoardFrame()
		end
		local pg = lp:FindFirstChild("PlayerGui")
		local b2d = pg and pg:FindFirstChild("Board2D")
		if b2d and b2d:IsA("ScreenGui") and b2d.Enabled then
			local b = b2d:FindFirstChild("Board")
			if b and b:IsA("GuiObject") and b.Visible then
				return (b:FindFirstChild("Squares") :: GuiObject?) or b
			end
		end
		return nil
	end
	if BoardViewInstance and typeof(BoardViewInstance.frame) == "Instance" and BoardViewInstance.frame.Parent then
		return BoardViewInstance.frame
	end
	local pg = lp:FindFirstChild("PlayerGui")
	if not pg then return nil end
	for _, desc in ipairs(pg:GetDescendants()) do
		if desc.Name == "Board" and desc:IsA("GuiObject") and desc.Visible then return desc end
	end
	return nil
end

local function squareToCellCoords(sq: number, flipped: boolean): (number, number)
	local f = (sq - 1) % 8
	local r = (sq - 1) // 8
	return flipped and (7 - f) or f, flipped and r or (7 - r)
end

local function clearCb3DHint()
	cbCache.last3DKey = nil
	if Cb3DHintFolder then
		pcall(Cb3DHintFolder.Destroy, Cb3DHintFolder)
		Cb3DHintFolder = nil
	end
end

local function clearHint()
	currentHintResult = nil
	inFlightHintFen = nil
	lastHintFen = nil
	requestSeq += 1
	if hintResizeConn then hintResizeConn:Disconnect(); hintResizeConn = nil end
	if hintGui then hintGui:Destroy(); hintGui = nil end
	clearCb3DHint()
end

local function drawArrowSegment(parent: Instance, p1: Vector2, p2: Vector2, thickness: number, color: Color3, transparency: number, zIndex: number)
	local diff = p2 - p1
	local len = diff.Magnitude
	if len < 1 then return end
	local mid = (p1 + p2) / 2
	local line = Instance.new("Frame")
	line.Name = "ArrowSeg"
	line.BorderSizePixel = 0
	line.BackgroundColor3 = color
	line.BackgroundTransparency = transparency
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromOffset(mid.X, mid.Y)
	line.Size = UDim2.fromOffset(len + thickness * 0.4, thickness)
	line.Rotation = math.deg(math.atan2(diff.Y, diff.X))
	line.ZIndex = zIndex
	line.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(1, 0)
	c.Parent = line
end

local function drawPixelArrow(parent: Instance, boardSize: Vector2, fromSq: number, toSq: number, flipped: boolean, color: Color3, transparency: number, scaleFactor: number, zIndex: number)
	local cellW, cellH = boardSize.X / 8, boardSize.Y / 8
	local cellMin = math.min(cellW, cellH)
	local fx1, fy1 = squareToCellCoords(fromSq, flipped)
	local fx2, fy2 = squareToCellCoords(toSq, flipped)
	local pFrom = Vector2.new((fx1 + 0.5) * cellW, (fy1 + 0.5) * cellH)
	local pTo = Vector2.new((fx2 + 0.5) * cellW, (fy2 + 0.5) * cellH)
	if (pTo - pFrom).Magnitude < 1 then return end

	local df = math.abs((fromSq - 1) % 8 - (toSq - 1) % 8)
	local dr = math.abs((fromSq - 1) // 8 - (toSq - 1) // 8)
	local isKnight = (df == 1 and dr == 2) or (df == 2 and dr == 1)

	local thickness = math.max(4, math.round(cellMin * 0.11 * scaleFactor))
	local tipBack = cellMin * 0.18
	local startOffset = cellMin * 0.16
	local headLen = cellMin * 0.34 * scaleFactor
	local lastDir: Vector2
	local tipPoint: Vector2

	if isKnight then
		local delta = pTo - pFrom
		local elbow = math.abs(delta.X) > math.abs(delta.Y) and Vector2.new(pTo.X, pFrom.Y) or Vector2.new(pFrom.X, pTo.Y)
		local dir1 = (elbow - pFrom).Unit
		local dir2 = (pTo - elbow).Unit
		lastDir = dir2
		tipPoint = pTo - dir2 * tipBack
		drawArrowSegment(parent, pFrom + dir1 * startOffset, elbow, thickness, color, transparency, zIndex)
		drawArrowSegment(parent, elbow, tipPoint, thickness, color, transparency, zIndex)
	else
		local dir = (pTo - pFrom).Unit
		lastDir = dir
		tipPoint = pTo - dir * tipBack
		drawArrowSegment(parent, pFrom + dir * startOffset, tipPoint, thickness, color, transparency, zIndex)
	end

	local wingAngle = math.rad(38)
	for _, sign in ipairs({ 1, -1 }) do
		local a = wingAngle * sign
		local cosA, sinA = math.cos(a), math.sin(a)
		local rot = Vector2.new(lastDir.X * cosA - lastDir.Y * sinA, lastDir.X * sinA + lastDir.Y * cosA)
		drawArrowSegment(parent, tipPoint, tipPoint - rot * headLen, thickness, color, transparency, zIndex + 1)
	end
end

local function createSquareHighlight(parent: Instance, sq: number, flipped: boolean, fillColor: Color3, fillTrans: number, strokeColor: Color3, badgeText: string?, zIndex: number)
	local fx, fy = squareToCellCoords(sq, flipped)
	local box = Instance.new("Frame")
	box.Name = "HintSquare_" .. tostring(sq)
	box.BackgroundColor3 = fillColor
	box.BackgroundTransparency = fillTrans
	box.BorderSizePixel = 0
	box.Position = UDim2.fromScale(fx / 8, fy / 8)
	box.Size = UDim2.fromScale(0.125, 0.125)
	box.ZIndex = zIndex
	box.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.12, 0)
	corner.Parent = box

	local stroke = Instance.new("UIStroke")
	stroke.Color = strokeColor
	stroke.Thickness = 2.5
	stroke.Transparency = 0.15
	stroke.Parent = box

	if badgeText and #badgeText > 0 then
		local lbl = Instance.new("TextLabel")
		lbl.Name = "Badge"
		lbl.BackgroundColor3 = strokeColor
		lbl.BackgroundTransparency = 0.18
		lbl.BorderSizePixel = 0
		lbl.AnchorPoint = Vector2.new(1, 0)
		lbl.Position = UDim2.fromScale(0.96, 0.04)
		lbl.Size = UDim2.fromScale(0.52, 0.20)
		lbl.Font = Enum.Font.GothamBold
		lbl.Text = badgeText
		lbl.TextColor3 = Color3.fromRGB(15, 20, 28)
		lbl.TextScaled = true
		lbl.ZIndex = zIndex + 2
		lbl.Parent = box
		local bc = Instance.new("UICorner")
		bc.CornerRadius = UDim.new(0.3, 0)
		bc.Parent = lbl
	end
end

local function drawCb3DHint(result: any, curSnap: StateSnapshot): boolean
	local function resolveSqPart(sq64: number): BasePart?
		if IS_CHESS_COOKIE then
			local b = workspace:FindFirstChild("Board")
			if not b then return nil end
			local x, y = CK.fromSq64(sq64)
			local node = b:FindFirstChild(tostring(x) .. "," .. tostring(y))
			if node then
				if node:IsA("BasePart") then return node end
				if node:IsA("Model") then return node.PrimaryPart or node:FindFirstChildWhichIsA("BasePart") end
			end
			return nil
		end
		local tbl = curSnap.bv and curSnap.bv.tableRef
		local squares = tbl and tbl.squares
		if typeof(squares) ~= "Instance" then return nil end
		local p = squares:FindFirstChild(tostring(sq64))
		return (p and p:IsA("BasePart")) and p or nil
	end

	local mv: NormMove = result.move
	local fromPart = resolveSqPart(mv.from64)
	local toPart = resolveSqPart(mv.to64)
	if not fromPart or not toPart then
		clearCb3DHint()
		return false
	end

	local tbl = curSnap.bv and curSnap.bv.tableRef
	local boardId = IS_CHESS_COOKIE and tostring(curSnap.bv and curSnap.bv.cm and curSnap.bv.cm.id or 0) or tostring(tbl and tbl.id or 0)
	local hintKey = boardId .. ":" .. mv.uci .. ":" .. tostring(CFG.ShowTop2Arrow and (result.secondMove and result.secondMove.uci or "") or "")
	if Cb3DHintFolder and Cb3DHintFolder.Parent and cbCache.last3DKey == hintKey then
		return true
	end
	clearCb3DHint()
	cbCache.last3DKey = hintKey

	local folder = Instance.new("Folder")
	folder.Name = "SonChess3DHint"
	folder.Parent = workspace.CurrentCamera or workspace
	Cb3DHintFolder = folder

	local function makeSqPad(sqPart: BasePart, color: Color3, trans: number)
		local pad = Instance.new("Part")
		pad.Anchored = true
		pad.CanCollide = false
		pad.CanQuery = false
		pad.CanTouch = false
		pad.CastShadow = false
		pad.Material = Enum.Material.SmoothPlastic
		pad.Color = color
		pad.Transparency = trans
		pad.Size = Vector3.new(sqPart.Size.X * 0.9, 0.012, sqPart.Size.Z * 0.9)
		pad.CFrame = sqPart.CFrame * CFrame.new(0, sqPart.Size.Y * 0.5 + 0.008, 0)
		pad.Parent = folder
	end

	local function makeBar(a: Vector3, b: Vector3, color: Color3, trans: number, width: number)
		local diff = b - a
		local len = diff.Magnitude
		if len < 0.04 then return end
		local bar = Instance.new("Part")
		bar.Anchored = true
		bar.CanCollide = false
		bar.CanQuery = false
		bar.CanTouch = false
		bar.CastShadow = false
		bar.Material = Enum.Material.Neon
		bar.Color = color
		bar.Transparency = trans
		bar.Size = Vector3.new(width, 0.016, len)
		bar.CFrame = CFrame.lookAt((a + b) * 0.5, b)
		bar.Parent = folder
	end

	local function make3DSeg(p1: Vector3, p2: Vector3, color: Color3, trans: number, radius: number, withHead: boolean)
		local diff = p2 - p1
		local len = diff.Magnitude
		if len < 0.05 then return end
		local width = radius * 2

		if withHead then
			local dir = diff.Unit
			local headLen = math.clamp(len * 0.3, width * 1.4, width * 2.3)
			local perp = Vector3.new(-dir.Z, 0, dir.X)
			local shaftEnd = p2 - dir * (headLen * 0.35)
			makeBar(p1, shaftEnd, color, trans, width)
			local wL = p2 - dir * headLen + perp * (headLen * 0.65)
			local wR = p2 - dir * headLen - perp * (headLen * 0.65)
			makeBar(p2, wL, color, trans, width * 0.92)
			makeBar(p2, wR, color, trans, width * 0.92)
		else
			makeBar(p1, p2, color, trans, width)
		end
	end

	local function draw3DArrow(fPart: BasePart, tPart: BasePart, fSq: number, tSq: number, color: Color3, trans: number, radius: number, lift: number)
		local pA = fPart.Position + Vector3.new(0, lift, 0)
		local pB = tPart.Position + Vector3.new(0, lift, 0)
		local df = math.abs((fSq - 1) % 8 - (tSq - 1) % 8)
		local dr = math.abs((fSq - 1) // 8 - (tSq - 1) // 8)
		if (df == 1 and dr == 2) or (df == 2 and dr == 1) then
			local cSq = (dr == 2) and (((tSq - 1) // 8) * 8 + ((fSq - 1) % 8) + 1) or (((fSq - 1) // 8) * 8 + ((tSq - 1) % 8) + 1)
			local cPart = resolveSqPart(cSq)
			if cPart then
				local pC = cPart.Position + Vector3.new(0, lift, 0)
				make3DSeg(pA, pC, color, trans, radius, false)
				make3DSeg(pC, pB, color, trans, radius, true)
				return
			end
		end
		make3DSeg(pA, pB, color, trans, radius, true)
	end

	local mainColor = (result.trusted == false) and Color3.fromRGB(239, 68, 68) or CFG.HintColor
	makeSqPad(fromPart, CFG.FromColor, 0.72)
	makeSqPad(toPart, CFG.ToColor, 0.68)

	local sqSize = math.min(fromPart.Size.X, fromPart.Size.Z)
	local yLift = math.max(fromPart.Size.Y, toPart.Size.Y) * 0.5 + 0.03
	local mainRadius = math.max(0.045, sqSize * 0.085)
	draw3DArrow(fromPart, toPart, mv.from64, mv.to64, mainColor, 0.18, mainRadius, yLift)

	if CFG.ShowTop2Arrow and result.secondMove and result.secondMove.from64 and result.secondMove.to64 then
		local f2 = resolveSqPart(result.secondMove.from64)
		local t2 = resolveSqPart(result.secondMove.to64)
		if f2 and t2 then
			draw3DArrow(f2, t2, result.secondMove.from64, result.secondMove.to64, CFG.Top2Color, 0.48, mainRadius * 0.7, yLift + 0.03)
		end
	end
	return true
end

drawHint = function(result: any, snap: StateSnapshot?): boolean
	if not result or not result.move or not isMyTurn() then return false end
	if hintResizeConn then hintResizeConn:Disconnect(); hintResizeConn = nil end
	if hintGui then hintGui:Destroy(); hintGui = nil end

	local curSnap = snap or getStateSnapshot()
	if not curSnap then return false end
	currentHintResult = result

	local drew3D = false
	if (IS_CHESSBLOX and not (curSnap.bv and curSnap.bv.isPuzzle)) or IS_CHESS_COOKIE then
		drew3D = drawCb3DHint(result, curSnap)
	else
		clearCb3DHint()
	end

	local frame = findBoardFrame()
	if not frame or not isGuiActuallyVisible(frame) then
		return drew3D
	end

	local bv = curSnap.bv
	local flipped = bv and (bv.flipped == true) or (curSnap.turn == -1)
	local absSize = frame.AbsoluteSize
	if absSize.X < 40 or absSize.Y < 40 then absSize = Vector2.new(480, 480) end

	local container = Instance.new("Frame")
	container.Name = "SonChessHint"
	container.BackgroundTransparency = 1
	if IS_CHESSBLOX and frame.Name == "Squares" and frame.Parent and frame.Parent:IsA("GuiObject") then
		container.AnchorPoint = frame.AnchorPoint
		container.Position = frame.Position
		container.Size = frame.Size
		container.ZIndex = 60
		container.Parent = frame.Parent
	else
		container.Size = UDim2.fromScale(1, 1)
		container.ZIndex = 45
		container.Parent = frame
	end
	hintGui = container

	local mv: NormMove = result.move
	local pieceId = math.abs(curSnap.board64[mv.from64] or 0)
	local fromBadge = (PIECE_CODES[pieceId] or "?") .. " " .. sq64ToAlg(mv.from64)
	local promoTag = (mv.promo ~= 0) and ("=" .. (ID_TO_PROMO[mv.promo] or "Q")) or ""
	local isCapture = (curSnap.board64[mv.to64] or 0) ~= 0
	local toBadge = (isCapture and "x " or "> ") .. sq64ToAlg(mv.to64) .. promoTag

	createSquareHighlight(container, mv.from64, flipped, CFG.FromColor, 0.72, CFG.FromColor, fromBadge, 46)
	createSquareHighlight(container, mv.to64, flipped, CFG.ToColor, 0.66, CFG.ToColor, toBadge, 46)

	if CFG.ShowTop2Arrow and result.secondMove and result.secondMove.from64 and result.secondMove.to64 then
		drawPixelArrow(container, absSize, result.secondMove.from64, result.secondMove.to64, flipped, CFG.Top2Color, 0.55, 0.72, 47)
	end

	local mainColor = (result.trusted == false) and Color3.fromRGB(239, 68, 68) or CFG.HintColor
	drawPixelArrow(container, absSize, mv.from64, mv.to64, flipped, mainColor, 0.16, 1.0, 49)

	hintResizeConn = frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if alive and CFG.HintEnabled and currentHintResult == result and isMyTurn() then
			task.defer(drawHint, result)
		end
	end)
	return true
end

return clearHint, drawHint
end)()

local function updatePara(para: any, content: string)
	if not para or type(para.SetContent) ~= "function" then return end
	if paraCache[para] == content then return end
	paraCache[para] = content
	elevateIdentity()
	pcall(para.SetContent, para, content)
end

local function safeNotify(opts: { Title: string, Content: string, Duration: number?, Type: string? })
	if not Window or type(Window.Notify) ~= "function" then return end
	elevateIdentity()
	pcall(Window.Notify, Window, opts)
end

local function clickUiButton(root: Instance?, textMatch: { string }): boolean
	if typeof(root) ~= "Instance" then return false end
	for _, obj in ipairs(root:GetDescendants()) do
		if (obj:IsA("TextButton") or obj:IsA("TextLabel")) and isGuiActuallyVisible(obj) then
			for _, targetText in ipairs(textMatch) do
				if obj.Text == targetText then
					local btn: Instance? = obj:IsA("TextButton") and obj or obj.Parent
					while btn and not btn:IsA("GuiButton") do btn = btn.Parent end
					if btn and btn:IsA("GuiButton") and type(fireSignalFn) == "function" then
						pcall(fireSignalFn, btn.Activated)
						pcall(fireSignalFn, btn.MouseButton1Click)
						return true
					end
				end
			end
		end
	end
	return false
end

local function claimRoChessTasks()
	if not IS_ROCHESS or not App or not App.pages or not App.pages.tasks then return 0 end
	local tasksPage = App.pages.tasks
	if type(tasksPage.claim) ~= "function" then return 0 end
	local t = App.tasks or (App.profile and App.profile.tasks)
	if type(t) ~= "table" then return 0 end
	local claimed = 0
	local pMap, cMap, gMap = t.p or {}, t.c or {}, t.g or {}
	for _, def in ipairs(RoConfig.DAILY_TASKS or {}) do
		local goal = tonumber(gMap[def.id]) or def.goal or 1
		if (tonumber(pMap[def.id]) or 0) >= goal and not cMap[def.id] then
			pcall(tasksPage.claim, def.id)
			claimed += 1
		end
	end
	local w = t.w
	if type(w) == "table" and not w.c and (tonumber(w.p) or 0) >= (tonumber(w.goal) or 1e9) then
		pcall(tasksPage.claim, w.id)
		claimed += 1
	end
	return claimed
end

local function claimCbDaily(): number
	if not IS_CHESSBLOX then return 0 end
	local pg = lp:FindFirstChild("PlayerGui")
	local daily = pg and pg:FindFirstChild("PerksHUD") and pg.PerksHUD:FindFirstChild("Daily")
	if daily then
		for _, d in ipairs(daily:GetDescendants()) do
			if d:IsA("TextButton") and d.Text:find("CLAIM", 1, true) and type(fireSignalFn) == "function" then
				pcall(fireSignalFn, d.Activated)
				pcall(fireSignalFn, d.MouseButton1Click)
				return 1
			end
		end
	end
	return 0
end

local function refreshGoalsUI()
	if not QuestGoalsPara then return end
	scanControllers(false)

	if IS_ROCHESS then
		local p = App and App.profile
		if not p then updatePara(QuestGoalsPara, "Loading profile..."); return end
		local r = p.ratings or {}
		local t = App.tasks or p.tasks or {}
		local lines = {
			string.format(
				"B:%d Z:%d R:%d | Puz:%d | Tokens:%d",
				r.bullet and r.bullet.r or 800, r.blitz and r.blitz.r or 800,
				r.rapid and r.rapid.r or 800, p.puzzle and p.puzzle.r or 400, tonumber(t.tokens) or 0
			),
		}
		local pMap, cMap, gMap = t.p or {}, t.c or {}, t.g or {}
		for _, def in ipairs(RoConfig.DAILY_TASKS or {}) do
			local goal = tonumber(gMap[def.id]) or def.goal or 1
			local prog = math.min(tonumber(pMap[def.id]) or 0, goal)
			local tag = cMap[def.id] and "[DONE]" or string.format("[%d/%d]", prog, goal)
			table.insert(lines, string.format("%s %s", tag, string.format(def.fmt or def.label, goal)))
		end
		if type(t.w) == "table" then
			local w = t.w
			local wGoal = tonumber(w.goal) or 1
			local wProg = math.min(tonumber(w.p) or 0, wGoal)
			local wTag = w.c and "[DONE]" or string.format("[%d/%d]", wProg, wGoal)
			table.insert(lines, string.format("%s Weekly: %s", wTag, tostring(w.label or w.id)))
		end
		updatePara(QuestGoalsPara, table.concat(lines, "\n"))
		return
	end

	if IS_CHESSBLOX then
		local elo = tonumber(lp:GetAttribute("Elo")) or 100
		local rElo = tonumber(lp:GetAttribute("RankedElo")) or 1000
		local lvl = tonumber(lp:GetAttribute("Level")) or 1
		local xp = tonumber(lp:GetAttribute("XP")) or 0
		local pawns = tonumber(lp:GetAttribute("Pawns")) or 0
		local wins = tonumber(lp:GetAttribute("Wins")) or 0
		local gamesN = tonumber(lp:GetAttribute("Games")) or 0
		local dailyDay = tonumber(lp:GetAttribute("DailyDay")) or 0
		local puzDone = lp:GetAttribute("PuzzleSolved") == true
		local lines = {
			string.format("Lv.%d (XP %d) | Pawns: %d", lvl, xp, pawns),
			string.format("Elo: %d | Ranked: %d | W/G: %d/%d", elo, rElo, wins, gamesN),
			string.format("Daily Day %d | Daily Puzzle: %s", dailyDay + 1, puzDone and "DONE" or "Pending"),
		}
		local rawAch = lp:GetAttribute("Ach")
		if type(rawAch) == "string" and #rawAch > 0 then
			if rawAch ~= cbCache.lastAchRaw then
				cbCache.lastAchRaw = rawAch
				cbCache.lastAchSummary = nil
				local okA, achTbl = pcall(HttpService.JSONDecode, HttpService, rawAch)
				if okA and type(achTbl) == "table" and type(achTbl.p) == "table" then
					local ap = achTbl.p
					cbCache.lastAchSummary = string.format(
						"Puzzles: %d | Rush: %d | Streak: %d | Fast: %d",
						tonumber(ap.puzzles) or 0, tonumber(ap.rush) or 0,
						tonumber(ap.streak) or 0, tonumber(ap.fast) or 0
					)
				end
			end
			if cbCache.lastAchSummary then
				table.insert(lines, cbCache.lastAchSummary)
			end
		end
		updatePara(QuestGoalsPara, table.concat(lines, "\n"))
		return
	end

	if IS_CHESS_COOKIE then
		local refs = CK.profRefs
		if not refs or not refs.elo or not refs.elo.Parent then
			local pg = lp:FindFirstChild("PlayerGui")
			local prof = pg and pg:FindFirstChild("profile")
			if prof then
				refs = {}
				local rankSet = { BRONZE = true, SILVER = true, GOLD = true, PLATINUM = true, DIAMOND = true, MASTER = true, GRANDMASTER = true, UNRANKED = true }
				for _, d in ipairs(prof:GetDescendants()) do
					if d:IsA("TextLabel") then
						if d.Name == "elo" and d.Text:find("ELO", 1, true) and not d.Text:find("change", 1, true) then
							refs.elo = d
						elseif d.Name == "info" and tonumber(d.Text) then
							local p = d.Parent and d.Parent:FindFirstChild("title")
							if p and p:IsA("TextLabel") and p.Text == "Ranked Wins" then refs.wins = d end
						elseif d.Name == "title" and rankSet[string.upper(d.Text)] then
							refs.tier = d
						end
					end
				end
				CK.profRefs = refs
			end
		end
		local tier = (refs and refs.tier and refs.tier.Text) or "?"
		local eloTxt = (refs and refs.elo and refs.elo.Text) or "?"
		local winsTxt = (refs and refs.wins and refs.wins.Text) or "?"
		local cm = CK.getMatch()
		local mLine = cm and string.format("In Match (%s) | Round %d", tostring(cm.mode or "?"), tonumber(cm.round) or 1) or "In Lobby / Idle"
		updatePara(QuestGoalsPara, string.format("Rank: %s | %s\nRanked Wins: %s\n%s", tier, eloTxt, winsTxt, mLine))
		return
	end

	local p = GameCtx and GameCtx.profile
	local prog = p and p.progress
	if not p or not prog then updatePara(QuestGoalsPara, "Loading profile..."); return end
	local r = p.ratings or {}
	local lines = {
		string.format(
			"Lv.%d (%d/%d XP) | Coins %d\nB:%d Z:%d R:%d | Puz:%d",
			tonumber(prog.level) or 1,
			tonumber(prog.levelXp) or 0,
			tonumber(prog.levelNeed) or 100,
			tonumber(prog.coins) or 0,
			r.bullet and r.bullet.rating or 400, r.blitz and r.blitz.rating or 400,
			r.rapid and r.rapid.rating or 400, tonumber(p.puzzle) or 400
		),
	}
	for _, g in ipairs(prog.goals or {}) do
		local meta = CdProgression.goal(g.id)
		local label = meta and meta.text or g.id
		local target = meta and meta.target or "?"
		local tag = g.done and "[DONE]" or string.format("[%s/%s]", tostring(g.progress or 0), tostring(target))
		table.insert(lines, string.format("%s %s", tag, label))
	end
	updatePara(QuestGoalsPara, table.concat(lines, "\n"))
end

local function triggerHintAsync(force: boolean?)
	elevateIdentity()
	if not isMyTurn() then
		clearHint()
		if force then
			safeNotify({ Title = "Hint", Content = "Not your turn.", Duration = 2, Type = "Warning" })
		else
			updatePara(HintStatusPara, "Opponent turn...")
		end
		return
	end

	local snap = getStateSnapshot()
	if not snap or #snap.legalMoves == 0 then
		if force then updatePara(HintStatusPara, "No legal moves.") end
		return
	end

	local fen = snap.fen
	if not force and fen then
		if fen == inFlightHintFen then return end
		if fen == lastHintFen then
			if CFG.HintEnabled and currentHintResult and not (hintGui and hintGui.Parent) and not (Cb3DHintFolder and Cb3DHintFolder.Parent) then
				drawHint(currentHintResult, snap)
			end
			return
		end
	end

	requestSeq += 1
	local mySeq = requestSeq
	inFlightHintFen = fen
	updatePara(HintStatusPara, "Analyzing (" .. CFG.ApiProvider .. ")...")

	task.spawn(function()
		elevateIdentity()
		local res = solveBestMove(snap)
		if res and res.trusted == false and CFG.StrictEngine and CFG.ApiProvider ~= "Offline AlphaBeta" and httpRequest and snap.fen then
			updatePara(HintStatusPara, "Retrying Cloud Stockfish...")
			task.wait(0.35)
			if alive and mySeq == requestSeq and isMyTurn() then
				local retry = EngineApi.stockfishOnline(snap.fen, math.min(13, CFG.Depth), snap.legalMoves)
					or EngineApi.chessApi(snap.fen, CFG.Depth, snap.legalMoves, true)
				if retry then
					res = guardEngineMove(snap, retry)
					res.fen = snap.fen
				end
			end
		end
		if inFlightHintFen == fen then inFlightHintFen = nil end
		if not alive or mySeq ~= requestSeq or not res or not res.move then return end
		if not isMyTurn() then
			clearHint()
			updatePara(HintStatusPara, "Opponent turn...")
			return
		end

		local nowSnap = getStateSnapshot()
		if not nowSnap or nowSnap.turn ~= snap.turn or (fen and nowSnap.fen ~= fen) then return end

		lastHintFen = fen
		local label = formatMoveLabel(nowSnap, res.move)
		updatePara(HintStatusPara, string.format("%s | %s (%s)", label, tostring(res.evalText or "?"), tostring(res.source or "?")))

		if CFG.HintEnabled then drawHint(res, nowSnap) end
		if force or CFG.NotifyHints then
			safeNotify({
				Title = "Best Move",
				Content = label .. " | " .. tostring(res.evalText) .. " (" .. tostring(res.source) .. ")",
				Duration = 2.5,
				Type = res.trusted == false and "Warning" or "Info",
			})
		end
	end)
end

local autoRunning = false
local lastAutoBoardKey: string? = nil

local function stepAutoPlay()
	if not CFG.AutoPlayEnabled or not alive then return end
	if not isMyTurn() then
		lastAutoBoardKey = nil
		if hintGui or Cb3DHintFolder then clearHint() end
		return
	end

	local preKey = getActiveBoardKey()
	if preKey and preKey == lastAutoBoardKey then return end

	local snap = getStateSnapshot()
	if not snap or #snap.legalMoves == 0 then return end

	local fen = snap.fen
	if fen and (fen == lastAutoFen or fen == inFlightAutoFen) then
		lastAutoBoardKey = preKey
		return
	end

	inFlightAutoFen = fen
	updatePara(HintStatusPara, "Thinking (" .. CFG.ApiProvider .. ")...")

	local res = solveBestMove(snap)

	if res and res.trusted == false and CFG.StrictEngine and CFG.ApiProvider ~= "Offline AlphaBeta" and httpRequest and isMyTurn() then
		local mode = getCurrentMode()
		if mode == "game" or mode == "online" or mode == "bot" then
			for _, waitRetry in ipairs({ 0.4, 0.7 }) do
				if not alive or not CFG.AutoPlayEnabled or not isMyTurn() then break end
				updatePara(HintStatusPara, "Retrying Engine API...")
				task.wait(waitRetry)
				if isMyTurn() and getActiveBoardKey() == preKey then
					local retry = solveBestMove(snap)
					if retry and retry.trusted then
						res = retry
						break
					end
				else
					break
				end
			end
		end
	end

	if inFlightAutoFen == fen then inFlightAutoFen = nil end
	if not alive or not CFG.AutoPlayEnabled or not isMyTurn() or not res or not res.move then return end

	if CFG.HintEnabled then drawHint(res, snap) end
	local label = formatMoveLabel(snap, res.move)
	updatePara(HintStatusPara, string.format("%s | %s (%s)", label, tostring(res.evalText or "?"), tostring(res.source or "?")))

	local modeNow = getCurrentMode()
	local waitSec = (modeNow == "puzzle" or modeNow == "rush") and CFG.PuzzleDelay or CFG.MoveDelay
	if (modeNow == "game" or modeNow == "online" or modeNow == "bot") and CFG.HumanJitter > 0 then
		waitSec += math.random() * CFG.HumanJitter
	end
	if waitSec > 0 then task.wait(waitSec) end

	if not alive or not CFG.AutoPlayEnabled or not isMyTurn() then return end
	if preKey and getActiveBoardKey() ~= preKey then return end

	lastAutoBoardKey = preKey
	lastAutoFen = fen
	lastHintFen = fen
	executeMoveOnBoard(snap, res.move)
end

local function startAuto()
	if autoRunning then return end
	autoRunning = true
	task.spawn(function()
		elevateIdentity()
		while alive and CFG.AutoPlayEnabled do
			local ok, err = pcall(stepAutoPlay)
			if not ok then updatePara(HintStatusPara, "Err: " .. tostring(err)) end
			task.wait(0.18)
		end
		autoRunning = false
	end)
end

local function ensureAutoPlay(state: boolean)
	if CFG.AutoPlayEnabled == state then return end
	if AutoPlayToggleCtrl and type(AutoPlayToggleCtrl.Set) == "function" then
		elevateIdentity()
		pcall(AutoPlayToggleCtrl.Set, AutoPlayToggleCtrl, state)
	else
		CFG.AutoPlayEnabled = state
		if state then startAuto() end
	end
end

local stopAllAutomation, startSmartAutoQuest, startQuickFarm = (function()

local function getCdGoalRemaining(goalId: string): number
	local gList = GameCtx and GameCtx.profile and GameCtx.profile.progress and GameCtx.profile.progress.goals or {}
	for _, g in ipairs(gList) do
		if g.id == goalId then
			if g.done then return 0 end
			local meta = CdProgression and CdProgression.goal(goalId)
			local target = meta and meta.target or 1
			return math.max(1, target - (tonumber(g.progress) or 0))
		end
	end
	return 0
end

local function isNamedGuiVisible(root: Instance?, nameSet: { [string]: boolean }): boolean
	if typeof(root) ~= "Instance" then return false end
	for _, obj in ipairs(root:GetDescendants()) do
		if nameSet[obj.Name] and obj:IsA("GuiObject") and isGuiActuallyVisible(obj) then
			return true
		end
	end
	return false
end

local function runAutoPuzzle(mode: string, targetCount: number, questGoalId: string?)
	if CFG.AutoPuzzleRunning then return end
	CFG.AutoPuzzleRunning = true
	puzzlesSolvedInSession = 0

	task.spawn(function()
		elevateIdentity()
		scanControllers(true)

		if IS_ROCHESS then
			if mode == "rush" and getCurrentMode() ~= "rush" then
				pcall(App.openRush); task.wait(0.8)
			elseif mode ~= "rush" and getCurrentMode() ~= "puzzle" then
				pcall(App.openPuzzles); task.wait(0.8)
			end

			local lastSolvedKey: any = nil
			while alive and CFG.AutoPuzzleRunning do
				local curMode = getCurrentMode()
				if curMode == "puzzle" or curMode == "rush" then
					local s = App.session
					local pz = s and s.pz
					if isMyTurn() then
						local snap = getStateSnapshot()
						if snap then
							local res = tryGetPuzzleSolution(snap) or solveBestMove(snap)
							if res and res.move and isMyTurn() then
								local nowSnap = getStateSnapshot()
								local mv = nowSnap and resolveLegalMove(nowSnap.legalMoves, res.move.uci)
								if mv and nowSnap then
									if CFG.HintEnabled then drawHint(res, nowSnap) end
									executeMoveOnBoard(nowSnap, mv)
									updatePara(QuestStatusPara, string.format("Puzzle (%s): %d solved", mode, puzzlesSolvedInSession))
									task.wait(math.max(0.2, CFG.PuzzleDelay))
								end
							end
						end
					elseif s and s.over and pz then
						local pKey = (pz.data and pz.data.id) or pz.fen or tostring(s.id)
						if lastSolvedKey ~= pKey then
							lastSolvedKey = pKey
							puzzlesSolvedInSession += 1
							refreshGoalsUI()
						end
						if targetCount > 0 and puzzlesSolvedInSession >= targetCount then
							updatePara(QuestStatusPara, string.format("Puzzle done (%d/%d).", puzzlesSolvedInSession, targetCount))
							break
						end
						task.wait(0.45)
						local pageFrame = (curMode == "rush") and (App.pages.rush and App.pages.rush.frame) or (App.pages.puzzles and App.pages.puzzles.frame)
						clickUiButton(pageFrame, { "Next", "Play Again", "Start" })
						task.wait(0.7)
					end
				else
					if mode == "rush" then pcall(App.openRush) else pcall(App.openPuzzles) end
					task.wait(0.8)
				end
				task.wait(0.18)
			end
		elseif IS_CHESSBLOX then
			local lastSolvedFen: string? = nil
			while alive and CFG.AutoPuzzleRunning do
				scanCbControllers(false)
				if not isCbPuzzleActive() then
					if type(CbPuzzleStartMode) == "function" then
						updatePara(QuestStatusPara, "Opening PuzzleHub (" .. mode .. ")...")
						pcall(CbPuzzleStartMode, mode == "rush" and "rush" or "rated")
						task.wait(1.0)
					else
						local pg = lp:FindFirstChild("PlayerGui")
						local ph = pg and pg:FindFirstChild("PuzzleHub")
						if ph and ph:IsA("ScreenGui") then
							ph.Enabled = true
							clickUiButton(ph, { mode == "rush" and "PUZZLE RUSH" or "SOLVE", "Rated", "Rush" })
						end
						task.wait(1.0)
					end
				elseif isMyTurn() then
					local snap = getStateSnapshot()
					if snap then
						local res = tryGetPuzzleSolution(snap) or solveBestMove(snap)
						if res and res.move and isMyTurn() then
							local nowSnap = getStateSnapshot()
							local mv = nowSnap and resolveLegalMove(nowSnap.legalMoves, res.move.uci)
							if mv and nowSnap then
								if CFG.HintEnabled then drawHint(res, nowSnap) end
								executeMoveOnBoard(nowSnap, mv)
								local countShown = (mode == "rush" and tonumber(CbPuzzleState and CbPuzzleState.score)) or puzzlesSolvedInSession
								updatePara(QuestStatusPara, string.format("Puzzle (%s): %d solved", mode, countShown))
								task.wait(math.max(0.25, CFG.PuzzleDelay))
							end
						end
					end
				elseif type(CbPuzzleState) == "table" and (CbPuzzleState.solved or CbPuzzleState.done) then
					local pKey = tostring(CbPuzzleState.fen or os.clock())
					if lastSolvedFen ~= pKey then
						lastSolvedFen = pKey
						puzzlesSolvedInSession += 1
						refreshGoalsUI()
					end
					if targetCount > 0 and puzzlesSolvedInSession >= targetCount then
						updatePara(QuestStatusPara, string.format("Puzzle done (%d/%d).", puzzlesSolvedInSession, targetCount))
						break
					end
					task.wait(0.55)
					local pg = lp:FindFirstChild("PlayerGui")
					local ph = pg and pg:FindFirstChild("PuzzleHub")
					clickUiButton(ph, { "NEXT", "Next", "NEXT PUZZLE", "PLAY AGAIN", "Play Again", "RETRY" })
					task.wait(0.75)
				end
				task.wait(0.2)
			end
		else
			if not GameCtx or not PuzzleViewInst then
				CFG.AutoPuzzleRunning = false
				return
			end
			if getCurrentMode() ~= "puzzle" then
				pcall(GameCtx.startPuzzles, mode); task.wait(0.9)
			end
			local lastSolvedId: any = nil
			while alive and CFG.AutoPuzzleRunning do
				scanControllers(false)
				if questGoalId and getCdGoalRemaining(questGoalId) <= 0 then
					updatePara(QuestStatusPara, "Puzzle goal completed.")
					pcall(PuzzleViewInst.exit)
					break
				end
				if getCurrentMode() ~= "puzzle" then
					if mode == "daily" and puzzlesSolvedInSession >= 1 then break end
					pcall(GameCtx.startPuzzles, mode); task.wait(0.8)
				else
					local rushScore: number? = nil
					if mode == "rush" and type(PuzzleViewInst.endRush) == "function" and type(getUpvaluesFn) == "function" then
						local rOk, rUps = pcall(getUpvaluesFn, PuzzleViewInst.endRush)
						if rOk and type(rUps) == "table" then
							for _, v in pairs(rUps) do
								if type(v) == "table" and type(v.score) == "number" and type(v.lives) == "number" then
									rushScore = v.score; break
								end
							end
						end
					end
					if mode == "rush" and rushScore and targetCount > 0 and rushScore >= targetCount then
						puzzlesSolvedInSession = rushScore
						updatePara(QuestStatusPara, string.format("Rush target reached (%d/%d), submitting...", rushScore, targetCount))
						task.wait(0.25)
						pcall(PuzzleViewInst.endRush)
						task.wait(0.9)
						pcall(PuzzleViewInst.exit)
						refreshGoalsUI()
						break
					end
					if isMyTurn() then
						local snap = getStateSnapshot()
						if snap then
							local res = tryGetPuzzleSolution(snap) or solveBestMove(snap)
							if res and res.move and isMyTurn() then
								local nowSnap = getStateSnapshot()
								local mv = nowSnap and resolveLegalMove(nowSnap.legalMoves, res.move.uci)
								if mv and nowSnap then
									if CFG.HintEnabled then drawHint(res, nowSnap) end
									executeMoveOnBoard(nowSnap, mv)
									local shownCount = (mode == "rush" and rushScore) or puzzlesSolvedInSession
									updatePara(QuestStatusPara, string.format("Puzzle (%s): %d solved", mode, shownCount))
									task.wait(math.max(0.2, CFG.PuzzleDelay))
								end
							end
						end
					elseif BoardViewInstance and type(BoardViewInstance.legal) == "table" and #BoardViewInstance.legal == 0 then
						local frame = PuzzleViewInst.frame
						local nextReady = isNamedGuiVisible(frame, { Next = true })
						if not nextReady and typeof(frame) == "Instance" then
							for _, obj in ipairs(frame:GetDescendants()) do
								if (obj:IsA("TextButton") or obj:IsA("TextLabel"))
									and (obj.Text == "Next Puzzle" or obj.Text == "Back" or obj.Text == "Play Again")
									and isGuiActuallyVisible(obj)
								then
									nextReady = true; break
								end
							end
						end
						if nextReady then
							local pObj = getCdPuzzleState()
							local pId = (pObj and pObj.id) or (currentHintResult and currentHintResult.fen) or os.clock()
							if mode == "rush" then
								updatePara(QuestStatusPara, "Rush ended early, retrying...")
								task.wait(0.6)
								pcall(PuzzleViewInst.next)
								task.wait(0.7)
							else
								if lastSolvedId ~= pId then
									lastSolvedId = pId
									puzzlesSolvedInSession += 1
									refreshGoalsUI()
								end
								if mode == "daily" then
									task.wait(0.85)
									pcall(PuzzleViewInst.exit)
									refreshGoalsUI()
									break
								elseif targetCount > 0 and puzzlesSolvedInSession >= targetCount then
									task.wait(0.6)
									pcall(PuzzleViewInst.exit)
									refreshGoalsUI()
									break
								else
									task.wait(0.4)
									pcall(PuzzleViewInst.next)
									task.wait(0.65)
								end
							end
						end
					end
				end
				task.wait(0.18)
			end
		end

		CFG.AutoPuzzleRunning = false
	end)
end

local function runAutoLessonOnce(): boolean
	if not IS_CHESSDUELS or CFG.AutoLessonRunning then return false end
	CFG.AutoLessonRunning = true
	updatePara(QuestStatusPara, "Completing 1 lesson...")
	scanControllers(true)
	if not GameCtx then CFG.AutoLessonRunning = false; return false end

	local targetIdx = 1
	local doneMap = GameCtx.profile and GameCtx.profile.lessons or {}
	for idx, lesson in ipairs(CdLessons) do
		if not doneMap[lesson.id] then targetIdx = idx; break end
	end
	local targetId = CdLessons[targetIdx] and CdLessons[targetIdx].id or nil
	local wasDone = targetId and doneMap[targetId] == true or false

	pcall(GameCtx.startLesson, targetIdx)
	task.wait(0.85)

	local idleTicks = 0
	local completed = false
	while alive and CFG.AutoLessonRunning do
		scanControllers(false)
		if getCurrentMode() ~= "lesson" then break end
		if isMyTurn() then
			idleTicks = 0
			local snap = getStateSnapshot()
			if snap then
				local res = trySolveLesson(snap) or solveBestMove(snap)
				if res and res.move then
					local nowSnap = getStateSnapshot()
					local mv = nowSnap and resolveLegalMove(nowSnap.legalMoves, res.move.uci)
					if mv and nowSnap then
						if CFG.HintEnabled then drawHint(res, nowSnap) end
						executeMoveOnBoard(nowSnap, mv)
						task.wait(0.32)
					end
				end
			end
		else
			local frame = LessonViewInst and LessonViewInst.frame
			local finished = isNamedGuiVisible(frame, { NextLesson = true })
			if not finished and targetId and not wasDone and GameCtx.profile and GameCtx.profile.lessons and GameCtx.profile.lessons[targetId] then
				finished = true
			end
			if not finished and typeof(frame) == "Instance" then
				for _, obj in ipairs(frame:GetDescendants()) do
					if obj:IsA("TextLabel") and obj.Text:find("Lesson complete!") and isGuiActuallyVisible(obj) then
						finished = true; break
					end
				end
			end
			if finished then
				completed = true
				updatePara(QuestStatusPara, "Lesson completed, syncing...")
				task.wait(0.95)
				pcall(GameCtx.setMode, "home", "play")
				break
			end
			idleTicks += 1
			if idleTicks > 45 then
				pcall(GameCtx.setMode, "home", "play")
				break
			end
		end
		task.wait(0.2)
	end

	CFG.AutoLessonRunning = false
	refreshGoalsUI()
	return completed
end

local lastQueueTick = 0
local queueSinceAt = 0

local function isCdQueueBanned(): (boolean, number)
	if not IS_CHESSDUELS or not GameCtx or type(GameCtx.profile) ~= "table" then return false, 0 end
	local ban = tonumber(GameCtx.profile.queueBan) or 0
	if ban > 0 then
		return true, math.ceil(ban)
	end
	return false, 0
end

local function ensureCdHomeForSwitch()
	if not IS_CHESSDUELS or not GameCtx then return end

	local mode = getCurrentMode()
	if mode == "home" then return end
	if mode == "puzzle" and PuzzleViewInst and type(PuzzleViewInst.exit) == "function" then
		pcall(PuzzleViewInst.exit)
		task.wait(0.4)
	elseif mode == "queue" then
		CdAction:FireServer("cancelQueue")
		pcall(GameCtx.setMode, "home", "play")
		task.wait(0.4)
	elseif mode == "lesson" or mode == "practice" then
		pcall(GameCtx.setMode, "home", "play")
		task.wait(0.4)
	elseif mode == "game" then
		local curGame = GameViewInst and type(GameViewInst.current) == "function" and GameViewInst.current() or nil
		if not curGame or curGame.over or curGame.past or curGame.you == 0 then
			CdAction:FireServer("lobby")
			pcall(GameCtx.setMode, "home", "play")
			task.wait(0.5)
		end
	end
end

local function startMatchTarget(target: string)
	if os.clock() - lastQueueTick < 2.4 then return end
	lastQueueTick = os.clock()
	scanControllers(false)

	if IS_ROCHESS then
		if not App then return end
		if string.sub(target, 1, 4) == "bot:" then
			pcall(App.startBotGame, string.sub(target, 5), "white")
		elseif not App.searching and not App.joining then
			pcall(App.startSearch, target)
		end
		return
	end

	if IS_CHESSBLOX then
		local pg = lp:FindFirstChild("PlayerGui")
		local tbl = getCbActiveTable()
		if target == "cb:ranked" then
			if tbl and tbl.data and tbl.data.status ~= "playing" then
				local char = lp.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if hum then hum.Sit = false; hum.Jump = true end
				task.wait(0.35)
			end
			local rankedRemote = CbRemotes and CbRemotes:FindFirstChild("Ranked")
			if rankedRemote and rankedRemote:IsA("RemoteEvent") then
				rankedRemote:FireServer("search")
			else
				local rUi = pg and pg:FindFirstChild("RankedUI")
				clickUiButton(rUi, { "QUEUE NOW" })
			end
		else
			if tbl and tbl.data then
				local tid = tonumber(tbl.id) or (CbMySeat and tonumber(CbMySeat.tableId)) or 0
				local cu = pg and pg:FindFirstChild("ChessUI")
				if cu and clickUiButton(cu:FindFirstChild("Result"), { "Rematch" }) then
					return
				end
				if tid > 0 and tbl.data.mode == "bot" then
					local rematch = CbRemotes and CbRemotes:FindFirstChild("Rematch")
					if rematch and rematch:IsA("RemoteEvent") then
						rematch:FireServer(tid)
						return
					end
				end
				if cu and clickUiButton(cu:FindFirstChild("ModePanel"), { "Play a Bot" }) then
					return
				end
				local choose = CbRemotes and CbRemotes:FindFirstChild("ChooseMode")
				if choose and choose:IsA("RemoteEvent") and tid > 0 then
					choose:FireServer(tid, "bot")
					return
				end
			else
				local tablesFolder = workspace:FindFirstChild("ChessTables")
				local char = lp.Character
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				if tablesFolder and hum and hrp and hrp:IsA("BasePart") then
					for _, model in ipairs(tablesFolder:GetChildren()) do
						if model.Name:match("^BotTable_") or model.Name:match("^ChessTable_") then
							for _, seatName in ipairs({ "WhiteSeat", "BlackSeat" }) do
								local seat = model:FindFirstChild(seatName)
								if seat and seat:IsA("Seat") and seat.Occupant == nil then
									hrp.CFrame = seat.CFrame + Vector3.new(0, 2, 0)
									pcall(seat.Sit, seat, hum)
									return
								end
							end
						end
					end
				end
			end
		end
		return
	end

	if IS_CHESS_COOKIE then
		local pg = lp:FindFirstChild("PlayerGui")
		local closeRemote = CK.connections and CK.connections:FindFirstChild("CloseMatch")
		if closeRemote and closeRemote:IsA("RemoteEvent") then pcall(closeRemote.FireServer, closeRemote) end
		if pg then
			local gs = pg:FindFirstChild("GameStatus")
			local endCard = gs and gs:FindFirstChild("EndCard")
			if endCard and isGuiActuallyVisible(endCard) then
				clickUiButton(endCard, { "Play Again", "Lobby", "Close", "Ok", "OK" })
				task.wait(0.4)
			end
		end
		if target == "ck:ranked" then
			local qq = CK.connections and CK.connections:FindFirstChild("JoinQuickQue")
			if qq and qq:IsA("RemoteEvent") then pcall(qq.FireServer, qq) end
		else
			local cas = pg and pg:FindFirstChild("casual")
			local okBtn = cas and cas:FindFirstChild("BotDifficultySelect") and cas.BotDifficultySelect:FindFirstChild("Ok")
			if okBtn and okBtn:IsA("GuiButton") and isGuiActuallyVisible(okBtn) then
				if type(fireSignalFn) == "function" then pcall(fireSignalFn, okBtn.Activated) end
			else
				local solo = CK.connections and CK.connections:FindFirstChild("StartSoloGame")
				if solo and solo:IsA("RemoteEvent") then pcall(solo.FireServer, solo) end
				clickUiButton(pg and pg:FindFirstChild("casual"), { "Start Match", "Play" })
			end
		end
		return
	end

	if not GameCtx then return end
	if string.sub(target, 1, 4) == "bot:" then
		local lvl = string.sub(target, 5)
		local botInfo = CdBot and CdBot.LEVELS and CdBot.LEVELS[lvl]
		if botInfo and botInfo.vip and not (GameCtx.profile and GameCtx.profile.vip) then
			lvl = "pip"
		end
		CdAction:FireServer("playBot", { level = lvl, tc = "blitz", color = 0 })
	else
		if getCurrentMode() == "game" then
			CdAction:FireServer("lobby")
			pcall(GameCtx.setMode, "home", "play")
			task.wait(0.45)
		end
		queueSinceAt = os.clock()
		CdAction:FireServer("queue", { tc = target })
	end
end

local function stepAutoMatchWithTarget(target: string)
	scanControllers(false)
	if IS_ROCHESS then
		local s = App and App.session
		local isBot = string.sub(target, 1, 4) == "bot:"
		if App and App.searching then
			updatePara(QuestStatusPara, "Searching (" .. target .. ")...")
			task.wait(1.0)
		elseif not s or s.kind == "idle" or s.over then
			if s and s.over then
				claimRoChessTasks()
				refreshGoalsUI()
				task.wait(CFG.MatchDelay)
			end
			if alive and (CFG.AutoMatchRunning or CFG.AutoQuestRunning) then
				updatePara(QuestStatusPara, "Starting: " .. target)
				startMatchTarget(target)
				task.wait(isBot and 1.0 or 2.0)
			end
		else
			updatePara(QuestStatusPara, "Playing: " .. target)
		end
		return
	end

	if IS_CHESSBLOX then
		local tbl = getCbActiveTable()
		local d = tbl and tbl.data
		if type(d) == "table" and d.status == "playing" then
			updatePara(QuestStatusPara, "Playing: " .. tostring(d.mode or target))
		else
			if d and d.status and d.status ~= "playing" then
				claimCbDaily()
				refreshGoalsUI()
				task.wait(CFG.MatchDelay)
			end
			if alive and (CFG.AutoMatchRunning or CFG.AutoQuestRunning) then
				updatePara(QuestStatusPara, "Starting: " .. target)
				startMatchTarget(target)
				task.wait(1.6)
			end
		end
		return
	end

	if IS_CHESS_COOKIE then
		local cm = CK.getMatch()
		if cm then
			updatePara(QuestStatusPara, "Playing: " .. tostring(cm.mode or target))
		else
			refreshGoalsUI()
			task.wait(CFG.MatchDelay)
			if alive and (CFG.AutoMatchRunning or CFG.AutoQuestRunning) then
				updatePara(QuestStatusPara, "Starting: " .. target)
				startMatchTarget(target)
				task.wait(1.8)
			end
		end
		return
	end

	local mode = getCurrentMode()
	if mode == "puzzle" or mode == "lesson" or mode == "practice" then
		ensureCdHomeForSwitch()
		mode = getCurrentMode()
	end

	if mode == "home" then
		queueSinceAt = 0
		if string.sub(target, 1, 4) ~= "bot:" then
			local banned, banSec = isCdQueueBanned()
			if banned then
				updatePara(QuestStatusPara, string.format("Queue timeout (%ds)...", banSec))
				task.wait(1.5)
				return
			end
		end
		updatePara(QuestStatusPara, "Starting: " .. target)
		startMatchTarget(target)
		task.wait(string.sub(target, 1, 4) == "bot:" and 1.2 or 2.2)
	elseif mode == "queue" then
		if queueSinceAt == 0 then queueSinceAt = os.clock() end
		local elapsed = math.floor(os.clock() - queueSinceAt)
		updatePara(QuestStatusPara, string.format("Searching %s (%ds)...", target, elapsed))
		task.wait(1.0)
	elseif mode == "game" then
		queueSinceAt = 0
		local curGame = GameViewInst and type(GameViewInst.current) == "function" and GameViewInst.current() or nil
		if curGame and (curGame.over or curGame.past or curGame.you == 0) then
			refreshGoalsUI()
			task.wait(CFG.MatchDelay)
			if alive and (CFG.AutoMatchRunning or CFG.AutoQuestRunning) then
				updatePara(QuestStatusPara, "Next match: " .. target)
				startMatchTarget(target)
				task.wait(string.sub(target, 1, 4) == "bot:" and 1.2 or 2.2)
			end
		else
			updatePara(QuestStatusPara, "Playing: " .. target)
		end
	end
end

local function stopAllAutomation()
	CFG.AutoQuestRunning = false
	CFG.QuickFarmRunning = false
	CFG.AutoPuzzleRunning = false
	CFG.AutoMatchRunning = false
	CFG.AutoLessonRunning = false
	if AutoQuestToggleCtrl and type(AutoQuestToggleCtrl.Set) == "function" then
		local cur = AutoQuestToggleCtrl.Get and AutoQuestToggleCtrl:Get()
		if cur then elevateIdentity(); pcall(AutoQuestToggleCtrl.Set, AutoQuestToggleCtrl, false) end
	end
	if QuickFarmToggleCtrl and type(QuickFarmToggleCtrl.Set) == "function" then
		local cur = QuickFarmToggleCtrl.Get and QuickFarmToggleCtrl:Get()
		if cur then elevateIdentity(); pcall(QuickFarmToggleCtrl.Set, QuickFarmToggleCtrl, false) end
	end
end

local function resolveQuestModeTarget(): string
	if IS_CHESSBLOX then
		if CFG.QuestMatchMode == "Ranked (Blitz)" or CFG.QuestMatchMode == "Ranked (Bullet)" or CFG.QuestMatchMode == "Ranked Match" then
			return "cb:ranked"
		end
		return "cb:bot"
	end
	if IS_CHESS_COOKIE then
		if CFG.QuestMatchMode == "Ranked (Blitz)" or CFG.QuestMatchMode == "Ranked (Bullet)" or CFG.QuestMatchMode == "Ranked Match" then
			return "ck:ranked"
		end
		return "ck:bot"
	end
	if CFG.QuestMatchMode == "Ranked (Blitz)" then
		return IS_ROCHESS and "3+0" or "blitz"
	elseif CFG.QuestMatchMode == "Ranked (Bullet)" then
		return IS_ROCHESS and "1+0" or "bullet"
	end
	return IS_ROCHESS and "bot:pebble" or "bot:pip"
end

local function startSmartAutoQuest()
	if CFG.AutoQuestRunning then return end
	CFG.QuickFarmRunning = false
	CFG.AutoPuzzleRunning = false
	CFG.AutoMatchRunning = false
	if QuickFarmToggleCtrl and QuickFarmToggleCtrl.Get and QuickFarmToggleCtrl:Get() then
		pcall(QuickFarmToggleCtrl.Set, QuickFarmToggleCtrl, false)
	end

	CFG.AutoQuestRunning = true
	ensureAutoPlay(true)

	task.spawn(function()
		elevateIdentity()
		scanControllers(true)
		refreshGoalsUI()

		if IS_ROCHESS then
			claimRoChessTasks()
			local function roHasPending(): boolean
				local t = App and (App.tasks or (App.profile and App.profile.tasks))
				if type(t) ~= "table" then return false end
				local pMap, cMap, gMap = t.p or {}, t.c or {}, t.g or {}
				for _, def in ipairs(RoConfig.DAILY_TASKS or {}) do
					local goal = tonumber(gMap[def.id]) or def.goal or 1
					if (tonumber(pMap[def.id]) or 0) < goal or not cMap[def.id] then return true end
				end
				return false
			end

			local target = resolveQuestModeTarget()
			while alive and CFG.AutoQuestRunning do
				claimRoChessTasks()
				refreshGoalsUI()
				if not roHasPending() then
					updatePara(QuestStatusPara, "All daily tasks done & claimed!")
					safeNotify({ Title = "Auto Quest", Content = "Daily tasks completed!", Duration = 3, Type = "Success" })
					break
				end
				stepAutoMatchWithTarget(target)
				task.wait(0.8)
			end
		elseif IS_CHESSBLOX or IS_CHESS_COOKIE then
			if IS_CHESSBLOX then claimCbDaily() end
			local target = resolveQuestModeTarget()
			while alive and CFG.AutoQuestRunning do
				if IS_CHESSBLOX then claimCbDaily() end
				refreshGoalsUI()
				stepAutoMatchWithTarget(target)
				task.wait(0.8)
			end
		else
			if getCurrentMode() == "game" and GameViewInst and type(GameViewInst.current) == "function" then
				local curG = GameViewInst.current()
				while alive and CFG.AutoQuestRunning and getCurrentMode() == "game" and curG and not curG.over and not curG.past and curG.you ~= 0 do
					updatePara(QuestStatusPara, "Finishing active match...")
					task.wait(0.8)
					curG = GameViewInst.current()
				end
				if alive and CFG.AutoQuestRunning and curG and curG.over then
					refreshGoalsUI()
					ensureCdHomeForSwitch()
				end
			end

			if alive and CFG.AutoQuestRunning and getCdGoalRemaining("lesson1") > 0 then
				ensureCdHomeForSwitch()
				runAutoLessonOnce()
				task.wait(0.7)
			end
			if alive and CFG.AutoQuestRunning and getCdGoalRemaining("daily1") > 0 then
				ensureCdHomeForSwitch()
				runAutoPuzzle("daily", 1, "daily1")
				while alive and CFG.AutoQuestRunning and CFG.AutoPuzzleRunning do task.wait(0.4) end
				task.wait(0.7)
			end
			local remPuz = getCdGoalRemaining("puzzles5")
			if alive and CFG.AutoQuestRunning and remPuz > 0 then
				ensureCdHomeForSwitch()
				runAutoPuzzle("rated", remPuz, "puzzles5")
				while alive and CFG.AutoQuestRunning and CFG.AutoPuzzleRunning do task.wait(0.4) end
				task.wait(0.7)
			end
			if alive and CFG.AutoQuestRunning and getCdGoalRemaining("rush5") > 0 then
				ensureCdHomeForSwitch()
				local meta = CdProgression.goal("rush5")
				runAutoPuzzle("rush", meta and meta.target or 5, "rush5")
				while alive and CFG.AutoQuestRunning and CFG.AutoPuzzleRunning do task.wait(0.4) end
				task.wait(0.7)
			end

			while alive and CFG.AutoQuestRunning do
				refreshGoalsUI()
				local needBlitz = getCdGoalRemaining("blitz2") > 0
				local needOnline = getCdGoalRemaining("online1") > 0
				local needBotOrMatch = getCdGoalRemaining("play3") > 0 or getCdGoalRemaining("win1") > 0 or getCdGoalRemaining("mate1") > 0
				if not (needBlitz or needOnline or needBotOrMatch) then
					updatePara(QuestStatusPara, "All daily goals completed!")
					safeNotify({ Title = "Auto Quest", Content = "Daily goals completed!", Duration = 3, Type = "Success" })
					break
				end

				local target: string
				if needBlitz then
					target = "blitz"
				elseif needOnline then
					target = (CFG.QuestMatchMode == "Ranked (Bullet)") and "bullet" or "blitz"
				else
					target = resolveQuestModeTarget()
				end

				if string.sub(target, 1, 4) ~= "bot:" and needBotOrMatch then
					local banned = isCdQueueBanned()
					if banned then
						target = "bot:pip"
					end
				end

				stepAutoMatchWithTarget(target)
				task.wait(0.8)
			end
		end

		CFG.AutoQuestRunning = false
		refreshGoalsUI()
		if AutoQuestToggleCtrl and AutoQuestToggleCtrl.Get and AutoQuestToggleCtrl:Get() then
			elevateIdentity()
			pcall(AutoQuestToggleCtrl.Set, AutoQuestToggleCtrl, false)
		end
	end)
end

local FARM_TARGET_MAP: { [string]: { kind: string, value: string } } = {
	["Ranked 3+0 (Blitz)"] = { kind = "match", value = "3+0" },
	["Ranked 1+0 (Bullet)"] = { kind = "match", value = "1+0" },
	["Ranked 10+0 (Rapid)"] = { kind = "match", value = "10+0" },
	["Bot: Pebble (250)"] = { kind = "match", value = "bot:pebble" },
	["Bot: Milo (400)"] = { kind = "match", value = "bot:milo" },
	["Bot: Clara (600)"] = { kind = "match", value = "bot:clara" },
	["Ranked Blitz"] = { kind = "match", value = "blitz" },
	["Ranked Bullet"] = { kind = "match", value = "bullet" },
	["Ranked Rapid"] = { kind = "match", value = "rapid" },
	["Bot: Pip (200)"] = { kind = "match", value = "bot:pip" },
	["Bot: Clover (500)"] = { kind = "match", value = "bot:clover" },
	["Bot: Bramble (800)"] = { kind = "match", value = "bot:bramble" },
	["Bot: Maple (1100)"] = { kind = "match", value = "bot:maple" },
	["Bot: Flint (1400)"] = { kind = "match", value = "bot:flint" },
	["Bot: Sable (1700)"] = { kind = "match", value = "bot:sable" },
	["Bot: Onyx (2000)"] = { kind = "match", value = "bot:onyx" },
	["Bot: Vesper (2300)"] = { kind = "match", value = "bot:vesper" },
	["Bot Match (Auto)"] = { kind = "match", value = "cb:bot" },
	["Ranked Match"] = { kind = "match", value = "cb:ranked" },
	["Bot Match (Solaris)"] = { kind = "match", value = "ck:bot" },
	["Quick Queue (Ranked)"] = { kind = "match", value = "ck:ranked" },
	["Puzzles (Rated)"] = { kind = "puzzle", value = "rated" },
	["Puzzle Rush"] = { kind = "puzzle", value = "rush" },
}

local function startQuickFarm()
	if CFG.QuickFarmRunning then return end
	CFG.AutoQuestRunning = false
	CFG.AutoPuzzleRunning = false
	CFG.AutoMatchRunning = false
	if AutoQuestToggleCtrl and AutoQuestToggleCtrl.Get and AutoQuestToggleCtrl:Get() then
		pcall(AutoQuestToggleCtrl.Set, AutoQuestToggleCtrl, false)
	end

	CFG.QuickFarmRunning = true
	local spec = FARM_TARGET_MAP[CFG.QuickFarmTarget]
	if not spec then
		CFG.QuickFarmRunning = false
		return
	end

	if spec.kind == "puzzle" then
		runAutoPuzzle(spec.value, 0, nil)
		task.spawn(function()
			while alive and CFG.QuickFarmRunning and CFG.AutoPuzzleRunning do task.wait(0.3) end
			CFG.QuickFarmRunning = false
			updatePara(QuestStatusPara, "Farm stopped.")
		end)
	else
		CFG.AutoMatchRunning = true
		ensureAutoPlay(true)
		task.spawn(function()
			elevateIdentity()
			while alive and CFG.QuickFarmRunning do
				stepAutoMatchWithTarget(spec.value)
				task.wait(0.8)
			end
			CFG.AutoMatchRunning = false
			updatePara(QuestStatusPara, "Farm stopped.")
		end)
	end
end

return stopAllAutomation, startSmartAutoQuest, startQuickFarm
end)()

-- Fin de ChessBlox GOAT: motor local + lector + flechas. Sin modulo de skins.
