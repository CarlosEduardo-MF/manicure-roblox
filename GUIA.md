# 💅 Salão de Unhas no Roblox: guia passo a passo

O jogo está sendo passado da prévia (navegador) para o Roblox em partes:

| Parte | O que tem | Situação |
|---|---|---|
| **1** | Salão em 3D, clientes chegando, "[E] Levar até a mesa", "[E] Fazer as unhas", moedas salvas | ✅ pronta para testar |
| **2** | Tela de pintar completa (cutícula, cortador, lixa, fibra/gel, cabine, glitter, adesivos, vidrinhos de estrela) | 🔜 próxima |
| **3** | Loja (mesas, decoração, estilo) | 🔜 depois |

---

## 1. Instalar o Roblox Studio (só na primeira vez)
1. Entre em **https://create.roblox.com** e faça login com a sua conta do Roblox.
2. Clique em **"Start Creating"** (ou "Começar a criar"). Ele baixa o **Roblox Studio**.
3. Instale e abra o Studio. Entre com a mesma conta.

## 2. Criar o jogo
1. No Studio, clique em **New** e escolha **Baseplate** (o chão cinza vazio).
2. Abra a janela **Explorer**: aba **View** (Exibir) → **Explorer**.
   É uma lista com tudo o que existe no jogo (Workspace, Players, Lighting...).

## 3. Colocar os 2 scripts

### Script 1: o salão (servidor)
1. No **Explorer**, passe o mouse em cima de **ServerScriptService** e clique no **+**.
2. Escolha **Script** (o normal, **não** o LocalScript).
3. Clique com o botão direito nele → **Rename** → escreva `SalaoServidor`.
4. Dê dois cliques para abrir, apague o `print("Hello world!")` e cole **tudo** do arquivo
   `scripts/SalaoServidor.server.lua`.

### Script 2: a tela de pintar (no jogador)
1. No **Explorer**, abra **StarterPlayer** (clique na setinha ▶).
2. Passe o mouse em **StarterPlayerScripts**, clique no **+** e escolha **LocalScript**.
3. Renomeie para `PintarUnhas`.
4. Abra, apague o que tiver escrito e cole **tudo** do arquivo `scripts/PintarUnhas.client.lua`.

> 💡 Se você já tinha colocado o `PintarUnhas` antes, apague o código antigo dele e cole o novo,
> porque ele mudou.

Para copiar um arquivo: abra no Bloco de Notas, aperte **Ctrl+A** e depois **Ctrl+C**.
Ou peça para o Claude copiar para você.

## 4. Testar! 🎮
1. Aperte **F5** (ou **▶ Play**).
2. Você aparece **com o seu avatar** dentro do salão rosa.
3. Espere alguns segundos: uma cliente entra pela porta e senta no sofá.
4. Chegue perto dela e aperte **E** → **"Levar até a mesa"**. Ela vai sentar na mesa.
5. Chegue perto dela na mesa e aperte **E** → **"Fazer as unhas 💅"**.
   Você senta na cadeira lilás e a tela de pintar abre.
6. Pinte, aperte **PRONTO!** e depois **"Voltar ao salão"**. As moedas aparecem no placar
   (em cima, à direita) e a cliente vai embora.
7. Para parar: **Shift+F5** (ou **⏹ Stop**).

## 5. Para as moedas ficarem salvas
As moedas só ficam salvas depois que o jogo é **publicado** e a opção certa está ligada:
1. **File → Publish to Roblox** (escolha um nome, por exemplo "Salão de Unhas").
2. Aba **Home → Game Settings → Security**.
3. Ligue **"Enable Studio Access to API Services"** e clique em **Save**.

Sem isso, o jogo funciona normalmente, só que as moedas voltam para zero quando você para o teste.

## 6. Se der erro
Abra **View → Output**. Se aparecer uma mensagem **vermelha**, copie (ou tire um print) e mande
para o Claude.

## ✏️ Mudanças fáceis (no começo dos scripts)
- **SalaoServidor**: nomes das clientes (`NOMES`), cores de cabelo e roupa, paciência das clientes
  (`PACIENCIA_SOFA`, `PACIENCIA_MESA`) e de quanto em quanto tempo chega cliente (`INTERVALO_MIN`, `INTERVALO_MAX`).
- **PintarUnhas**: cores de esmalte (`ESMALTES`) e adesivos (`ADESIVOS`).
