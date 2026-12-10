--[[
	💅 SALÃO DE UNHAS — Tela de pintar unhas (versão 1.2, ligada ao salão)
	(Na Parte 2 esta tela vai ganhar tudo da prévia: cutícula, lixa, cabine...)

	ONDE COLOCAR ESTE SCRIPT:
	  Explorer > StarterPlayer > StarterPlayerScripts > (+) LocalScript
	  Apague o que vier escrito e cole este código inteiro.

	PRECISA DO SCRIPT "SalaoServidor" no ServerScriptService.
	A tela abre quando você aperta [E] "Fazer as unhas" perto de uma cliente sentada na mesa.

	COMO JOGAR:
	  - A cliente pede uma cor (e às vezes um adesivo e glitter).
	  - Escolha o esmalte e arraste o pincel em cima das unhas.
	  - Se pintar fora da unha, a pele fica suja: limpe com o algodão!
	  - Termine com top coat (brilho) e aperte "PRONTO!" para ver a nota.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")

local jogador = Players.LocalPlayer
local playerGui = jogador:WaitForChild("PlayerGui")

-- Se der algum erro nesta tela, avisa o servidor (ele mostra a mensagem no meio do jogo)
local remotosSalao = game:GetService("ReplicatedStorage"):WaitForChild("SalaoRemotos")
local erroAvisado = false
pcall(function()
	game:GetService("ScriptContext").Error:Connect(function(mensagem, rastro, origem)
		if origem == script and not erroAvisado then
			erroAvisado = true
			remotosSalao:WaitForChild("ErroTela"):FireServer(mensagem .. "\n" .. string.sub(rastro or "", 1, 200))
		end
	end)
end)

---------------------------------------------------------------------
-- ⚙️ CONFIGURAÇÕES — pode mudar à vontade!
---------------------------------------------------------------------

-- Cores de esmalte (nome e cor em RGB: vermelho, verde, azul de 0 a 255)
local ESMALTES = {
	{ nome = "Rosa", cor = Color3.fromRGB(255, 105, 180) },
	{ nome = "Vermelho", cor = Color3.fromRGB(220, 30, 60) },
	{ nome = "Roxo", cor = Color3.fromRGB(150, 70, 220) },
	{ nome = "Azul", cor = Color3.fromRGB(60, 140, 255) },
	{ nome = "Verde-água", cor = Color3.fromRGB(60, 210, 180) },
	{ nome = "Amarelo", cor = Color3.fromRGB(255, 215, 60) },
	{ nome = "Laranja", cor = Color3.fromRGB(255, 140, 50) },
	{ nome = "Lilás", cor = Color3.fromRGB(200, 160, 255) },
	{ nome = "Preto", cor = Color3.fromRGB(30, 30, 35) },
	{ nome = "Branco", cor = Color3.fromRGB(250, 250, 250) },
	{ nome = "Nude", cor = Color3.fromRGB(215, 165, 145) },
	{ nome = "Dourado", cor = Color3.fromRGB(212, 175, 55) },
}

-- Adesivos (emojis)
local ADESIVOS = { "⭐", "💖", "🌸", "✨", "🦋", "🍓" }

-- Nomes das clientes
local CLIENTES = { "Ana", "Bia", "Luna", "Sofia", "Mel", "Clara", "Duda", "Lara", "Nina", "Maya" }

-- Tamanhos do pincel (em relação à largura da unha)
local TAMANHOS_PINCEL = {
	{ nome = "P", raio = 0.12 },
	{ nome = "M", raio = 0.22 },
	{ nome = "G", raio = 0.34 },
}

local COR_PELE = Color3.fromRGB(245, 200, 170)
local COR_PELE_SOMBRA = Color3.fromRGB(220, 170, 140)
local COR_UNHA = Color3.fromRGB(252, 222, 215)
local COR_PAINEL = Color3.fromRGB(255, 255, 255)
local COR_DESTAQUE = Color3.fromRGB(255, 90, 160)
local COR_TEXTO = Color3.fromRGB(100, 40, 85)
local FONTE = Enum.Font.FredokaOne

-- Quantos "quadradinhos" cada unha tem (mais = unha mais lisinha)
local COLUNAS, LINHAS = 16, 21
local MAX_BORROES = 150
local MAX_GLITTER_POR_UNHA = 70
local MAX_ADESIVOS_POR_UNHA = 3

---------------------------------------------------------------------
-- Funções de ajuda
---------------------------------------------------------------------

-- Cria um objeto de interface com as propriedades dadas
local function criar(classe, props)
	local obj = Instance.new(classe)
	local pai = props.Parent
	props.Parent = nil
	for chave, valor in pairs(props) do
		obj[chave] = valor
	end
	obj.Parent = pai
	return obj
end

local function arredondar(obj, raio)
	return criar("UICorner", { CornerRadius = raio or UDim.new(0, 12), Parent = obj })
end

local function contorno(obj, cor, espessura)
	return criar("UIStroke", {
		Color = cor,
		Thickness = espessura or 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = obj,
	})
end

local function texto(props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or FONTE
	props.TextScaled = true
	props.TextColor3 = props.TextColor3 or COR_TEXTO
	return criar("TextLabel", props)
end

local function botao(props)
	props.Font = props.Font or FONTE
	props.TextScaled = true
	props.TextColor3 = props.TextColor3 or COR_TEXTO
	props.BackgroundColor3 = props.BackgroundColor3 or Color3.fromRGB(255, 235, 245)
	props.AutoButtonColor = true
	local b = criar("TextButton", props)
	arredondar(b)
	criar("UIPadding", {
		PaddingTop = UDim.new(0.15, 0),
		PaddingBottom = UDim.new(0.15, 0),
		PaddingLeft = UDim.new(0.05, 0),
		PaddingRight = UDim.new(0.05, 0),
		Parent = b,
	})
	return b
end

-- O ponto p está dentro do retângulo deste objeto?
local function pontoDentro(p, objeto)
	local ap, as = objeto.AbsolutePosition, objeto.AbsoluteSize
	return p.X >= ap.X and p.X <= ap.X + as.X and p.Y >= ap.Y and p.Y <= ap.Y + as.Y
end

-- Formato da unha: u vai de 0 a 1 (esquerda→direita), v de 0 a 1 (ponta→cutícula)
local function dentroDaUnha(u, v)
	if u < 0 or u > 1 or v < 0 or v > 1 then
		return false
	end
	local dx = (u - 0.5) / 0.5
	if v < 0.4 then -- ponta arredondada
		local dy = (v - 0.4) / 0.4
		return dx * dx + dy * dy <= 1
	end
	if v > 0.86 then -- curvinha da cutícula
		local dy = (v - 0.86) / 0.14
		return dx * dx + dy * dy <= 1
	end
	return true
end

-- Posição do mouse/dedo na tela
local function posicaoDe(input)
	local inset = GuiService:GetGuiInset()
	return Vector2.new(input.Position.X, input.Position.Y) + inset
end

---------------------------------------------------------------------
-- Estado do jogo
---------------------------------------------------------------------
local ferramenta = "pincel"
local corAtual = 1
local adesivoAtual = 1
local tamanhoAtual = 2
local ultimasEstrelas = 1
local pedido = nil
local bloqueado = true -- true quando a tela está fechada ou mostrando o resultado

local unhas = {} -- lista das 5 unhas
local partesPele = {} -- dedos e palma (para saber onde dá borrão)
local borroes = {}

---------------------------------------------------------------------
-- Tela principal
---------------------------------------------------------------------
local tela = criar("ScreenGui", {
	Name = "SalaoDeUnhas",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 10,
	Enabled = false, -- só aparece quando você vai atender uma cliente
	Parent = playerGui,
})

local fundo = criar("Frame", {
	Name = "Fundo",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(1, 1, 1),
	BorderSizePixel = 0,
	Parent = tela,
})
criar("UIGradient", {
	Color = ColorSequence.new(Color3.fromRGB(255, 240, 248), Color3.fromRGB(255, 200, 228)),
	Rotation = 90,
	Parent = fundo,
})

-- 💬 Barra do pedido da cliente --------------------------------------
local barraPedido = criar("Frame", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.02),
	Size = UDim2.fromScale(0.52, 0.1),
	BackgroundColor3 = COR_PAINEL,
	Parent = fundo,
})
arredondar(barraPedido, UDim.new(0, 16))
contorno(barraPedido, COR_DESTAQUE, 3)

local textoPedido = texto({
	Position = UDim2.fromScale(0.03, 0.12),
	Size = UDim2.fromScale(0.8, 0.76),
	TextXAlignment = Enum.TextXAlignment.Left,
	RichText = true,
	Text = "",
	Parent = barraPedido,
})

local amostraPedido = criar("Frame", {
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.fromScale(0.97, 0.5),
	Size = UDim2.fromScale(0.2, 0.7),
	Parent = barraPedido,
})
criar("UIAspectRatioConstraint", { AspectRatio = 1, Parent = amostraPedido })
arredondar(amostraPedido, UDim.new(1, 0))
contorno(amostraPedido, COR_TEXTO, 2)

local textoDica = texto({
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.125),
	Size = UDim2.fromScale(0.5, 0.04),
	TextColor3 = Color3.fromRGB(150, 80, 130),
	Font = Enum.Font.GothamMedium,
	Text = "",
	Parent = fundo,
})

-- 🪙 Moedas ------------------------------------------------------------
local textoMoedas = texto({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(0.98, 0.03),
	Size = UDim2.fromScale(0.16, 0.07),
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = "🪙 0",
	Parent = fundo,
})

---------------------------------------------------------------------
-- 🎨 Painel da esquerda: esmaltes e adesivos
---------------------------------------------------------------------
local painelEsq = criar("Frame", {
	Position = UDim2.fromScale(0.02, 0.17),
	Size = UDim2.fromScale(0.2, 0.7),
	BackgroundColor3 = COR_PAINEL,
	Parent = fundo,
})
arredondar(painelEsq, UDim.new(0, 18))
contorno(painelEsq, Color3.fromRGB(255, 180, 215), 2)

texto({ Position = UDim2.fromScale(0.05, 0.02), Size = UDim2.fromScale(0.9, 0.07), Text = "💅 Esmaltes", Parent = painelEsq })

local gradeEsmaltes = criar("Frame", {
	Position = UDim2.fromScale(0.06, 0.1),
	Size = UDim2.fromScale(0.88, 0.52),
	BackgroundTransparency = 1,
	Parent = painelEsq,
})
local layoutEsmaltes = criar("UIGridLayout", {
	CellSize = UDim2.fromScale(0.3, 0.22),
	CellPadding = UDim2.fromScale(0.04, 0.03),
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = gradeEsmaltes,
})
criar("UIAspectRatioConstraint", { AspectRatio = 1, Parent = layoutEsmaltes })

texto({ Position = UDim2.fromScale(0.05, 0.64), Size = UDim2.fromScale(0.9, 0.07), Text = "⭐ Adesivos", Parent = painelEsq })

local gradeAdesivos = criar("Frame", {
	Position = UDim2.fromScale(0.06, 0.73),
	Size = UDim2.fromScale(0.88, 0.25),
	BackgroundTransparency = 1,
	Parent = painelEsq,
})
local layoutAdesivos = criar("UIGridLayout", {
	CellSize = UDim2.fromScale(0.3, 0.45),
	CellPadding = UDim2.fromScale(0.04, 0.06),
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = gradeAdesivos,
})
criar("UIAspectRatioConstraint", { AspectRatio = 1, Parent = layoutAdesivos })

---------------------------------------------------------------------
-- 🧰 Painel da direita: ferramentas e tamanho do pincel
---------------------------------------------------------------------
local painelDir = criar("Frame", {
	Position = UDim2.fromScale(0.78, 0.17),
	Size = UDim2.fromScale(0.2, 0.7),
	BackgroundColor3 = COR_PAINEL,
	Parent = fundo,
})
arredondar(painelDir, UDim.new(0, 18))
contorno(painelDir, Color3.fromRGB(255, 180, 215), 2)

texto({ Position = UDim2.fromScale(0.05, 0.02), Size = UDim2.fromScale(0.9, 0.07), Text = "🧰 Ferramentas", Parent = painelDir })

local listaFerramentas = criar("Frame", {
	Position = UDim2.fromScale(0.07, 0.11),
	Size = UDim2.fromScale(0.86, 0.64),
	BackgroundTransparency = 1,
	Parent = painelDir,
})
criar("UIListLayout", {
	Padding = UDim.new(0.025, 0),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = listaFerramentas,
})

local FERRAMENTAS = {
	{ id = "pincel", texto = "🖌️ Pincel", dica = "Segure e arraste para pintar. Cuidado para não sujar a pele!" },
	{ id = "glitter", texto = "✨ Glitter", dica = "Arraste por cima da unha para jogar glitter." },
	{ id = "adesivo", texto = "⭐ Adesivo", dica = "Escolha um adesivo e clique na unha para colar." },
	{ id = "topcoat", texto = "💎 Top coat", dica = "Clique em cada unha para dar o brilho final." },
	{ id = "algodao", texto = "☁️ Algodão", dica = "Arraste sobre a pele para limpar os borrões." },
	{ id = "acetona", texto = "🧴 Acetona", dica = "Arraste sobre a unha para tirar o esmalte." },
}

texto({ Position = UDim2.fromScale(0.05, 0.77), Size = UDim2.fromScale(0.9, 0.07), Text = "Tamanho", Parent = painelDir })

local linhaTamanhos = criar("Frame", {
	Position = UDim2.fromScale(0.07, 0.86),
	Size = UDim2.fromScale(0.86, 0.1),
	BackgroundTransparency = 1,
	Parent = painelDir,
})
criar("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	Padding = UDim.new(0.05, 0),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = linhaTamanhos,
})

---------------------------------------------------------------------
-- ✋ A mão
---------------------------------------------------------------------
local mao = criar("Frame", {
	Name = "Mao",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.53),
	Size = UDim2.fromScale(0.52, 0.68),
	BackgroundTransparency = 1,
	Active = true,
	Parent = fundo,
})
criar("UIAspectRatioConstraint", { AspectRatio = 0.95, Parent = mao })

-- Dedos: posição x, onde começa (topo), largura e onde termina (base)
local DEDOS = {
	{ nome = "Mindinho", x = 0.10, topo = 0.24, largura = 0.14, base = 0.72, z = 1 },
	{ nome = "Anelar", x = 0.255, topo = 0.09, largura = 0.155, base = 0.72, z = 1 },
	{ nome = "Medio", x = 0.425, topo = 0.02, largura = 0.16, base = 0.72, z = 1 },
	{ nome = "Indicador", x = 0.60, topo = 0.08, largura = 0.155, base = 0.72, z = 1 },
	{ nome = "Polegar", x = 0.79, topo = 0.40, largura = 0.17, base = 0.86, z = 3 },
}

local palma = criar("Frame", {
	Name = "Palma",
	Position = UDim2.fromScale(0.08, 0.5),
	Size = UDim2.fromScale(0.74, 0.48),
	BackgroundColor3 = COR_PELE,
	BorderSizePixel = 0,
	ZIndex = 2,
	Parent = mao,
})
arredondar(palma, UDim.new(0.25, 0))
table.insert(partesPele, palma)

for _, info in ipairs(DEDOS) do
	local dedo = criar("Frame", {
		Name = info.nome,
		Position = UDim2.fromScale(info.x, info.topo),
		Size = UDim2.fromScale(info.largura, info.base - info.topo),
		BackgroundColor3 = COR_PELE,
		BorderSizePixel = 0,
		ZIndex = info.z,
		Parent = mao,
	})
	arredondar(dedo, UDim.new(0.5, 0))
	contorno(dedo, COR_PELE_SOMBRA, 2)
	table.insert(partesPele, dedo)

	local unhaFrame = criar("Frame", {
		Name = "Unha",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.035),
		Size = UDim2.fromScale(0.76, 0.6),
		BackgroundTransparency = 1,
		Parent = dedo,
	})
	criar("UIAspectRatioConstraint", { AspectRatio = 0.75, Parent = unhaFrame })

	local unha = { frame = unhaFrame, celulas = {}, glitter = {}, adesivos = {}, topcoat = false }

	-- A unha é feita de vários quadradinhos que mudam de cor quando pintados
	for linha = 1, LINHAS do
		for coluna = 1, COLUNAS do
			local u = (coluna - 0.5) / COLUNAS
			local v = (linha - 0.5) / LINHAS
			if dentroDaUnha(u, v) then
				local quadradinho = criar("Frame", {
					Position = UDim2.fromScale((coluna - 1) / COLUNAS, (linha - 1) / LINHAS),
					Size = UDim2.fromScale(1 / COLUNAS + 0.004, 1 / LINHAS + 0.004),
					BackgroundColor3 = COR_UNHA,
					BorderSizePixel = 0,
					ZIndex = 1,
					Parent = unhaFrame,
				})
				table.insert(unha.celulas, { frame = quadradinho, u = u, v = v, cor = nil })
			end
		end
	end

	-- Brilho do top coat (fica invisível até usar o top coat)
	unha.brilho = criar("Frame", {
		Position = UDim2.fromScale(0.2, 0.14),
		Size = UDim2.fromScale(0.13, 0.55),
		Rotation = 6,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = unhaFrame,
	})
	arredondar(unha.brilho, UDim.new(1, 0))

	table.insert(unhas, unha)
end

-- Camada onde aparecem os borrões de esmalte na pele
local camadaBorroes = criar("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ZIndex = 10,
	Parent = mao,
})

---------------------------------------------------------------------
-- 🖱️ Cursor (o pincel que segue o mouse)
---------------------------------------------------------------------
local cursor = criar("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	BackgroundTransparency = 0.3,
	Visible = false,
	ZIndex = 50,
	Parent = tela,
})
arredondar(cursor, UDim.new(1, 0))
local contornoCursor = contorno(cursor, Color3.new(1, 1, 1), 2)
local textoCursor = texto({ Size = UDim2.fromScale(1, 1), Text = "", ZIndex = 51, Parent = cursor })

---------------------------------------------------------------------
-- Funções de pintura
---------------------------------------------------------------------
local function raioPincel()
	-- usa a unha do dedo do meio como referência de tamanho
	return TAMANHOS_PINCEL[tamanhoAtual].raio * unhas[3].frame.AbsoluteSize.X
end

-- Procura a unha que está embaixo do ponto p
local function acharUnha(p)
	for _, unha in ipairs(unhas) do
		if pontoDentro(p, unha.frame) then
			local ap, as = unha.frame.AbsolutePosition, unha.frame.AbsoluteSize
			local u = (p.X - ap.X) / as.X
			local v = (p.Y - ap.Y) / as.Y
			return unha, u, v, dentroDaUnha(u, v)
		end
	end
	return nil
end

local function sobrePele(p)
	for _, parte in ipairs(partesPele) do
		if pontoDentro(p, parte) then
			return true
		end
	end
	return false
end

-- Pinta (ou apaga, se indiceCor for nil) os quadradinhos perto do ponto p
local function pintarCelulas(unha, p, raio, indiceCor)
	local ap, as = unha.frame.AbsolutePosition, unha.frame.AbsoluteSize
	local raio2 = raio * raio
	for _, cel in ipairs(unha.celulas) do
		local dx = ap.X + cel.u * as.X - p.X
		local dy = ap.Y + cel.v * as.Y - p.Y
		if dx * dx + dy * dy <= raio2 then
			cel.cor = indiceCor
			cel.frame.BackgroundColor3 = indiceCor and ESMALTES[indiceCor].cor or COR_UNHA
		end
	end
end

local CORES_GLITTER = {
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(255, 225, 120),
	Color3.fromRGB(255, 190, 235),
	Color3.fromRGB(200, 230, 255),
}

local function adicionarGlitter(unha, p, raio)
	local ap, as = unha.frame.AbsolutePosition, unha.frame.AbsoluteSize
	for _ = 1, 2 do
		if #unha.glitter >= MAX_GLITTER_POR_UNHA then
			return
		end
		local angulo = math.random() * math.pi * 2
		local distancia = math.random() * raio
		local u = (p.X + math.cos(angulo) * distancia - ap.X) / as.X
		local v = (p.Y + math.sin(angulo) * distancia - ap.Y) / as.Y
		if dentroDaUnha(u, v) then
			local tam = 0.05 + math.random() * 0.05
			local ponto = criar("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(u, v),
				Size = UDim2.fromScale(tam, tam * 0.75),
				Rotation = 45,
				BackgroundColor3 = CORES_GLITTER[math.random(#CORES_GLITTER)],
				BorderSizePixel = 0,
				ZIndex = 2,
				Parent = unha.frame,
			})
			table.insert(unha.glitter, { frame = ponto, u = u, v = v })
		end
	end
end

local function colocarAdesivo(unha, u, v)
	if #unha.adesivos >= MAX_ADESIVOS_POR_UNHA then
		textoDica.Text = "Essa unha já tem adesivos demais! 😅"
		return
	end
	local tamanhoFinal = UDim2.fromScale(0.5, 0.375)
	local adesivo = texto({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(u, v),
		Size = UDim2.fromScale(0, 0),
		Text = ADESIVOS[adesivoAtual],
		ZIndex = 4,
		Parent = unha.frame,
	})
	TweenService:Create(adesivo, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = tamanhoFinal }):Play()
	table.insert(unha.adesivos, { frame = adesivo, u = u, v = v, indice = adesivoAtual })
end

local function aplicarTopCoat(unha)
	if unha.topcoat then
		return
	end
	unha.topcoat = true
	TweenService:Create(unha.brilho, TweenInfo.new(0.4), { BackgroundTransparency = 0.45 }):Play()
end

-- Remove tudo (glitter/adesivos) que estiver perto do ponto p
local function removerPerto(lista, unha, p, raio)
	local ap, as = unha.frame.AbsolutePosition, unha.frame.AbsoluteSize
	for i = #lista, 1, -1 do
		local item = lista[i]
		local centro = Vector2.new(ap.X + item.u * as.X, ap.Y + item.v * as.Y)
		if (centro - p).Magnitude <= raio then
			item.frame:Destroy()
			table.remove(lista, i)
		end
	end
end

local function passarAcetona(unha, p, raio)
	pintarCelulas(unha, p, raio, nil)
	removerPerto(unha.glitter, unha, p, raio)
	removerPerto(unha.adesivos, unha, p, raio)
	if unha.topcoat then
		unha.topcoat = false
		unha.brilho.BackgroundTransparency = 1
	end
end

local ultimoBorrao = nil
local function criarBorrao(p, raio)
	if #borroes >= MAX_BORROES then
		return
	end
	if ultimoBorrao and (p - ultimoBorrao).Magnitude < raio * 0.7 then
		return
	end
	ultimoBorrao = p
	local ap, as = camadaBorroes.AbsolutePosition, camadaBorroes.AbsoluteSize
	local borrao = criar("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale((p.X - ap.X) / as.X, (p.Y - ap.Y) / as.Y),
		Size = UDim2.fromScale(raio * 1.6 / as.X, raio * 1.6 / as.Y),
		BackgroundColor3 = ESMALTES[corAtual].cor,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Parent = camadaBorroes,
	})
	arredondar(borrao, UDim.new(1, 0))
	table.insert(borroes, borrao)
end

local function limparBorroes(p, raio)
	for i = #borroes, 1, -1 do
		local borrao = borroes[i]
		local centro = borrao.AbsolutePosition + borrao.AbsoluteSize / 2
		if (centro - p).Magnitude <= raio * 1.3 then
			table.remove(borroes, i)
			local sumir = TweenService:Create(borrao, TweenInfo.new(0.2), { BackgroundTransparency = 1 })
			sumir.Completed:Connect(function()
				borrao:Destroy()
			end)
			sumir:Play()
		end
	end
end

-- Usa a ferramenta escolhida num ponto
local function aplicarFerramenta(p)
	local raio = raioPincel()
	local unha, _, _, dentro = acharUnha(p)
	if ferramenta == "pincel" then
		if unha and dentro then
			pintarCelulas(unha, p, raio, corAtual)
		elseif sobrePele(p) then
			criarBorrao(p, raio) -- pintou fora da unha!
		end
	elseif ferramenta == "glitter" then
		if unha and dentro then
			adicionarGlitter(unha, p, raio)
		end
	elseif ferramenta == "acetona" then
		if unha then
			passarAcetona(unha, p, raio)
		end
	elseif ferramenta == "algodao" then
		limparBorroes(p, raio)
	end
end

-- Liga dois pontos com vários "carimbos", para o traço não ficar falhado
local function tracar(de, para)
	local passo = math.max(2, raioPincel() * 0.4)
	local n = math.max(1, math.ceil((para - de).Magnitude / passo))
	for i = 1, n do
		aplicarFerramenta(de:Lerp(para, i / n))
	end
end

---------------------------------------------------------------------
-- Botões: esmaltes, adesivos, ferramentas, tamanhos
---------------------------------------------------------------------
local contornosEsmaltes, contornosAdesivos, contornosFerramentas, contornosTamanhos = {}, {}, {}, {}

local function marcar(lista, escolhido)
	-- O escolhido ganha contorno rosa grosso; os outros, um contorno fininho
	for chave, c in pairs(lista) do
		local selecionado = (chave == escolhido)
		c.Color = selecionado and COR_DESTAQUE or Color3.fromRGB(235, 200, 220)
		c.Thickness = selecionado and 4 or 1.5
	end
end

local function selecionarFerramenta(id)
	ferramenta = id
	marcar(contornosFerramentas, id)
	for _, f in ipairs(FERRAMENTAS) do
		if f.id == id then
			textoDica.Text = f.dica
		end
	end
end

for i, esmalte in ipairs(ESMALTES) do
	local b = botao({ Text = "", BackgroundColor3 = esmalte.cor, LayoutOrder = i, Parent = gradeEsmaltes })
	b:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(1, 0)
	contornosEsmaltes[i] = contorno(b, COR_DESTAQUE, 4)
	b.MouseButton1Click:Connect(function()
		corAtual = i
		marcar(contornosEsmaltes, i)
		selecionarFerramenta("pincel")
	end)
end

for i, emoji in ipairs(ADESIVOS) do
	local b = botao({ Text = emoji, LayoutOrder = i, Parent = gradeAdesivos })
	contornosAdesivos[i] = contorno(b, COR_DESTAQUE, 3)
	b.MouseButton1Click:Connect(function()
		adesivoAtual = i
		marcar(contornosAdesivos, i)
		selecionarFerramenta("adesivo")
	end)
end

for i, f in ipairs(FERRAMENTAS) do
	local b = botao({ Text = f.texto, Size = UDim2.fromScale(1, 0.145), LayoutOrder = i, Parent = listaFerramentas })
	contornosFerramentas[f.id] = contorno(b, COR_DESTAQUE, 3)
	b.MouseButton1Click:Connect(function()
		selecionarFerramenta(f.id)
	end)
end

for i, t in ipairs(TAMANHOS_PINCEL) do
	local b = botao({ Text = t.nome, Size = UDim2.fromScale(0.28, 1), LayoutOrder = i, Parent = linhaTamanhos })
	contornosTamanhos[i] = contorno(b, COR_DESTAQUE, 3)
	b.MouseButton1Click:Connect(function()
		tamanhoAtual = i
		marcar(contornosTamanhos, i)
	end)
end

marcar(contornosEsmaltes, corAtual)
marcar(contornosAdesivos, adesivoAtual)
marcar(contornosTamanhos, tamanhoAtual)
selecionarFerramenta("pincel")

---------------------------------------------------------------------
-- Cursor
---------------------------------------------------------------------
local function atualizarCursor(p)
	local mostrar = not bloqueado and p ~= nil and pontoDentro(p, mao)
	cursor.Visible = mostrar
	UserInputService.MouseIconEnabled = not mostrar
	if not mostrar then
		return
	end

	local raio = raioPincel()
	cursor.Position = UDim2.fromOffset(p.X, p.Y)
	textoCursor.Text = ""
	cursor.BackgroundTransparency = 0.3
	contornoCursor.Enabled = true

	if ferramenta == "pincel" then
		cursor.BackgroundColor3 = ESMALTES[corAtual].cor
	elseif ferramenta == "glitter" then
		cursor.BackgroundColor3 = Color3.fromRGB(255, 225, 120)
	elseif ferramenta == "acetona" then
		cursor.BackgroundColor3 = Color3.fromRGB(200, 235, 255)
	elseif ferramenta == "algodao" then
		cursor.BackgroundColor3 = Color3.new(1, 1, 1)
		raio = raio * 1.3
	else -- adesivo e top coat mostram um emoji
		cursor.BackgroundTransparency = 1
		contornoCursor.Enabled = false
		textoCursor.Text = (ferramenta == "adesivo") and ADESIVOS[adesivoAtual] or "💎"
		raio = raio * 1.3
	end
	cursor.Size = UDim2.fromOffset(raio * 2, raio * 2)
end

---------------------------------------------------------------------
-- Mouse e toque
---------------------------------------------------------------------
local pintando = false
local ultimoPonto = nil

local function ehClique(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end

UserInputService.InputBegan:Connect(function(input)
	if bloqueado or not ehClique(input) then
		return
	end
	local p = posicaoDe(input)
	if not pontoDentro(p, mao) then
		return
	end

	if ferramenta == "adesivo" then
		local unha, u, v, dentro = acharUnha(p)
		if unha and dentro then
			colocarAdesivo(unha, u, v)
		end
		return
	elseif ferramenta == "topcoat" then
		local unha = acharUnha(p)
		if unha then
			aplicarTopCoat(unha)
		end
		return
	end

	pintando = true
	ultimoPonto = p
	ultimoBorrao = nil
	aplicarFerramenta(p)
end)

UserInputService.InputChanged:Connect(function(input)
	local tipo = input.UserInputType
	if tipo ~= Enum.UserInputType.MouseMovement and tipo ~= Enum.UserInputType.Touch then
		return
	end
	local p = posicaoDe(input)
	if tipo == Enum.UserInputType.MouseMovement then
		atualizarCursor(p)
	end
	if pintando and not bloqueado then
		tracar(ultimoPonto, p)
		ultimoPonto = p
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if ehClique(input) then
		pintando = false
	end
end)

---------------------------------------------------------------------
-- 💬 Pedidos das clientes
---------------------------------------------------------------------
local function novoPedido(nomeCliente)
	pedido = {
		cliente = nomeCliente or CLIENTES[math.random(#CLIENTES)],
		cor = math.random(#ESMALTES),
		adesivo = (math.random() < 0.7) and math.random(#ADESIVOS) or nil,
		glitter = math.random() < 0.4,
	}

	local esmalte = ESMALTES[pedido.cor]
	local h, s, v = esmalte.cor:ToHSV()
	local corDoTexto = (v > 0.9 and s < 0.15) and "999999" or esmalte.cor:ToHex()

	local frase = string.format('<b>%s</b> quer: unhas <font color="#%s"><b>%s</b></font>', pedido.cliente, corDoTexto, esmalte.nome)
	if pedido.adesivo then
		frase ..= " com " .. ADESIVOS[pedido.adesivo]
	end
	if pedido.glitter then
		frase ..= " + glitter ✨"
	end
	textoPedido.Text = "💬 " .. frase
	amostraPedido.BackgroundColor3 = esmalte.cor
end

---------------------------------------------------------------------
-- 🏆 Tela de resultado
---------------------------------------------------------------------
local escurecer = criar("Frame", {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.45,
	Visible = false,
	ZIndex = 30,
	Parent = tela,
})

local painelResultado = criar("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.42, 0.74),
	BackgroundColor3 = COR_PAINEL,
	Parent = escurecer,
})
arredondar(painelResultado, UDim.new(0, 24))
contorno(painelResultado, COR_DESTAQUE, 4)

local tituloResultado = texto({ Position = UDim2.fromScale(0.05, 0.03), Size = UDim2.fromScale(0.9, 0.09), Text = "", Parent = painelResultado })
local estrelasResultado = texto({ Position = UDim2.fromScale(0.05, 0.13), Size = UDim2.fromScale(0.9, 0.12), Text = "", Parent = painelResultado })
local notaResultado = texto({
	Position = UDim2.fromScale(0.05, 0.26),
	Size = UDim2.fromScale(0.9, 0.06),
	Font = Enum.Font.GothamMedium,
	Text = "",
	Parent = painelResultado,
})

local listaResultado = criar("Frame", {
	Position = UDim2.fromScale(0.08, 0.35),
	Size = UDim2.fromScale(0.84, 0.38),
	BackgroundTransparency = 1,
	Parent = painelResultado,
})
criar("UIListLayout", { Padding = UDim.new(0.025, 0), SortOrder = Enum.SortOrder.LayoutOrder, Parent = listaResultado })
local linhasResultado = {}
for i = 1, 5 do
	linhasResultado[i] = texto({
		Size = UDim2.fromScale(1, 0.18),
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = i,
		Text = "",
		Parent = listaResultado,
	})
end

local moedasResultado = texto({
	Position = UDim2.fromScale(0.05, 0.75),
	Size = UDim2.fromScale(0.9, 0.08),
	TextColor3 = Color3.fromRGB(200, 140, 0),
	Text = "",
	Parent = painelResultado,
})

local botaoProxima = botao({
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.fromScale(0.5, 0.96),
	Size = UDim2.fromScale(0.65, 0.1),
	BackgroundColor3 = COR_DESTAQUE,
	TextColor3 = Color3.new(1, 1, 1),
	Text = "Voltar ao salão ➜",
	Parent = painelResultado,
})

local FRASES = {
	"Não era isso que eu pedi... 😢",
	"Hmm, dava pra caprichar mais 😕",
	"Gostei! 🙂",
	"Ficou lindo! 😊",
	"AMEI!! Ficou perfeito! 😍",
}

local function mostrarResultado()
	-- Conta o que foi feito
	local total, certas = 0, 0
	local temAdesivoPedido = false
	local totalGlitter, unhasComTopcoat = 0, 0
	for _, unha in ipairs(unhas) do
		for _, cel in ipairs(unha.celulas) do
			total += 1
			if cel.cor == pedido.cor then
				certas += 1
			end
		end
		for _, a in ipairs(unha.adesivos) do
			if a.indice == pedido.adesivo then
				temAdesivoPedido = true
			end
		end
		totalGlitter += #unha.glitter
		if unha.topcoat then
			unhasComTopcoat += 1
		end
	end

	-- Pontos (total máximo: 100)
	local cobertura = certas / total
	local ptsCor = math.floor(45 * math.clamp(cobertura / 0.92, 0, 1) + 0.5)
	local ptsCapricho = math.floor(20 * math.max(0, 1 - #borroes / 12) + 0.5)
	local ptsAdesivo = (not pedido.adesivo or temAdesivoPedido) and 15 or 0
	local ptsGlitter = (not pedido.glitter or totalGlitter >= 15) and 10 or 0
	local ptsTopcoat = unhasComTopcoat * 2
	local nota = ptsCor + ptsCapricho + ptsAdesivo + ptsGlitter + ptsTopcoat

	local estrelas = 1
	if nota >= 90 then
		estrelas = 5
	elseif nota >= 75 then
		estrelas = 4
	elseif nota >= 55 then
		estrelas = 3
	elseif nota >= 35 then
		estrelas = 2
	end

	local ganho = estrelas * 10 + (estrelas == 5 and 15 or 0) -- 5 estrelas ganha gorjeta! (o servidor faz a mesma conta)
	ultimasEstrelas = estrelas

	-- Mostra na tela
	tituloResultado.Text = pedido.cliente .. ": " .. FRASES[estrelas]
	estrelasResultado.Text = string.rep("⭐", estrelas)
	notaResultado.Text = "Nota: " .. nota .. " de 100"
	linhasResultado[1].Text = string.format("💅 Cor certa: %d%% da unha  (%d/45)", math.floor(cobertura * 100), ptsCor)
	linhasResultado[2].Text = string.format("🧼 Capricho: %d borrões na pele  (%d/20)", #borroes, ptsCapricho)
	linhasResultado[3].Text = pedido.adesivo
			and string.format("⭐ Adesivo %s: %s  (%d/15)", ADESIVOS[pedido.adesivo], temAdesivoPedido and "sim" or "faltou", ptsAdesivo)
		or "⭐ Adesivo: livre  (15/15)"
	linhasResultado[4].Text = pedido.glitter
			and string.format("✨ Glitter: %s  (%d/10)", ptsGlitter > 0 and "sim" or "faltou", ptsGlitter)
		or "✨ Glitter: livre  (10/10)"
	linhasResultado[5].Text = string.format("💎 Top coat: %d de 5 unhas  (%d/10)", unhasComTopcoat, ptsTopcoat)
	moedasResultado.Text = "+" .. ganho .. " 🪙" .. (estrelas == 5 and "  (com gorjeta!)" or "")

	bloqueado = true
	pintando = false
	atualizarCursor(nil)
	escurecer.Visible = true
	painelResultado.Size = UDim2.fromScale(0.3, 0.5)
	TweenService:Create(painelResultado, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = UDim2.fromScale(0.42, 0.74) }):Play()
end

local function limparTudo()
	for _, unha in ipairs(unhas) do
		for _, cel in ipairs(unha.celulas) do
			cel.cor = nil
			cel.frame.BackgroundColor3 = COR_UNHA
		end
		for _, g in ipairs(unha.glitter) do
			g.frame:Destroy()
		end
		for _, a in ipairs(unha.adesivos) do
			a.frame:Destroy()
		end
		unha.glitter = {}
		unha.adesivos = {}
		unha.topcoat = false
		unha.brilho.BackgroundTransparency = 1
	end
	for _, b in ipairs(borroes) do
		b:Destroy()
	end
	borroes = {}
end

-- Botão PRONTO
local botaoPronto = botao({
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.fromScale(0.5, 0.98),
	Size = UDim2.fromScale(0.2, 0.08),
	BackgroundColor3 = COR_DESTAQUE,
	TextColor3 = Color3.new(1, 1, 1),
	Text = "PRONTO! 💅",
	Parent = fundo,
})
botaoPronto.MouseButton1Click:Connect(function()
	if not bloqueado then
		mostrarResultado()
	end
end)

---------------------------------------------------------------------
-- 🏠 Ligação com o salão
---------------------------------------------------------------------
local remotos = ReplicatedStorage:WaitForChild("SalaoRemotos")
local abrirAtendimento = remotos:WaitForChild("AbrirAtendimento")
local atendimentoFim = remotos:WaitForChild("AtendimentoFim")
local atendimentoCancelado = remotos:WaitForChild("AtendimentoCancelado")

-- Botão para voltar ao salão sem terminar
local botaoVoltar = botao({
	Position = UDim2.fromScale(0.02, 0.03),
	Size = UDim2.fromScale(0.13, 0.07),
	Text = "⬅ Voltar",
	Parent = fundo,
})

-- Moedas: mostra o valor do placar (leaderstats)
task.spawn(function()
	local stats = jogador:WaitForChild("leaderstats", 30)
	local valor = stats and stats:WaitForChild("Moedas", 10)
	if valor then
		textoMoedas.Text = "🪙 " .. valor.Value
		valor.Changed:Connect(function()
			textoMoedas.Text = "🪙 " .. valor.Value
		end)
	end
end)

-- Enquanto a tela está aberta, o boneco não anda nem pula
local function travarMovimento()
	return Enum.ContextActionResult.Sink
end

local function abrirTela(dados)
	limparTudo()
	escurecer.Visible = false
	novoPedido(dados and dados.nome)
	selecionarFerramenta("pincel")
	tela.Enabled = true
	bloqueado = false
	ContextActionService:BindActionAtPriority("TravarMovimento", travarMovimento, false,
		Enum.ContextActionPriority.High.Value, table.unpack(Enum.PlayerActions:GetEnumItems()))
	pcall(function()
		GuiService.TouchControlsEnabled = false
	end)
end

local function fecharTela()
	tela.Enabled = false
	bloqueado = true
	pintando = false
	atualizarCursor(nil)
	ContextActionService:UnbindAction("TravarMovimento")
	pcall(function()
		GuiService.TouchControlsEnabled = true
	end)
	-- levanta da cadeira da manicure
	local humanoid = jogador.Character and jogador.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Sit = false
	end
end

abrirAtendimento.OnClientEvent:Connect(function(dados)
	local ok, erro = pcall(abrirTela, dados)
	if not ok then
		remotos:WaitForChild("ErroTela"):FireServer("Erro ao abrir a tela: " .. tostring(erro))
	end
end)

-- Avisa o servidor que a tela de pintar carregou certinho
remotos:WaitForChild("TelaPronta"):FireServer()

botaoProxima.MouseButton1Click:Connect(function()
	atendimentoFim:FireServer(ultimasEstrelas)
	fecharTela()
end)

botaoVoltar.MouseButton1Click:Connect(function()
	if tela.Enabled and not escurecer.Visible then
		atendimentoCancelado:FireServer()
		fecharTela()
	end
end)
