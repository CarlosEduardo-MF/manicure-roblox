--[[
	💅 SALÃO DE UNHAS — Servidor (Parte 1: salão, clientes e moedas) — versão 1.2

	ONDE COLOCAR ESTE SCRIPT:
	  Explorer > ServerScriptService > (+) Script   (Script normal, NÃO LocalScript)
	  Nome: SalaoServidor. Apague o que vier escrito e cole este código inteiro.

	O QUE ELE FAZ:
	  - Monta o salão inteiro sozinho (piso, paredes, sofá, mesas, recepção).
	  - Faz as clientes chegarem, sentarem no sofá e esperarem.
	  - Mostra os avisos "[E] Levar até a mesa" e "[E] Fazer as unhas".
	  - Dá as moedas quando a manicure termina e guarda as moedas (DataStore).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local Lighting = game:GetService("Lighting")

---------------------------------------------------------------------
-- ⚙️ CONFIGURAÇÕES — pode mudar à vontade!
---------------------------------------------------------------------
local NOMES = { "Ana", "Bia", "Luna", "Sofia", "Mel", "Clara", "Duda", "Lara", "Nina", "Maya", "Júlia", "Lívia", "Alice", "Helena" }
local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end
local CABELOS = { rgb(59, 42, 32), rgb(122, 74, 42), rgb(232, 192, 122), rgb(192, 57, 43), rgb(44, 44, 52), rgb(255, 143, 196), rgb(157, 78, 221), rgb(242, 153, 74) }
local ROUPAS = { rgb(127, 211, 255), rgb(255, 217, 61), rgb(107, 203, 119), rgb(199, 125, 255), rgb(255, 143, 163), rgb(255, 255, 255), rgb(255, 169, 77), rgb(77, 150, 255) }
local CALCAS = { rgb(43, 76, 126), rgb(255, 143, 196), rgb(59, 59, 79), rgb(255, 255, 255), rgb(157, 78, 221), rgb(107, 203, 119) }
local PELES = { rgb(245, 200, 168), rgb(232, 176, 138), rgb(201, 141, 102), rgb(141, 90, 59), rgb(249, 220, 196) }

local PACIENCIA_SOFA = 90 -- segundos que a cliente espera no sofá
local PACIENCIA_MESA = 120 -- segundos que ela espera na mesa
local INTERVALO_MIN, INTERVALO_MAX = 15, 25 -- segundos entre uma cliente e outra

local ROSA = rgb(255, 196, 222)
local ROSA_FORTE = rgb(255, 90, 160)
local ROSA_MEDIO = rgb(255, 143, 196)
local LILAS = rgb(215, 180, 255)
local BRANCO = rgb(255, 255, 255)

-- Animações padrão do Roblox (andar, ficar parada e sentar)
local ANIMACOES = {
	andar = "rbxassetid://507777826",
	parada = "rbxassetid://507766388",
	sentada = "rbxassetid://2506281703",
}

---------------------------------------------------------------------
-- Comunicação com a tela de unhas (no computador de cada jogador)
---------------------------------------------------------------------
local remotos = Instance.new("Folder")
remotos.Name = "SalaoRemotos"
remotos.Parent = ReplicatedStorage
local function criarRemoto(nome)
	local r = Instance.new("RemoteEvent")
	r.Name = nome
	r.Parent = remotos
	return r
end
local abrirAtendimento = criarRemoto("AbrirAtendimento")
local atendimentoFim = criarRemoto("AtendimentoFim")
local atendimentoCancelado = criarRemoto("AtendimentoCancelado")
local telaPronta = criarRemoto("TelaPronta") -- a tela de pintar avisa que carregou
local erroTela = criarRemoto("ErroTela") -- a tela de pintar avisa se deu erro

-- Mensagem grande no meio da tela do jogador (para mostrar problemas sem precisar abrir a Saída)
local function mensagemNaTela(jogador, texto)
	local gui = Instance.new("ScreenGui")
	gui.Name = "AvisoSalao"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100
	local caixa = Instance.new("TextLabel")
	caixa.AnchorPoint = Vector2.new(0.5, 0.5)
	caixa.Position = UDim2.fromScale(0.5, 0.45)
	caixa.Size = UDim2.fromScale(0.6, 0.4)
	caixa.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	caixa.TextColor3 = Color3.fromRGB(100, 40, 85)
	caixa.Font = Enum.Font.GothamMedium
	caixa.TextScaled = true
	caixa.TextWrapped = true
	caixa.Text = texto
	caixa.Parent = gui
	local borda = Instance.new("UIStroke")
	borda.Color = Color3.fromRGB(255, 90, 160)
	borda.Thickness = 4
	borda.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	borda.Parent = caixa
	local canto = Instance.new("UICorner")
	canto.CornerRadius = UDim.new(0, 16)
	canto.Parent = caixa
	local espaco = Instance.new("UIPadding")
	espaco.PaddingLeft = UDim.new(0, 16)
	espaco.PaddingRight = UDim.new(0, 16)
	espaco.Parent = caixa
	gui.Parent = jogador:WaitForChild("PlayerGui")
	task.delay(15, function()
		gui:Destroy()
	end)
end

local telaCarregou = {} -- [jogador] = true quando a tela de pintar dele carregou
local ultimoErroTela = {} -- [jogador] = texto do erro
telaPronta.OnServerEvent:Connect(function(jogador)
	telaCarregou[jogador] = true
	print("[Salão] A tela de pintar de " .. jogador.Name .. " carregou certinho ✅")
end)
erroTela.OnServerEvent:Connect(function(jogador, texto)
	texto = string.sub(tostring(texto), 1, 400)
	ultimoErroTela[jogador] = texto
	warn("[Salão] Erro na tela de pintar de " .. jogador.Name .. ": " .. texto)
	mensagemNaTela(jogador, "⚠️ Deu um erro na tela de pintar:\n\n" .. texto .. "\n\n(Tire um print e mostre para o Claude 📸)")
end)

---------------------------------------------------------------------
-- 🧱 Montando o salão
---------------------------------------------------------------------
local salao = Instance.new("Model")
salao.Name = "Salao"
salao.Parent = workspace

local function bloco(tamanho, posicao, cor, props)
	local p = Instance.new(props and props.Classe or "Part")
	p.Anchored = true
	p.Size = tamanho
	p.Position = posicao
	p.Color = cor
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for chave, valor in pairs(props) do
			if chave ~= "Classe" then
				p[chave] = valor
			end
		end
	end
	if not p.Parent then
		p.Parent = salao
	end
	return p
end

local function placa(parte, face, texto, corTexto)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.Parent = parte
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = corTexto
	t.Text = texto
	t.Parent = gui
	return t
end

-- Piso xadrez rosa (o piso fica com o topo na altura 1)
for i = 0, 7 do
	for j = 0, 5 do
		local cor = (i + j) % 2 == 0 and rgb(255, 230, 241) or rgb(255, 201, 224)
		bloco(Vector3.new(5, 1, 5), Vector3.new(-17.5 + i * 5, 0.5, -12.5 + j * 5), cor)
	end
end

-- Paredes (altura 12) com uma faixa rosa forte
local ALTURA = 12
local function parede(tamanho, posicao)
	bloco(tamanho, posicao, ROSA)
end
parede(Vector3.new(42, ALTURA, 1), Vector3.new(0, 1 + ALTURA / 2, -15.5)) -- fundo
parede(Vector3.new(1, ALTURA, 32), Vector3.new(-20.5, 1 + ALTURA / 2, 0)) -- esquerda
parede(Vector3.new(1, ALTURA, 32), Vector3.new(20.5, 1 + ALTURA / 2, 0)) -- direita
parede(Vector3.new(17, ALTURA, 1), Vector3.new(-11.5, 1 + ALTURA / 2, 15.5)) -- frente (lado esquerdo da porta)
parede(Vector3.new(17, ALTURA, 1), Vector3.new(11.5, 1 + ALTURA / 2, 15.5)) -- frente (lado direito da porta)
parede(Vector3.new(6, 4, 1), Vector3.new(0, 1 + 10, 15.5)) -- em cima da porta
bloco(Vector3.new(40, 0.8, 0.2), Vector3.new(0, 4.5, -14.9), ROSA_MEDIO, { CanCollide = false })
bloco(Vector3.new(0.2, 0.8, 30), Vector3.new(-19.9, 4.5, 0), ROSA_MEDIO, { CanCollide = false })
bloco(Vector3.new(0.2, 0.8, 30), Vector3.new(19.9, 4.5, 0), ROSA_MEDIO, { CanCollide = false })

-- Placa do salão na parede do fundo e na porta
local placaFundo = bloco(Vector3.new(16, 3, 0.2), Vector3.new(0, 9, -14.85), BRANCO, { CanCollide = false })
placa(placaFundo, Enum.NormalId.Back, "Salão de Unhas 💅", ROSA_FORTE)
local placaPorta = bloco(Vector3.new(6, 1.6, 0.2), Vector3.new(0, 11, 16.1), ROSA_FORTE, { CanCollide = false })
placa(placaPorta, Enum.NormalId.Back, "Bem-vinda!", BRANCO)
bloco(Vector3.new(5, 0.2, 3), Vector3.new(0, 1.1, 17.5), ROSA_MEDIO) -- capacho

-- Calçada lá fora
bloco(Vector3.new(60, 1, 14), Vector3.new(0, 0.45, 23), rgb(242, 230, 238))

-- Sofá de espera (encostado na parede da esquerda)
bloco(Vector3.new(4, 2, 12), Vector3.new(-18, 2, 0), rgb(255, 127, 182))
bloco(Vector3.new(1, 4.5, 12), Vector3.new(-19.6, 3.25, 0), ROSA_FORTE)
bloco(Vector3.new(4, 3, 1), Vector3.new(-18, 2.5, -6.5), ROSA_FORTE)
bloco(Vector3.new(4, 3, 1), Vector3.new(-18, 2.5, 6.5), ROSA_FORTE)
local assentosSofa = {}
for i, z in ipairs({ -3.8, 0, 3.8 }) do
	local s = bloco(Vector3.new(3, 0.6, 3.4), Vector3.new(0, 0, 0), rgb(255, 166, 205), {
		Classe = "Seat",
		CFrame = CFrame.new(-17.6, 3.3, z) * CFrame.Angles(0, -math.pi / 2, 0), -- virado para o meio do salão
		CanTouch = false, -- jogadores não sentam sem querer
	})
	assentosSofa[i] = { seat = s, z = z, ocupado = false }
end

-- Mesas de manicure
local POSICOES_MESAS = { Vector3.new(-2, 0, -8), Vector3.new(10, 0, -8) }
local mesas = {}
local function criarMesa(pos)
	local x, z = pos.X, pos.Z
	bloco(Vector3.new(7, 0.6, 3.5), Vector3.new(x, 4.2, z), BRANCO)
	for _, d in ipairs({ { -3, -1.3 }, { 3, -1.3 }, { -3, 1.3 }, { 3, 1.3 } }) do
		bloco(Vector3.new(0.4, 3.3, 0.4), Vector3.new(x + d[1], 2.65, z + d[2]), ROSA_MEDIO)
	end
	bloco(Vector3.new(2.4, 0.3, 1.5), Vector3.new(x - 1.6, 4.65, z + 0.5), rgb(201, 123, 178)) -- almofada de manicure
	bloco(Vector3.new(1.8, 1.2, 1.3), Vector3.new(x + 1.2, 5.1, z - 0.6), rgb(243, 230, 241)) -- mini cabine LED
	bloco(Vector3.new(1.6, 0.15, 0.1), Vector3.new(x + 1.2, 4.65, z + 0.08), rgb(199, 125, 255), { Material = Enum.Material.Neon })
	for k, cor in ipairs({ rgb(255, 90, 160), rgb(77, 150, 255), rgb(255, 217, 61), rgb(157, 78, 221) }) do
		bloco(Vector3.new(0.4, 0.7, 0.4), Vector3.new(x + 2.4 + (k % 2) * 0.5, 4.85, z + 0.6 + math.floor((k - 1) / 2) * 0.5), cor)
	end
	-- cadeira da cliente (do lado de cá, virada para a mesa)
	bloco(Vector3.new(2, 1.6, 2), Vector3.new(x, 1.8, z + 3.2), rgb(224, 127, 174))
	local assentoCliente = bloco(Vector3.new(2.6, 0.6, 2.6), Vector3.new(0, 0, 0), rgb(255, 156, 200), {
		Classe = "Seat",
		CFrame = CFrame.new(x, 2.9, z + 3.2),
		CanTouch = false,
	})
	bloco(Vector3.new(2.6, 3, 0.4), Vector3.new(x, 4.4, z + 4.5), rgb(255, 156, 200))
	-- cadeira da manicure (do outro lado)
	bloco(Vector3.new(2, 1.6, 2), Vector3.new(x, 1.8, z - 3.2), rgb(180, 143, 224))
	local assentoManicure = bloco(Vector3.new(2.6, 0.6, 2.6), Vector3.new(0, 0, 0), LILAS, {
		Classe = "Seat",
		CFrame = CFrame.new(x, 2.9, z - 3.2) * CFrame.Angles(0, math.pi, 0),
	})
	bloco(Vector3.new(2.6, 3, 0.4), Vector3.new(x, 4.4, z - 4.5), LILAS)
	-- ponto invisível em cima da mesa, com o aviso "[E] Fazer as unhas"
	local ponto = bloco(Vector3.new(1, 1, 1), Vector3.new(x, 6, z), BRANCO, { Transparency = 1, CanCollide = false, CanTouch = false, Name = "PontoAtendimento" })
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Fazer as unhas 💅"
	prompt.ObjectText = ""
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = ponto
	return { pos = pos, assentoCliente = assentoCliente, assentoManicure = assentoManicure, cliente = nil, prompt = prompt }
end
for i, pos in ipairs(POSICOES_MESAS) do
	mesas[i] = criarMesa(pos)
end

-- Recepção
bloco(Vector3.new(8, 3.5, 2.5), Vector3.new(12, 2.75, 10), BRANCO)
bloco(Vector3.new(8.05, 0.6, 2.55), Vector3.new(12, 3.3, 10), ROSA_MEDIO)
bloco(Vector3.new(1.5, 1, 1), Vector3.new(14.5, 5, 10), rgb(100, 40, 85))
local frenteRecepcao = bloco(Vector3.new(6, 1.2, 0.1), Vector3.new(11, 2.2, 11.3), BRANCO, { CanCollide = false, Transparency = 1 })
placa(frenteRecepcao, Enum.NormalId.Back, "Recepção", ROSA_FORTE)

-- Plantinhas
local function planta(x, z)
	bloco(Vector3.new(2, 2, 2), Vector3.new(x, 2, z), rgb(224, 122, 95), { Shape = Enum.PartType.Cylinder, CFrame = CFrame.new(x, 2, z) * CFrame.Angles(0, 0, math.pi / 2) })
	for _, d in ipairs({ { 0, 4, 0 }, { 0.8, 3.4, 0.4 }, { -0.8, 3.6, -0.3 }, { 0.2, 4.8, -0.3 } }) do
		bloco(Vector3.new(2, 2, 2), Vector3.new(x + d[1], d[2], z + d[3]), rgb(63, 155, 90), { Shape = Enum.PartType.Ball })
	end
end
planta(-18.5, 13)
planta(18.5, -13.5)

-- Lugar onde os jogadores aparecem (dentro do salão, perto da porta)
local spawn = workspace:FindFirstChildOfClass("SpawnLocation")
if not spawn then
	spawn = Instance.new("SpawnLocation")
	spawn.Parent = workspace
end
spawn.Anchored = true
spawn.Size = Vector3.new(6, 0.4, 6)
spawn.CFrame = CFrame.new(0, 1.2, 9)
spawn.Color = ROSA_MEDIO
spawn.Material = Enum.Material.SmoothPlastic
spawn.TopSurface = Enum.SurfaceType.Smooth
for _, d in ipairs(spawn:GetChildren()) do
	if d:IsA("Decal") then
		d:Destroy()
	end
end

Lighting.ClockTime = 13

---------------------------------------------------------------------
-- 👩 Clientes
---------------------------------------------------------------------
local atender -- (a função vem mais abaixo)
for _, mesa in ipairs(mesas) do
	mesa.prompt.Triggered:Connect(function(jogador)
		if mesa.cliente then
			atender(mesa.cliente, jogador)
		end
	end)
end
local pastaClientes = Instance.new("Folder")
pastaClientes.Name = "Clientes"
pastaClientes.Parent = salao

local clientes = {}
local function sortear(lista)
	return lista[math.random(#lista)]
end

-- Cria a boneca da cliente com o visual de avatar do Roblox
local function criarBoneca(nome)
	local desc = Instance.new("HumanoidDescription")
	local pele, roupa, calca = sortear(PELES), sortear(ROUPAS), sortear(CALCAS)
	desc.HeadColor = pele
	desc.LeftArmColor = pele
	desc.RightArmColor = pele
	desc.TorsoColor = roupa
	desc.LeftLegColor = calca
	desc.RightLegColor = calca
	local ok, modelo = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not modelo then
		warn("Não consegui criar a cliente:", modelo)
		return nil
	end
	modelo.Name = nome
	local animate = modelo:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	local humanoid = modelo:FindFirstChildOfClass("Humanoid")
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.WalkSpeed = 10

	-- cabelo feito de blocos, grudado na cabeça
	local cabeca = modelo:FindFirstChild("Head")
	local corCabelo = sortear(CABELOS)
	local s = cabeca.Size
	local function mecha(tamanho, deslocamento, cor)
		local p = Instance.new("Part")
		p.Size = tamanho
		p.Color = cor or corCabelo
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = cabeca.CFrame * CFrame.new(deslocamento)
		local solda = Instance.new("WeldConstraint")
		solda.Part0 = cabeca
		solda.Part1 = p
		solda.Parent = p
		p.Parent = modelo
	end
	mecha(Vector3.new(s.X + 0.2, 0.4, s.Z + 0.2), Vector3.new(0, s.Y / 2 + 0.05, 0)) -- topo
	mecha(Vector3.new(s.X + 0.2, s.Y * 1.1, 0.35), Vector3.new(0, -0.15, s.Z / 2 + 0.12)) -- atrás
	mecha(Vector3.new(0.25, s.Y * 0.8, s.Z * 0.9), Vector3.new(-(s.X / 2 + 0.1), 0.05, 0.1)) -- lado
	mecha(Vector3.new(0.25, s.Y * 0.8, s.Z * 0.9), Vector3.new(s.X / 2 + 0.1, 0.05, 0.1)) -- lado
	mecha(Vector3.new(0.5, 0.35, 0.35), Vector3.new(s.X / 2 - 0.1, s.Y / 2 + 0.25, 0), ROSA_FORTE) -- lacinho

	-- animações
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local function carregar(id)
		local a = Instance.new("Animation")
		a.AnimationId = id
		return animator:LoadAnimation(a)
	end
	local andar, parada, sentada = carregar(ANIMACOES.andar), carregar(ANIMACOES.parada), carregar(ANIMACOES.sentada)
	parada:Play()
	humanoid.Running:Connect(function(velocidade)
		if humanoid.Sit then
			return
		end
		if velocidade > 0.5 then
			if not andar.IsPlaying then
				andar:Play()
			end
		else
			andar:Stop()
		end
	end)
	humanoid.Seated:Connect(function(sentou)
		if sentou then
			andar:Stop()
			sentada:Play()
		else
			sentada:Stop()
		end
	end)
	return modelo, humanoid, cabeca
end

-- Etiqueta em cima da cabeça: emoji, nome e barrinha de paciência
local function criarEtiqueta(cabeca, nome)
	local bb = Instance.new("BillboardGui")
	bb.Adornee = cabeca
	bb.Size = UDim2.fromOffset(150, 75)
	bb.StudsOffset = Vector3.new(0, 2.8, 0)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 90
	bb.Parent = cabeca
	local emoji = Instance.new("TextLabel")
	emoji.Size = UDim2.fromScale(1, 0.45)
	emoji.BackgroundTransparency = 1
	emoji.TextScaled = true
	emoji.Text = ""
	emoji.Parent = bb
	local rotulo = Instance.new("TextLabel")
	rotulo.Position = UDim2.fromScale(0, 0.45)
	rotulo.Size = UDim2.fromScale(1, 0.3)
	rotulo.BackgroundTransparency = 1
	rotulo.Font = Enum.Font.FredokaOne
	rotulo.TextScaled = true
	rotulo.TextColor3 = BRANCO
	rotulo.TextStrokeTransparency = 0.3
	rotulo.TextStrokeColor3 = rgb(100, 40, 85)
	rotulo.Text = nome
	rotulo.Parent = bb
	local fundoBarra = Instance.new("Frame")
	fundoBarra.Position = UDim2.fromScale(0.25, 0.8)
	fundoBarra.Size = UDim2.fromScale(0.5, 0.13)
	fundoBarra.BackgroundColor3 = BRANCO
	fundoBarra.BorderSizePixel = 0
	fundoBarra.Visible = false
	fundoBarra.Parent = bb
	local barra = Instance.new("Frame")
	barra.Size = UDim2.fromScale(1, 1)
	barra.BackgroundColor3 = rgb(60, 201, 122)
	barra.BorderSizePixel = 0
	barra.Parent = fundoBarra
	for _, f in ipairs({ fundoBarra, barra }) do
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = f
	end
	return { emoji = emoji, barra = barra, fundoBarra = fundoBarra }
end

-- Faz a cliente andar por uma lista de pontos
local function andarPor(cliente, pontos)
	for _, p in ipairs(pontos) do
		if cliente.removida then
			return false
		end
		cliente.humanoid:MoveTo(Vector3.new(p.X, 1, p.Z))
		cliente.humanoid.MoveToFinished:Wait()
	end
	return not cliente.removida
end

local function mesaLivre()
	for i, m in ipairs(mesas) do
		if not m.cliente then
			return i
		end
	end
	return nil
end

local function irEmbora(cliente, emoji)
	if cliente.estado == "saindo" then
		return
	end
	local deOnde = cliente.mesa and mesas[cliente.mesa].pos + Vector3.new(5, 0, 6) or Vector3.new(-13, 1, cliente.humanoid.RootPart.Position.Z)
	cliente.estado = "saindo"
	if cliente.prompt then
		cliente.prompt:Destroy()
		cliente.prompt = nil
	end
	if cliente.assento then
		assentosSofa[cliente.assento].ocupado = false
		cliente.assento = nil
	end
	if cliente.mesa then
		mesas[cliente.mesa].cliente = nil
		mesas[cliente.mesa].prompt.Enabled = false
		cliente.mesa = nil
	end
	cliente.etiqueta.emoji.Text = emoji
	cliente.etiqueta.fundoBarra.Visible = false
	cliente.humanoid.Sit = false
	task.spawn(function()
		task.wait(0.4)
		andarPor(cliente, { deOnde, Vector3.new(0, 1, 10), Vector3.new(0, 1, 18), Vector3.new(0, 1, 32) })
		cliente.removida = true
		cliente.modelo:Destroy()
		table.remove(clientes, table.find(clientes, cliente))
	end)
end

local function levarParaMesa(cliente)
	local i = mesaLivre()
	if not i then
		return false
	end
	local mesa = mesas[i]
	mesa.cliente = cliente
	assentosSofa[cliente.assento].ocupado = false
	cliente.assento = nil
	cliente.mesa = i
	cliente.estado = "indo"
	cliente.prompt.Enabled = false
	cliente.humanoid.Sit = false
	task.spawn(function()
		task.wait(0.4)
		local p = mesa.pos
		if andarPor(cliente, { Vector3.new(-13, 1, cliente.humanoid.RootPart.Position.Z), p + Vector3.new(5, 0, 6), p + Vector3.new(0, 0, 6) }) then
			mesa.assentoCliente:Sit(cliente.humanoid)
			cliente.estado = "mesa"
			mesa.prompt.ObjectText = cliente.nome
			mesa.prompt.Enabled = true
			print("[Salão] " .. cliente.nome .. " sentou na mesa " .. i .. ". Aviso 'Fazer as unhas' ligado.")
		end
	end)
	return true
end

function atender(cliente, jogador)
	if cliente.atendidaPor or cliente.estado ~= "mesa" then
		return
	end
	-- a tela de pintar do jogador precisa estar funcionando
	if not telaCarregou[jogador] then
		local erro = ultimoErroTela[jogador]
		if erro then
			mensagemNaTela(jogador, "⚠️ A tela de pintar não abriu por causa deste erro:\n\n" .. erro .. "\n\n(Tire um print e mostre para o Claude 📸)")
		else
			mensagemNaTela(jogador, "⚠️ A tela de pintar não está funcionando.\n\nO script PintarUnhas precisa ser um LocalScript dentro de StarterPlayer → StarterPlayerScripts.\n\n(Tire um print e mostre para o Claude 📸)")
		end
		warn("[Salão] A tela de pintar de " .. jogador.Name .. " não carregou.")
		return
	end
	cliente.atendidaPor = jogador
	local mesa = mesas[cliente.mesa]
	mesa.prompt.Enabled = false
	cliente.etiqueta.emoji.Text = "💅"
	print("[Salão] " .. jogador.Name .. " começou a fazer as unhas de " .. cliente.nome)
	-- a manicure senta na cadeira dela
	local personagem = jogador.Character
	local humanoid = personagem and personagem:FindFirstChildOfClass("Humanoid")
	if humanoid and not mesa.assentoManicure.Occupant then
		mesa.assentoManicure:Sit(humanoid)
	end
	abrirAtendimento:FireClient(jogador, { nome = cliente.nome })
end

local function novaCliente()
	local assento
	for i, a in ipairs(assentosSofa) do
		if not a.ocupado then
			assento = i
			break
		end
	end
	if not assento then
		return
	end
	local usados = {}
	for _, c in ipairs(clientes) do
		usados[c.nome] = true
	end
	local livres = {}
	for _, n in ipairs(NOMES) do
		if not usados[n] then
			table.insert(livres, n)
		end
	end
	if #livres == 0 then
		return
	end
	local nome = sortear(livres)
	local modelo, humanoid, cabeca = criarBoneca(nome)
	if not modelo then
		return
	end
	assentosSofa[assento].ocupado = true
	modelo:PivotTo(CFrame.new(0, 4, 32) * CFrame.Angles(0, math.pi, 0))
	modelo.Parent = pastaClientes
	pcall(function()
		humanoid.RootPart:SetNetworkOwner(nil) -- o servidor controla a cliente
	end)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = nome
	prompt.ActionText = "Levar até a mesa"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = humanoid.RootPart

	local cliente = {
		nome = nome, modelo = modelo, humanoid = humanoid, prompt = prompt,
		etiqueta = criarEtiqueta(cabeca, nome), estado = "entrando", paciencia = 1,
		assento = assento, mesa = nil, atendidaPor = nil, removida = false,
	}
	table.insert(clientes, cliente)

	prompt.Triggered:Connect(function(jogador)
		if cliente.estado == "esperando" then
			if not levarParaMesa(cliente) then
				prompt.ActionText = "Mesas ocupadas!"
				task.delay(1.5, function()
					if cliente.prompt then
						cliente.prompt.ActionText = "Levar até a mesa"
					end
				end)
			end
		end
	end)

	task.spawn(function()
		local z = assentosSofa[assento].z
		if andarPor(cliente, { Vector3.new(0, 1, 18), Vector3.new(0, 1, 10), Vector3.new(-13, 1, z) }) then
			assentosSofa[assento].seat:Sit(humanoid)
			cliente.estado = "esperando"
			prompt.Enabled = true
			print("[Salão] " .. nome .. " chegou e sentou no sofá.")
		end
	end)
end

-- Paciência: vai diminuindo enquanto a cliente espera
task.spawn(function()
	local PASSO = 0.25
	while true do
		task.wait(PASSO)
		for _, c in ipairs(table.clone(clientes)) do
			local esperando = (c.estado == "esperando" or c.estado == "mesa") and not c.atendidaPor
			if esperando then
				c.paciencia -= PASSO / (c.estado == "esperando" and PACIENCIA_SOFA or PACIENCIA_MESA)
				c.etiqueta.fundoBarra.Visible = true
				c.etiqueta.barra.Size = UDim2.fromScale(math.max(0, c.paciencia), 1)
				c.etiqueta.barra.BackgroundColor3 = c.paciencia > 0.6 and rgb(60, 201, 122) or c.paciencia > 0.3 and rgb(255, 176, 32) or rgb(255, 77, 109)
				c.etiqueta.emoji.Text = c.paciencia > 0.6 and "😊" or c.paciencia > 0.3 and "😐" or "😠"
				if c.paciencia <= 0 then
					irEmbora(c, "😤")
				end
			end
		end
	end
end)

-- Clientes chegando de tempos em tempos
task.spawn(function()
	task.wait(3)
	while true do
		if #Players:GetPlayers() > 0 then
			novaCliente()
		end
		task.wait(math.random(INTERVALO_MIN, INTERVALO_MAX))
	end
end)

---------------------------------------------------------------------
-- 🪙 Moedas (aparecem no placar e ficam salvas)
---------------------------------------------------------------------
local banco = nil
pcall(function()
	banco = DataStoreService:GetDataStore("SalaoDeUnhas_v1")
end)

local function chave(jogador)
	return "jogador_" .. jogador.UserId
end

local function carregarJogador(jogador)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	stats.Parent = jogador
	local moedas = Instance.new("IntValue")
	moedas.Name = "Moedas"
	moedas.Parent = stats
	if banco then
		local ok, dados = pcall(function()
			return banco:GetAsync(chave(jogador))
		end)
		if ok and type(dados) == "table" then
			moedas.Value = dados.moedas or 0
		elseif not ok then
			warn("Não consegui carregar as moedas (no Studio, ative 'Enable Studio Access to API Services'):", dados)
		end
	end
end

local function salvarJogador(jogador)
	local stats = jogador:FindFirstChild("leaderstats")
	if not banco or not stats then
		return
	end
	local valor = stats.Moedas.Value
	local ok, erro = pcall(function()
		banco:SetAsync(chave(jogador), { moedas = valor })
	end)
	if not ok then
		warn("Não consegui salvar as moedas:", erro)
	end
end

Players.PlayerAdded:Connect(carregarJogador)
for _, j in ipairs(Players:GetPlayers()) do
	task.spawn(carregarJogador, j)
end

Players.PlayerRemoving:Connect(function(jogador)
	salvarJogador(jogador)
	for _, c in ipairs(clientes) do
		if c.atendidaPor == jogador then
			c.atendidaPor = nil
			if c.mesa then
				mesas[c.mesa].prompt.Enabled = true
			end
		end
	end
end)

game:BindToClose(function()
	for _, j in ipairs(Players:GetPlayers()) do
		salvarJogador(j)
	end
end)

---------------------------------------------------------------------
-- Respostas da tela de unhas
---------------------------------------------------------------------
local function clienteDe(jogador)
	for _, c in ipairs(clientes) do
		if c.atendidaPor == jogador then
			return c
		end
	end
	return nil
end

atendimentoFim.OnServerEvent:Connect(function(jogador, estrelas)
	local c = clienteDe(jogador)
	if not c then
		return
	end
	print("[Salão] " .. c.nome .. " foi atendida: " .. tostring(estrelas) .. " estrelas")
	estrelas = math.clamp(math.floor(tonumber(estrelas) or 1), 1, 5)
	local ganho = estrelas * 10 + (estrelas == 5 and 15 or 0)
	local stats = jogador:FindFirstChild("leaderstats")
	if stats then
		stats.Moedas.Value += ganho
	end
	c.atendidaPor = nil
	local carinha = estrelas >= 5 and "😍" or estrelas >= 4 and "😊" or estrelas >= 3 and "🙂" or "😕"
	c.etiqueta.emoji.Text = "+" .. ganho .. " 🪙"
	task.delay(1.5, function()
		if not c.removida then
			c.etiqueta.emoji.Text = carinha
		end
	end)
	irEmbora(c, "+" .. ganho .. " 🪙")
end)

atendimentoCancelado.OnServerEvent:Connect(function(jogador)
	local c = clienteDe(jogador)
	if not c then
		return
	end
	c.atendidaPor = nil
	if c.mesa then
		mesas[c.mesa].prompt.Enabled = true
	end
end)
