<p align="center">
  <img src="./assets/icon.svg" alt="PS5 Homebrew Hub" width="120" />
</p>

# PS5 Homebrew Hub — Central de Serviços

Painel web local em **arquivo único HTML** (100% autônomo e compatível com uso offline) acompanhado de um **sincronizador PowerShell para Windows** para gerenciar interfaces web, serviços de rede/depuração, comandos de terminal e atualizações de pacotes do ecossistema **PS5 Homebrew**.

---

## Download Rápido

Baixe o pacote completo compactado com os 3 arquivos prontos para uso:

- **[`ps5-homebrew-hub.zip`](./ps5-homebrew-hub.zip)** *(ou acesse a aba [Releases](https://github.com/alexandrehenriqueventura/ps5-homebrew-hub/releases/latest))*

### Conteúdo do pacote
1. **`PS5 Homebrew Hub — Central de Serviços.html`** — Painel principal *dark mode* em arquivo único (sem dependências externas).
2. **`ps5-hub-sync.ps1`** — Script para Windows que cria `Downloads\PS5-Homebrew\`, compara as versões locais com o GitHub e baixa apenas o que estiver faltando ou desatualizado.
3. **`LEIA-ME.txt`** — Guia passo a passo simplificado para enviar junto ou usar em outro PC Windows.

---

## Capturas de Tela

### Painel Principal & Interfaces Web
![Painel Principal e Interfaces Web](./assets/hub-painel-principal.jpg)

### Atualizações dos Pacotes (GitHub)
![Atualizações dos Pacotes no GitHub](./assets/hub-atualizacoes-github.jpg)

---

## Funcionalidades do Painel HTML

- **Multi-console (`localStorage`):** Salve múltiplos perfis de PS5, edite o IP rapidamente ou gerencie perfis pelo modal.
- **Interfaces Web (com teste de alcançabilidade):**
  | Serviço | Tag | Porta | Descrição |
  | :--- | :--- | :---: | :--- |
  | **Prospero Manager** | `ProsperoMgr` | `7070` | Dashboard web all-in-one para payloads, apps e plugins |
  | **nexHEN Web Server** | `websrv-nxg` | `8080` | Servidor web integrado do nexHEN |
  | **Payload Manager** | `pldmgr` | `8084` | Gerenciador web de payloads e sequência Autoload |
  | **ShadowMountPlus** | `ShadowMount+` | `10101` | Auto-mounter de jogos com painel de biblioteca e USB |
- **Atualizações dos Pacotes (GitHub):** Consulta a API pública do GitHub para os repositórios oficiais, exibe a versão/release mais recente, permite baixar os arquivos diretamente e marcar versões vistas.
- **Serviços de Rede & Depuração** *(seção recolhida por padrão)*:
  - `ftpsrv-nxg` (`:2121`), `elfldr-nxg` (`:9021`), `klogsrv-nxg` (`:3232`), `shsrv-nxg` (`:2323`), `gdbsrv-nxg` (`:2159`) e `rpcsrv` (`:8000`).
- **Gerador de Comandos de Terminal** *(seção recolhida por padrão)*:
  - Snippets atualizados em tempo real com o IP ativo e nome do arquivo `.elf`, com alternância entre **Windows (PowerShell)** (detectado automaticamente no Windows) e **macOS / Linux**.

---

## Como Usar no Windows

### 1. Abrir o Painel
1. Extraia o arquivo `ps5-homebrew-hub.zip`.
2. Dê um duplo clique em **`PS5 Homebrew Hub — Central de Serviços.html`**.
3. Informe o IP do PS5 na sua rede local (ex.: `192.168.1.100`) e clique em **Salvar**.

### 2. Sincronizar Pacotes na Pasta `Downloads` (`ps5-hub-sync.ps1`)
O script cria a pasta `Downloads\PS5-Homebrew\` com subpastas individuais, verifica `.version.json` e o tamanho dos arquivos locais contra o GitHub e baixa apenas as atualizações.

- **Pelo menu de contexto:** Clique com o botão direito em `ps5-hub-sync.ps1` → **Executar com o PowerShell**.
- **Ou via terminal PowerShell** (caso a política de execução bloqueie o clique direito):
  ```powershell
  powershell -ExecutionPolicy Bypass -File ".\ps5-hub-sync.ps1"
  ```

---

## Projetos Oficiais Suportados

- [ProsperoMgr](https://github.com/notmaj0r/ProsperoMgr)
- [kstuff-ng](https://github.com/EchoStretch/kstuff-ng)
- [kstuff](https://github.com/EchoStretch/kstuff)
- [nexHEN](https://github.com/ItsJokerZz/nexHEN)
- [Payload Manager](https://github.com/itsPLK/ps5-payload-manager)
- [ShadowMountPlus](https://github.com/drakmor/ShadowMountPlus)
